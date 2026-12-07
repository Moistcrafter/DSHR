import Foundation
import Security

@MainActor
final class DSHRemote {
    private static let loginItem: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "local.recovery.ComposerToolbar.dsh",
        kSecAttrAccount as String: "login-link"
    ]

    static var savedLoginURL: URL? {
        var query = loginItem
        query[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data, let text = String(data: data, encoding: .utf8) else { return nil }
        return URL(string: text)
    }

    static func saveLoginURL(_ url: URL) -> Bool {
        let data = Data(url.absoluteString.utf8)
        let status = SecItemUpdate(loginItem as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        guard status == errSecItemNotFound else { return status == errSecSuccess }
        var item = loginItem
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    struct SessionList: Decodable {
        var items: [Session]
    }

    struct Session: Decodable {
        struct Projections: Decodable {
            struct Values: Decodable { var title: String? }
            var values: Values
        }

        var sessionId: String
        var updatedAt: Double
        var blank: Bool
        var running: Bool
        var cwd: String?
        var title: String?
        var projections: Projections?
        var parentSessionId: String?

        var displayTitle: String { projections?.values.title ?? title ?? "Untitled Thread" }
    }

    struct WorkspaceList: Decodable {
        struct Workspace: Decodable {
            var workspaceId: String
            var title: String
            var sessionIds: [String]
        }

        var items: [Workspace]
        var archivedSessionIds: [String]
        var pinnedSessionIds: [String]
    }

    private let baseURL: URL
    private(set) var liveshareSessionID: String?
    private var liveshareRPC: URL?
    private var liveshareReadTimeout: TimeInterval = 15
    private let session: URLSession

    init(loginURL: URL) throws {
        guard let host = loginURL.host, loginURL.user == nil, loginURL.password == nil,
              loginURL.scheme == "https" ||
                (loginURL.scheme == "http" && ["localhost", "127.0.0.1", "::1", "[::1]"].contains(host)),
              let base = URL(string: ".", relativeTo: loginURL.deletingLastPathComponent())?.absoluteURL else {
            throw Failure("Use an HTTPS DSH login link, or a local simulator URL.")
        }
        baseURL = base
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        session = URLSession(configuration: configuration)
    }

    func signIn(at url: URL) async throws {
        let (data, response) = try await session.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw Failure("DSH sign-in failed. Check the login link.")
        }
        let document = String(decoding: data, as: UTF8.self)
        if let finalURL = response.url, document.contains("__DSH_LIVESHARE_VIEWER__") {
            try configureLiveshare(document: document, pageURL: finalURL, cookies: [])
        }
    }

    func configureLiveshare(document: String, pageURL: URL, cookies: [HTTPCookie]) throws {
        let relay = try Self.liveshareEndpoint(in: document, pageURL: pageURL)
        guard let host = relay.url.host?.lowercased() else {
            throw Failure("DSH Liveshare did not return a relay host.")
        }
        for cookie in cookies {
            let domain = cookie.domain.lowercased()
            guard host == domain || (domain.hasPrefix(".") &&
                  (host == String(domain.dropFirst()) || host.hasSuffix(domain))) else { continue }
            session.configuration.httpCookieStorage?.setCookie(cookie)
        }
        liveshareRPC = relay.url
        liveshareSessionID = relay.sessionID
        liveshareReadTimeout = relay.timeout
    }

    private static func liveshareEndpoint(in document: String, pageURL: URL) throws -> (url: URL, sessionID: String, timeout: TimeInterval) {
        struct Viewer: Decodable {
            let basePath: String
            let shareId: String
            let sessionId: String
            let readTimeoutMs: Int
        }
        // The shipped carrier invokes its inline function with a JSON options object.
        let candidate = try NSRegularExpression(pattern: #"\}\)\((\{[^{}]*\})\);"#)
        for match in candidate.matches(in: document, range: NSRange(document.startIndex..., in: document)) {
            guard let range = Range(match.range(at: 1), in: document),
                  let viewer = try? JSONDecoder().decode(Viewer.self, from: Data(document[range].utf8)),
                  (viewer.basePath.isEmpty || viewer.basePath.hasPrefix("/")),
                  !viewer.basePath.hasPrefix("//"), !viewer.sessionId.isEmpty,
                  var endpoint = URLComponents(url: pageURL, resolvingAgainstBaseURL: false),
                  endpoint.scheme == "https" || (endpoint.scheme == "http" &&
                    ["localhost", "127.0.0.1", "::1", "[::1]"].contains(endpoint.host ?? "")) else { continue }
            endpoint.path = viewer.basePath + "/__share/rpc"
            endpoint.queryItems = viewer.shareId.isEmpty ? nil : [URLQueryItem(name: "shareId", value: viewer.shareId)]
            endpoint.fragment = nil
            if let url = endpoint.url, viewer.readTimeoutMs > 0 {
                return (url, viewer.sessionId, TimeInterval(viewer.readTimeoutMs) / 1_000)
            }
        }
        throw Failure("DSH Liveshare did not return a supported viewer page.")
    }

    func projects() async throws -> (SessionList, WorkspaceList) {
        async let workspaces = baseline("workspace/follow", args: [:], kind: "baseline")
        return (try await sessions(), try decode(WorkspaceList.self, from: await workspaces))
    }

    func sessions() async throws -> SessionList {
        try decode(SessionList.self, from: await rpc("session/list", args: ["_request": [:]]))
    }

    func follow(_ id: String, receive: ([String: Any]) throws -> Void) async throws {
        try await readStream("session/follow", args: [
            "request": ["address": ["kind": "session", "sessionId": id],
                        "maxMessages": 80, "activate": true, "assistantStream": true]
        ]) { frame in
            try receive(frame)
            return false
        }
    }

    func history(_ id: String, before sequence: Int) async throws -> [String: Any] {
        try await rpc("session/events", args: ["request": [
            "address": ["kind": "session", "sessionId": id], "beforeSeq": sequence, "maxMessages": 80
        ]])
    }

    func changeWorkspace(method: String, id: String, title: String? = nil) async throws {
        var request = ["workspaceId": id]
        request["title"] = title
        _ = try await rpc("workspace/\(method)", args: ["request": request])
    }

    func createSession(workspaceID: String?) async throws -> String {
        var request = ["sessionId": UUID().uuidString]
        request["workspaceId"] = workspaceID
        let reply = try await rpc("session/create", args: ["request": request])
        guard let id = reply["sessionId"] as? String else { throw Failure("DSH did not return a session ID.") }
        return id
    }

    func forkSession(_ sessionID: String, at sequence: Int?) async throws -> String {
        var request: [String: Any] = ["sessionId": sessionID, "allowMigration": false]
        request["atSeq"] = sequence
        let reply = try await rpc("session/fork", args: ["request": request])
        guard let id = reply["sessionId"] as? String else {
            throw Failure("DSH did not return the branched chat ID.")
        }
        return id
    }

    struct UploadAttachment: Identifiable {
        let id: String
        let name: String
        let mimeType: String
        let data: Data
        let isImage: Bool
    }

    func uploadFile(sessionID: String, data: Data, name: String) async throws -> String {
        let url = baseURL.appending(path: "api/session/uploadFileBinary").appending(queryItems: [
            URLQueryItem(name: "sessionId", value: sessionID),
            URLQueryItem(name: "name", value: name)
        ])
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        request.httpBody = data
        let (responseData, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw Failure("File upload failed with HTTP \((response as? HTTPURLResponse)?.statusCode ?? 0).")
        }
        let json = try JSONSerialization.jsonObject(with: responseData) as? [String: Any]
        if let value = json?["value"] as? [String: Any], let receiptId = value["receiptId"] as? String {
            return receiptId
        }
        if let receiptId = json?["receiptId"] as? String {
            return receiptId
        }
        throw Failure("DSH did not return a file upload receiptId.")
    }

    func prompt(_ text: String, attachments: [UploadAttachment] = [], sessionID: String, requestID: String) async throws {
        var content: [[String: Any]] = []
        if !text.isEmpty {
            content.append(["type": "text", "text": text])
        }
        for attachment in attachments {
            if attachment.isImage {
                let mediaType = ["image/png", "image/jpeg", "image/webp", "image/gif"].contains(attachment.mimeType)
                    ? attachment.mimeType : "image/jpeg"
                content.append([
                    "type": "image",
                    "mediaType": mediaType,
                    "data": attachment.data.base64EncodedString(),
                    "name": attachment.name
                ])
            } else {
                let receiptId = try await uploadFile(sessionID: sessionID, data: attachment.data, name: attachment.name)
                content.append([
                    "type": "file",
                    "receiptId": receiptId
                ])
            }
        }
        let reply = try await rpc("session/prompt", args: ["request": [
            "sessionId": sessionID, "requestId": requestID, "mode": "steer",
            "content": content, "clientTimeZone": TimeZone.current.identifier
        ]])
        guard reply["accepted"] as? Bool == true else {
            throw Failure("DSH did not confirm the prompt.")
        }
    }

    func cancel(sessionID: String) async throws {
        let reply = try await rpc("session/cancel", args: ["request": ["sessionId": sessionID]])
        guard reply["accepted"] as? Bool == true else { throw Failure("DSH did not confirm the stop request.") }
    }

    struct SlashEntry: Decodable {
        let name: String
        let description: String
    }

    func executeCommand(_ line: String, sessionID: String) async throws -> String? {
        let value = try await rpcValue("commands/execute", args: [
            "agentId": sessionID, "line": line, "submittedAttachments": []
        ], timeout: 180)
        guard let execution = value as? [String: Any], let result = execution["result"] as? [String: Any],
              let kind = result["kind"] as? String else {
            throw Failure("DSH did not confirm the command.")
        }
        let message = result["text"] as? String
        guard kind == "success" else { throw Failure(message ?? "The command failed.") }
        return message
    }

    struct Goal: Decodable {
        let id: String
        let revision: Int
        let objective: String
        let phase: String
    }

    func saveGoal(_ objective: String, replacing goal: Goal?, sessionID: String) async throws {
        var args: [String: Any] = ["agentId": sessionID, "request": ["objective": objective]]
        let method: String
        if let goal, goal.phase != "complete" {
            method = "goals/edit"
            args["ref"] = ["id": goal.id, "revision": goal.revision]
        } else {
            method = "goals/create"
        }
        _ = try await rpcValue(method, args: args)
    }

    func setGoalPaused(_ paused: Bool, goal: Goal, sessionID: String) async throws {
        _ = try await rpcValue(paused ? "goals/pause" : "goals/resume", args: [
            "agentId": sessionID, "ref": ["id": goal.id, "revision": goal.revision]
        ])
    }

    func clearGoal(_ goal: Goal, sessionID: String) async throws {
        _ = try await rpcValue("goals/clear", args: [
            "agentId": sessionID, "ref": ["id": goal.id, "revision": goal.revision]
        ])
    }

    func currentGoal(sessionID: String) async throws -> Goal? {
        let value = try await rpcValue("goals/get", args: ["agentId": sessionID])
        guard !(value is NSNull) else { return nil }
        return try JSONDecoder().decode(Goal.self, from: JSONSerialization.data(withJSONObject: value))
    }

    func slashCommands(sessionID: String) async throws -> [SlashEntry] {
        let value = try await rpcValue("commands/list", args: ["agentId": sessionID])
        return try JSONDecoder().decode([SlashEntry].self, from: JSONSerialization.data(withJSONObject: value))
    }

    func slashSkills(sessionID: String) async throws -> [SlashEntry] {
        struct Catalog: Decodable { let skills: [SlashEntry] }
        let value = try await rpc("skills/list", args: ["request": ["sessionId": sessionID]])
        return try decode(Catalog.self, from: value).skills
    }

    func workspaceImage(path: String) async throws -> Data {
        let url = baseURL.appending(path: "api/file").appending(queryItems: [
            URLQueryItem(name: "path", value: path)
        ])
        let (data, response) = try await session.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              response.mimeType?.hasPrefix("image/") == true else {
            throw Failure("DSH couldn’t load the workspace image.")
        }
        return data
    }

    func workspaceFile(path: String) async throws -> Data {
        let url = baseURL.appending(path: "api/file").appending(queryItems: [URLQueryItem(name: "path", value: path)])
        let (data, response) = try await session.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw Failure("DSH couldn’t load the workspace file.")
        }
        return data
    }

    func attachment(sessionID: String, reference: [String: Any]) async throws -> Data {
        let value = try await rpc("session/attachment", args: ["request": [
            "sessionId": sessionID, "attachment": reference
        ]])
        guard let encoded = value["data"] as? String, let data = Data(base64Encoded: encoded) else {
            throw Failure("DSH returned invalid image data.")
        }
        return data
    }

    func changeDiff(sessionID: String, seq: Int, path: String) async throws -> String {
        let url = baseURL.appending(path: "api/changes.diff").appending(queryItems: [
            URLQueryItem(name: "sessionId", value: sessionID),
            URLQueryItem(name: "seq", value: String(seq)),
            URLQueryItem(name: "path", value: path)
        ])
        let (data, response) = try await session.data(from: url)
        if (response as? HTTPURLResponse)?.statusCode == 200,
           let text = String(data: data, encoding: .utf8), !text.isEmpty {
            return text
        }
        let fallback = try await workspaceFile(path: path)
        return String(data: fallback, encoding: .utf8) ?? ""
    }

    func changes(sessionID: String, seq: Int) async throws -> DSHChangeSummary? {
        let url = baseURL.appending(path: "api/changes.summary").appending(queryItems: [
            URLQueryItem(name: "sessionId", value: sessionID), URLQueryItem(name: "seq", value: String(seq))
        ])
        let (data, response) = try await session.data(from: url)
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return try JSONDecoder().decode(DSHChangeSummary.self, from: data)
        case 404: return nil
        default: throw Failure("DSH couldn’t load the change summary.")
        }
    }

    private func rpc(_ method: String, args: [String: Any]) async throws -> [String: Any] {
        guard let value = try await rpcValue(method, args: args) as? [String: Any] else {
            throw Failure("DSH did not return the requested data.")
        }
        return value
    }

    private func rpcValue(_ method: String, args: [String: Any], timeout: TimeInterval = 15) async throws -> Any {
        let id = UUID().uuidString
        let body: [String: Any] = [
            "type": "client-request", "rpcId": id, "method": method, "payload": ["args": args]
        ]
        let envelope: [String: Any]
        if let liveshareRPC {
            envelope = try await postJSON(["op": "call", "path": "/api/\(method)", "body": body],
                                          to: liveshareRPC, timeout: max(timeout, liveshareReadTimeout))
        } else {
            envelope = try await postJSON(body, to: baseURL.appending(path: "api/\(method)"), timeout: timeout)
        }
        guard envelope["rpcId"] as? String == id,
              let result = envelope["result"] as? [String: Any] else {
            throw Failure("DSH did not return a matching response.")
        }
        if result["ok"] as? Bool == false,
           let error = result["error"] as? [String: Any] {
            throw Failure(error["message"] as? String ?? "The DSH host rejected this action.")
        }
        if method == "goals/get", result["ok"] as? Bool == true, result["value"] == nil { return NSNull() }
        guard result["ok"] as? Bool == true, let value = result["value"] else {
            throw Failure("DSH did not return the requested data.")
        }
        return value
    }

    private func postJSON(_ body: [String: Any], to url: URL, timeout: TimeInterval = 15) async throws -> [String: Any] {
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await session.data(for: request)
        guard let status = (response as? HTTPURLResponse)?.statusCode else {
            throw Failure("DSH returned an invalid HTTP response.")
        }
        switch status {
        case 200: return try object(data)
        case 401: throw Failure("DSH sign-in expired. Reconnect using the login link.")
        case 403: throw Failure("The DSH host denied this action.")
        default: throw Failure("The DSH gateway returned HTTP \(status).")
        }
    }

    private func followLiveshare(_ endpoint: String, args: [String: Any], at url: URL,
                                 receive: ([String: Any]) throws -> Bool) async throws {
        let id = Int.random(in: 1...0x7fff_ff00)
        defer {
            Task { _ = try? await postJSON(["op": "stream-cancel", "id": id], to: url) }
        }
        let opened = try await postJSON(["op": "stream-open", "id": id, "endpoint": endpoint,
                                         "payload": ["args": args]], to: url, timeout: liveshareReadTimeout)
        if let failure = opened["failure"] as? [String: Any] {
            throw Failure(failure["message"] as? String ?? "DSH Liveshare refused the stream.")
        }
        if opened["end"] as? Bool == true { return }
        while !Task.isCancelled {
            let frame = try await postJSON(["op": "stream-next", "id": id], to: url, timeout: liveshareReadTimeout)
            if let failure = frame["failure"] as? [String: Any] {
                throw Failure(failure["message"] as? String ?? "DSH Liveshare closed the stream.")
            }
            if frame["end"] as? Bool == true { return }
            let values = frame["values"] as? [[String: Any]] ?? (frame["value"] as? [String: Any]).map { [$0] } ?? []
            for value in values {
                if try receive(value) { return }
            }
        }
        try Task.checkCancellation()
    }

    private func baseline(_ endpoint: String, args: [String: Any], kind: String) async throws -> [String: Any] {
        var baseline: [String: Any]?
        try await readStream(endpoint, args: args) { frame in
            guard frame["type"] as? String == kind else { return false }
            baseline = frame["value"] as? [String: Any]
            return true
        }
        guard let baseline else { throw Failure("DSH did not return a baseline.") }
        return baseline
    }

    private func readStream(_ endpoint: String, args: [String: Any],
                            receive: ([String: Any]) throws -> Bool) async throws {
        if let liveshareRPC {
            try await followLiveshare(endpoint, args: args, at: liveshareRPC, receive: receive)
            return
        }
        guard var components = URLComponents(url: baseURL.appending(path: "api/remote.mux"), resolvingAgainstBaseURL: true) else {
            throw Failure("Invalid DSH gateway URL.")
        }
        components.scheme = components.scheme == "https" ? "wss" : "ws"
        guard let url = components.url else { throw Failure("Invalid DSH gateway URL.") }
        var request = URLRequest(url: url)
        for (field, value) in HTTPCookie.requestHeaderFields(with: session.configuration.httpCookieStorage?.cookies(for: baseURL) ?? []) {
            request.setValue(value, forHTTPHeaderField: field)
        }
        let socket = session.webSocketTask(with: request)
        socket.maximumMessageSize = 32 * 1024 * 1024
        socket.resume()
        defer { socket.cancel(with: .normalClosure, reason: nil) }
        let timeout = Task {
            try? await Task.sleep(for: .seconds(15))
            if !Task.isCancelled { socket.cancel(with: .goingAway, reason: nil) }
        }
        defer { timeout.cancel() }
        let id = UUID().uuidString
        let body = try JSONSerialization.data(withJSONObject: [
            "type": "open", "streamId": id, "endpoint": endpoint, "payload": ["args": args]
        ])
        try await withTaskCancellationHandler {
            try await socket.send(.string(String(decoding: body, as: UTF8.self)))
            while true {
                try Task.checkCancellation()
                let message = try await socket.receive()
                let data: Data
                switch message {
                case .string(let text): data = Data(text.utf8)
                case .data(let bytes): data = bytes
                @unknown default: continue
                }
                let frame = try object(data)
                guard frame["streamId"] as? String == id else { continue }
                if let value = frame["value"] as? [String: Any] {
                    timeout.cancel()
                    if try receive(value) { return }
                }
                if frame["type"] as? String == "end" || frame["type"] as? String == "error" {
                    throw Failure("DSH closed the \(endpoint) stream.")
                }
            }
        } onCancel: {
            socket.cancel(with: .goingAway, reason: nil)
        }
    }

    private func object(_ data: Data) throws -> [String: Any] {
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw Failure("Unexpected DSH response.")
        }
        return object
    }

    private func decode<T: Decodable>(_ type: T.Type, from object: [String: Any]) throws -> T {
        try JSONDecoder().decode(type, from: JSONSerialization.data(withJSONObject: object))
    }

    struct Failure: LocalizedError {
        let errorDescription: String?
        init(_ message: String) { errorDescription = message }
    }
}
