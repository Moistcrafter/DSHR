import Foundation
import Observation

struct DSHChangeSummary: Decodable {
    struct File: Decodable, Identifiable {
        var path: String
        var display: String
        var added: Int
        var deleted: Int
        var id: String { path }
    }

    var files: [File]
    var total: Int
    var added: Int
    var deleted: Int
}

struct DSHTurn: Identifiable {
    struct PresentedFile: Identifiable {
        let id: String
        let path: String
        let description: String
    }
    struct ImageAttachment: Identifiable {
        let id: String
        let reference: [String: Any]

        var name: String { reference["name"] as? String ?? "Image attachment" }
    }

    struct Activity: Identifiable {
        enum Kind { case reasoning, commentary, context, tool, prompt, command }
        var id: String
        var kind: Kind
        var title: String
        var input = ""
        var output = ""
        var parent: String?
        var failed: Bool?
        var images: [ImageAttachment] = []
        var toolName: String?
        var timestamp: Date?
        var requestID: String?
    }

    var id: Int
    var firstSequence = -1
    var prompts: [String] = []
    var promptRequestIDs: [String?] = []
    var activity: [Activity] = []
    var markdown = ""
    var images: [ImageAttachment] = []
    var started: Date?
    var ended: Date?
    var endSequence: Int?
    var endReason: String?
    var failureMessage: String?
    var changesSequence: Int?
    var presentedFiles: [PresentedFile] = []
}

@MainActor @Observable
final class DSHTurns {
    let sessionID: String
    let remote: DSHRemote
    let workingDirectory: String?
    let branch: ((Int) async throws -> Void)?
    private(set) var turns: [DSHTurn] = []
    private(set) var loading = true
    private(set) var hasSnapshot = false
    private(set) var error: String?
    private(set) var active: Attempt?
    private(set) var isRunning = false
    private(set) var hasOlderHistory = false
    private(set) var loadingOlder = false
    var unconfirmedSends: Set<String> = []
    @ObservationIgnored weak var sendEntryView: CKMessageEntryView?
    var confirmedSendSources: [String: CGRect] = [:]
    private(set) var latestAcceptedSendID: String?
    struct AcceptedPrompt: Identifiable {
        let id: String
        let text: String
        var attachments: [DSHRemote.UploadAttachment] = []
    }
    private(set) var acceptedPrompts: [AcceptedPrompt] = []
    struct InboxPrompt: Identifiable {
        let id: String
        let sequence: Int
        let requestID: String?
        let text: String
    }
    private(set) var inboxPrompts: [InboxPrompt] = []
    private var inboxMessageIDs: Set<String> = []
    private var assistantRevision: Int?
    private var cursor = -1
    private var durableEvents: [Int: [String: Any]] = [:]
    private enum FollowFailure: Error { case interruptedSequence }

    struct Attempt {
        var id: String
        var turn: Int
        var nextIndex: Int
        var markdown = ""
        var reasoning = ""
        var tools: [DSHTurn.Activity] = []

        private var toolArguments: [String: String] = [:]

        mutating func updateTool(id: String, name: String?, arguments: String) {
            toolArguments[id, default: ""] += arguments
            let index = tools.firstIndex { $0.id == id }
            let name = name ?? index.flatMap { tools[$0].toolName } ?? "Tool"
            let tool = DSHTurns.toolActivity(id: id, name: name, arguments: toolArguments[id])
            if let index {
                tools[index] = tool
            } else {
                tools.append(tool)
            }
        }
    }

    init(sessionID: String, remote: DSHRemote, workingDirectory: String? = nil, branch: ((Int) async throws -> Void)? = nil) {
        self.sessionID = sessionID
        self.remote = remote
        self.workingDirectory = workingDirectory
        self.branch = branch
    }

    func workspaceImagePath(_ source: String, relativeTo directory: String? = nil) -> String? {
        guard let parts = URLComponents(string: source), parts.scheme == nil, parts.host == nil,
              let path = parts.percentEncodedPath.removingPercentEncoding, !path.isEmpty,
              !path.hasPrefix("//"), !path.hasPrefix("\\"), path.rangeOfCharacter(from: .controlCharacters) == nil else { return nil }
        if path.hasPrefix("/") { return path }
        guard let base = directory ?? workingDirectory, base.hasPrefix("/") else { return nil }
        return URL(fileURLWithPath: base, isDirectory: true).appending(path: path).standardizedFileURL.path
    }

