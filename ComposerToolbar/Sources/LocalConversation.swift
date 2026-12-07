import Foundation

struct ConversationMessage: Codable, Identifiable, Equatable {
    enum Sender: String, Codable {
        case local, peer
    }

    let id: UUID
    let sender: Sender
    let text: String
    let sentAt: Date

    // func isContiguous(with other: ConversationMessage) -> Bool {
    //     sender == other.sender && abs(sentAt.timeIntervalSince(other.sentAt)) <= 60
    // }
}

@MainActor
struct LocalConversation {
    var fileURL = URL.applicationSupportDirectory.appending(path: "conversation.json")

    func messages() throws -> [ConversationMessage] {
        do {
            return try JSONDecoder().decode([ConversationMessage].self, from: Data(contentsOf: fileURL))
        } catch CocoaError.fileReadNoSuchFile {
            return []
        }
    }

    @discardableResult
    func append(_ text: String, from sender: ConversationMessage.Sender, sentAt: Date = .now) throws -> [ConversationMessage] {
        var history = try messages()
        history.append(ConversationMessage(id: UUID(), sender: sender, text: text, sentAt: sentAt))
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try JSONEncoder().encode(history).write(to: fileURL, options: .atomic)
        return history
    }
}
