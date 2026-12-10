import Foundation

struct ConversationMessage: Identifiable, Codable, Equatable {
    let id: UUID
    var role: MessageRole
    var content: String
    var toolCalls: [ToolCall]?
    var toolCallId: String?
    var isStreaming: Bool
    var timestamp: Date

    enum MessageRole: String, Codable, Equatable {
        case user, assistant, tool
    }

    init(
        id: UUID = UUID(),
        role: MessageRole,
        content: String,
        toolCalls: [ToolCall]? = nil,
        toolCallId: String? = nil,
        isStreaming: Bool = false,
        timestamp: Date = .now
    ) {
        self.id = id
        self.role = role
        self.content = content
        self.toolCalls = toolCalls
        self.toolCallId = toolCallId
        self.isStreaming = isStreaming
        self.timestamp = timestamp
    }
}

struct ToolCall: Codable, Equatable {
    let id: String
    let name: String
    let arguments: String
}

struct ChatSession: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var startedAt: Date
    var updatedAt: Date
    var messages: [ConversationMessage]

    init(id: UUID, title: String, startedAt: Date, updatedAt: Date, messages: [ConversationMessage]) {
        self.id = id
        self.title = title
        self.startedAt = startedAt
        self.updatedAt = updatedAt
        self.messages = messages
    }
}

struct ToolResult {
    let toolCallId: String
    let content: String
}

enum ToolExecutionStatus: Equatable {
    case pending
    case running
    case completed(String)
    case failed(String)
}