    func connect() async {
        while !Task.isCancelled {
            do {
                try await remote.follow(sessionID) { frame in
                    if frame["type"] as? String == "assistant-stream",
                       let sample = frame["frame"] as? [String: Any],
                       let revision = sample["revision"] as? Int {
                        if let assistantRevision, revision != assistantRevision + 1 {
                            throw FollowFailure.interruptedSequence
                        }
                        assistantRevision = revision
                    }
                    if frame["type"] as? String == "assistant-stream",
                       let sample = frame["frame"] as? [String: Any],
                       sample["type"] as? String == "chunk",
                       let active, sample["attemptId"] as? String == active.id,
                       let index = sample["index"] as? Int, index > active.nextIndex {
                        throw FollowFailure.interruptedSequence
                    }
                    apply(frame)
                }
            } catch FollowFailure.interruptedSequence {
                try? await Task.sleep(for: .milliseconds(250))
            } catch {
                guard !Task.isCancelled else { return }
                loading = false
                self.error = error.localizedDescription
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    func apply(_ frame: [String: Any]) {
        defer {
            let running = active != nil || (turns.last.map { $0.started != nil && $0.ended == nil } ?? false)
            if isRunning != running { isRunning = running }
        }
        switch frame["type"] as? String {
        case "snapshot":
            let hadHistory = !durableEvents.isEmpty
            active = nil
            assistantRevision = (frame["assistantStream"] as? [String: Any])?["revision"] as? Int
            mergeRecords(frame)
            if !hadHistory || frame["hasMore"] as? Bool == false {
                hasOlderHistory = frame["hasMore"] as? Bool == true
            }
            rebuildTurns()
            cursor = frame["cursor"] as? Int ?? cursor
            if let baseline = frame["assistantStream"] as? [String: Any],
               let attempt = baseline["activeAttempt"] as? [String: Any],
               let id = attempt["attemptId"] as? String, let turn = attempt["turn"] as? Int {
                _ = turnIndex(turn)
                active = Attempt(id: id, turn: turn, nextIndex: attempt["nextIndex"] as? Int ?? 0,
                                 markdown: Self.streamText(attempt["stream"], kind: "text"),
                                 reasoning: Self.streamText(attempt["stream"], kind: "reasoning"))
                for record in attempt["stream"] as? [[String: Any]] ?? [] where record["type"] as? String == "tool-call-chunks" {
                    guard let id = record["id"] as? String else { continue }
                    active?.updateTool(id: id, name: record["name"] as? String, arguments: (record["args"] as? [String] ?? []).joined())
                }
            }
            loading = false
            hasSnapshot = true
            error = nil
        case "event":
            if let event = frame["event"] as? [String: Any], let seq = event["seq"] as? Int, seq > cursor {
                durableEvents[seq] = event
                applyEvent(event)
            }
        case "assistant-stream":
            if let sample = frame["frame"] as? [String: Any] { applySample(sample) }
        default:
            break
        }
    }

    func showAcceptedPrompt(_ text: String, attachments: [DSHRemote.UploadAttachment] = [], requestID: String, from source: CGRect) {
        confirmedSendSources[requestID] = source
        unconfirmedSends.remove(requestID)
        if !inboxPrompts.contains(where: { $0.requestID == requestID }),
           !turns.contains(where: { $0.activity.contains { $0.requestID == requestID } }) {
            acceptedPrompts.append(AcceptedPrompt(id: requestID, text: text, attachments: attachments))
        }
        latestAcceptedSendID = requestID
    }

    func finishSendAnimation(_ requestID: String) {
        confirmedSendSources.removeValue(forKey: requestID)
        if turns.contains(where: { $0.activity.contains { $0.requestID == requestID } }) {
            acceptedPrompts.removeAll { $0.id == requestID }
        }
    }

    func loadOlderHistory(prepare: ([String]) async -> Void) async -> Bool {
        guard hasOlderHistory, !loadingOlder, let oldest = durableEvents.keys.min() else { return false }
        loadingOlder = true
        defer { loadingOlder = false }
        do {
            let page = try await remote.history(sessionID, before: oldest)
            let texts = (page["records"] as? [[String: Any]] ?? []).compactMap { record -> String? in
                guard let event = record["event"] as? [String: Any],
                      let type = event["type"] as? String, type == "assistant/message" || type == "assistant/attempt",
                      let data = event["data"] as? [String: Any] else { return nil }
                let text = Self.content((data["message"] as? [String: Any])?["content"], kind: "text")
                return text.isEmpty ? Self.streamText(data["stream"], kind: "text") : text
            }
            await prepare(texts)
            guard !Task.isCancelled else { return false }
            let previousCount = durableEvents.count
            mergeRecords(page)
            hasOlderHistory = page["hasMore"] as? Bool == true && durableEvents.count > previousCount
            guard durableEvents.count > previousCount else { return false }
            let previousCursor = cursor
            let currentAttempt = active
            rebuildTurns()
            cursor = max(cursor, previousCursor)
            active = currentAttempt
            return true
        } catch {
            guard !Task.isCancelled else { return false }
            self.error = error.localizedDescription
            return false
        }
    }

    private func mergeRecords(_ frame: [String: Any]) {
        for record in frame["records"] as? [[String: Any]] ?? [] {
            if let event = record["event"] as? [String: Any], let seq = event["seq"] as? Int {
                durableEvents[seq] = event
            }
        }
    }

    private func rebuildTurns() {
        turns = []
        inboxPrompts = []
        inboxMessageIDs = []
        cursor = -1
        for sequence in durableEvents.keys.sorted() {
            if let event = durableEvents[sequence] { applyEvent(event) }
        }
    }

    private func applySample(_ frame: [String: Any]) {
        guard let id = frame["attemptId"] as? String else { return }
        switch frame["type"] as? String {
        case "start":
            guard let turn = frame["turn"] as? Int else { return }
            _ = turnIndex(turn)
            active = Attempt(id: id, turn: turn, nextIndex: 0)
        case "chunk":
            guard var attempt = active, attempt.id == id, frame["index"] as? Int == attempt.nextIndex,
                  let chunk = frame["chunk"] as? [String: Any] else { return }
            attempt.nextIndex += 1
            if chunk["type"] as? String == "text-delta" { attempt.markdown += chunk["text"] as? String ?? "" }
            if chunk["type"] as? String == "reasoning-delta" { attempt.reasoning += chunk["text"] as? String ?? "" }
            if chunk["type"] as? String == "tool-call-delta", let callID = chunk["id"] as? String {
                attempt.updateTool(id: callID, name: chunk["name"] as? String,
                                   arguments: chunk["argumentsDelta"] as? String ?? "")
            }
            active = attempt
        case "end":
            if active?.id == id, (frame["outcome"] as? [String: Any])?["kind"] as? String == "abandoned" {
                active = nil
            }
        default:
            break
        }
    }

    private func applyEvent(_ event: [String: Any]) {
        guard let seq = event["seq"] as? Int, seq > cursor,
              let type = event["type"] as? String, let data = event["data"] as? [String: Any] else { return }
        cursor = seq
        let turn = data["turn"] as? Int ?? turns.last?.id
        let date = (event["time"] as? Double).map { Date(timeIntervalSince1970: $0 / 1000) }
        switch type {
        case "agent/inbox/spliced":
            for message in data["inserted"] as? [[String: Any]] ?? [] {
                guard message["role"] as? String == "user", let id = message["id"] as? String else { continue }
                let source = message["source"] as? [String: Any]
                guard source?["kind"] as? String == "user" || source?["type"] as? String == "user-rpc" else { continue }
                let text = Self.content(message["content"], kind: "text")
                guard !text.isEmpty, inboxMessageIDs.insert(id).inserted else { continue }
                let requestID = source?["rpcId"] as? String
                inboxPrompts.append(InboxPrompt(id: id, sequence: seq, requestID: requestID, text: text))
                if let requestID { acceptedPrompts.removeAll { $0.id == requestID } }
            }
        case "turn/start":
            if let turn {
                let index = turnIndex(turn)
                turns[index].started = date
            }
        case "user/message", "developer/message":
            let source = data["source"] as? [String: Any]
            let producer = source?["kind"] as? String
            if type == "developer/message" || (source != nil && producer != "user" && source?["type"] as? String != "user-rpc") {
                let title = producer.map { "Context injection · \($0)" } ?? "Context injection"
                let index = turnIndex(turns.last?.ended != nil ? -(seq + 1) : turn ?? -(seq + 1))
                turns[index].activity.append(.init(id: "context-\(seq)", kind: .context, title: title,
                                                   output: Self.content(data["content"], kind: "text")))
                return
            }
            let messageID = data["id"] as? String
            let pending = inboxPrompts.first { $0.id == messageID }
            let text = Self.content(data["content"], kind: "text")
            guard !text.isEmpty else { return }
            let id = turns.last?.ended != nil ? -(seq + 1) : turn ?? -(seq + 1)
            let index = turnIndex(id)
            let requestID = source?["rpcId"] as? String ?? pending?.requestID
            turns[index].activity.append(.init(id: "prompt-\(requestID ?? messageID ?? String(seq))",
                                               kind: .prompt, title: "", output: text,
                                               timestamp: date, requestID: requestID))
            inboxPrompts.removeAll { $0.id == messageID }
            if let requestID { acceptedPrompts.removeAll { $0.id == requestID } }
        case "assistant/message", "assistant/attempt":
            guard let turn else { return }
            let index = turnIndex(turn)
            let content = (data["message"] as? [String: Any])?["content"]
            turns[index].images += Self.images(content, sequence: seq)
            let text = Self.content(content, kind: "text")
            let reasoning = Self.content(content, kind: "reasoning")
            let committed = text.isEmpty ? Self.streamText(data["stream"], kind: "text") : text
            let thought = reasoning.isEmpty ? Self.streamText(data["stream"], kind: "reasoning") : reasoning
            if !thought.isEmpty {
                turns[index].activity.append(.init(id: "reasoning-\(seq)", kind: .reasoning, title: "Thought", output: thought))
            }
            if !committed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                turns[index].activity.append(.init(id: "reply-\(seq)", kind: .commentary, title: "",
                                                   output: committed, timestamp: date))
                if !turns[index].markdown.isEmpty { turns[index].markdown += "\n\n" }
                turns[index].markdown += committed
            }
            for block in content as? [[String: Any]] ?? [] where block["type"] as? String == "tool-call" {
                guard let id = block["id"] as? String, let name = block["name"] as? String,
                      !turns[index].activity.contains(where: { $0.id == id }) else { continue }
                turns[index].activity.append(Self.toolActivity(id: id, name: name, arguments: block["arguments"]))
            }
            if active?.turn == turn { active = nil }
        case "command/run", "compaction/start":
            let compact = type == "compaction/start"
            guard !compact || data["sourceCommandId"] == nil,
                  let id = data[compact ? "compactionId" : "commandId"] as? String else { return }
            let name = compact ? "compact" : data["name"] as? String ?? "command"
            let index = turnIndex(turn ?? -(seq + 1))
            turns[index].activity.append(.init(id: id, kind: .command, title: name == "compact" ? "Compacting…" : "/\(name)",
                                               input: data["args"] as? String ?? "", toolName: name, timestamp: date))
        case "compaction/summary":
            guard let id = (data["sourceCommandId"] ?? data["compactionId"]) as? String,
                  let index = turns.lastIndex(where: { $0.activity.contains { $0.id == id } }),
                  let row = turns[index].activity.firstIndex(where: { $0.id == id }),
                  let count = (data["shadowedSeqs"] as? [Int])?.count,
                  let tokens = data["shadowedTokenCount"] as? Int else { return }
            turns[index].activity[row].output = "Compacted \(count) history items (~\(tokens) tokens)"
        case "command/done", "compaction/end":
            let compact = type == "compaction/end"
            guard let id = data[compact ? "compactionId" : "commandId"] as? String,
                  let index = turns.lastIndex(where: { $0.activity.contains { $0.id == id } }),
                  let row = turns[index].activity.firstIndex(where: { $0.id == id }) else { return }
            let name = turns[index].activity[row].toolName ?? "command"
            turns[index].activity[row].title = "/\(name)"
            let error = data["error"] as? String
            if let text = error ?? data["text"] as? String,
               name != "compact" || error != nil || data["kind"] as? String == "error" || turns[index].activity[row].output.isEmpty {
                turns[index].activity[row].output = text
            } else if compact, turns[index].activity[row].output.isEmpty {
                turns[index].activity[row].output = "Compaction finished"
            }
            turns[index].activity[row].failed = error != nil || data["kind"] as? String == "error"
        case "tool/call", "tool/ptc-dispatch-start", "tool/ptc-dispatch":
            guard let id = (data["subCallId"] ?? data["callId"]) as? String else { return }
            let parent = data["parentCallId"] as? String
            let owner = parent.flatMap { key in turns.lastIndex { $0.activity.contains { $0.id == key } } }
            guard let index = owner ?? turn.map(turnIndex) else { return }
            let isResult = type == "tool/ptc-dispatch"
            let resultImages = Self.images(data["content"], sequence: seq)
            if let existing = turns[index].activity.firstIndex(where: { $0.id == id }) {
                if !isResult {
                    let recorded = Self.toolActivity(id: id, name: data["name"] as? String ?? "Tool",
                                                     arguments: data["arguments"])
                    turns[index].activity[existing].title = recorded.title
                    turns[index].activity[existing].input = recorded.input
                    turns[index].activity[existing].parent = parent
                    return
                }
                turns[index].activity[existing].output = Self.content(data["content"], kind: "text")
                turns[index].activity[existing].images = resultImages
                turns[index].activity[existing].failed = data["isError"] as? Bool ?? false
            } else {
                let name = data["name"] as? String ?? "Tool"
                let args = data["arguments"]
                var activity = Self.toolActivity(id: id, name: name, arguments: args)
                activity.output = Self.content(data["content"], kind: "text")
                activity.parent = parent
                activity.failed = isResult ? data["isError"] as? Bool ?? false : nil
                activity.images = resultImages
                turns[index].activity.append(activity)
            }
        case "tool/result":
            guard let message = data["message"] as? [String: Any], let id = message["toolCallId"] as? String,
                  let index = turns.lastIndex(where: { $0.activity.contains { $0.id == id } }),
                  let tool = turns[index].activity.firstIndex(where: { $0.id == id }) else { return }
            turns[index].activity[tool].output = Self.content(message["content"], kind: "text")
            turns[index].activity[tool].images = Self.images(message["content"], sequence: seq)
            turns[index].activity[tool].failed = message["isError"] as? Bool ?? false
        case "turn/end":
            guard let turn else { return }
            let index = turnIndex(turn)
            turns[index].ended = date
            turns[index].endSequence = seq
            let reason = data["reason"] as? [String: Any]
            turns[index].endReason = reason?["kind"] as? String
            if let failure = reason?["error"] as? [String: Any] {
                turns[index].failureMessage = failure["code"] as? String == "MISSING_CREDENTIAL"
                    ? "The connected DSH host needs a credential for this model."
                    : failure["message"] as? String
            }
            if active?.turn == turn { active = nil }
        case "workspace/changes":
            if let turn {
                let index = turnIndex(turn)
                turns[index].changesSequence = seq
            }
        case "deliverables/presented":
            if let turn, let files = data["files"] as? [[String: Any]] {
                let index = turnIndex(turn)
                for file in files {
                    guard let path = file["path"] as? String, !path.isEmpty else { continue }
                    let presented = DSHTurn.PresentedFile(id: path, path: path, description: file["description"] as? String ?? "")
                    if let existing = turns[index].presentedFiles.firstIndex(where: { $0.path == path }) {
                        turns[index].presentedFiles[existing] = presented
                    } else {
                        turns[index].presentedFiles.append(presented)
                    }
                }
            }
        default:
            break
        }
    }

    private func turnIndex(_ id: Int) -> Int {
        if let index = turns.lastIndex(where: { $0.id == id }) { return index }
        if id >= 0, let previous = turns.last, previous.id < 0 {
            turns[turns.count - 1].id = id
            return turns.count - 1
        }
        turns.append(DSHTurn(id: id, firstSequence: cursor))
        return turns.count - 1
    }

    private static func images(_ value: Any?, sequence: Int) -> [DSHTurn.ImageAttachment] {
        (value as? [[String: Any]] ?? []).enumerated().compactMap { offset, block in
            guard block["type"] as? String == "image",
                  let reference = block["attachment"] as? [String: Any],
                  reference["attachmentId"] is String else { return nil }
            return .init(id: "\(sequence):\(offset)", reference: reference)
        }
    }

    private static func content(_ value: Any?, kind: String) -> String {
        if let string = value as? String { return kind == "text" ? string : "" }
        return (value as? [[String: Any]] ?? []).compactMap {
            guard $0["type"] as? String == kind else { return nil }
            return $0["text"] as? String
        }.joined(separator: "\n")
    }

    private static func streamText(_ value: Any?, kind: String) -> String {
        (value as? [[String: Any]] ?? []).flatMap { record -> [String] in
            if record["type"] as? String == "\(kind)-chunks" { return record["texts"] as? [String] ?? [] }
            if let chunk = record["chunk"] as? [String: Any], chunk["type"] as? String == "\(kind)-delta",
               let text = chunk["text"] as? String { return [text] }
            return []
        }.joined()
    }

    nonisolated private static func toolActivity(id: String, name: String, arguments value: Any?) -> DSHTurn.Activity {
        var args = arguments(value)
        if args.isEmpty, let raw = value as? String {
            for key in ["code", "command", "cmd", "description", "title"] {
                let pattern = "\"" + key + "\"\\s*:\\s*\"((?:\\\\.|[^\"\\\\])*)"
                guard let regex = try? NSRegularExpression(pattern: pattern),
                      let match = regex.firstMatch(in: raw, range: NSRange(raw.startIndex..., in: raw)),
                      let range = Range(match.range(at: 1), in: raw) else { continue }
                let fragment = raw[range]
                var cursor = fragment.startIndex
                var end = fragment.endIndex
                while cursor < fragment.endIndex {
                    guard fragment[cursor] == "\\" else { fragment.formIndex(after: &cursor); continue }
                    let escape = cursor
                    fragment.formIndex(after: &cursor)
                    guard cursor < fragment.endIndex else { end = escape; break }
                    if fragment[cursor] == "u" {
                        fragment.formIndex(after: &cursor)
                        var digits = 0
                        while cursor < fragment.endIndex && digits < 4 && fragment[cursor].isHexDigit {
                            digits += 1
                            fragment.formIndex(after: &cursor)
                        }
                        if digits < 4 { end = escape; break }
                    } else {
                        guard "\"\\/bfnrt".contains(fragment[cursor]) else { end = escape; break }
                        fragment.formIndex(after: &cursor)
                    }
                }
                guard let data = ("\"" + fragment[..<end] + "\"").data(using: .utf8),
                      let decoded = try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed) as? String else { continue }
                args[key] = decoded
            }
        }
        let title: String
        switch name {
        case "job_list": title = "List background jobs · {}"
        case "job_output":
            title = (args["job_id"] as? String).map { "Read job output · \($0)" } ?? "Read job output"
        case "run_code":
            title = (args["description"] as? String).flatMap { $0.split(whereSeparator: \.isNewline).first.map(String.init) }.map { "Code · \($0)" } ?? "Code"
        default: title = args["description"] as? String ?? args["title"] as? String ?? name
        }
        let input = args["command"] as? String ?? args["cmd"] as? String ?? args["code"] as? String
            ?? (value as? String ?? jsonText(value))
        return .init(id: id, kind: .tool, title: title, input: input, toolName: name)
    }

    nonisolated private static func arguments(_ value: Any?) -> [String: Any] {
        if let value = value as? [String: Any] { return value }
        guard let value = value as? String else { return [:] }
        return (try? JSONSerialization.jsonObject(with: Data(value.utf8))) as? [String: Any] ?? [:]
    }

    nonisolated private static func jsonText(_ value: Any?) -> String {
        guard let value, JSONSerialization.isValidJSONObject(value),
              let data = try? JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys]) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }
}

