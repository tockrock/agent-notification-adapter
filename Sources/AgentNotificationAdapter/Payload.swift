import Foundation

// MARK: - Protocol

protocol AgentPayload {
    var eventKey: String { get }
    var notificationMessage: String? { get }
    var sessionId: String? { get }
    var cwd: String? { get }
    var isIdle: Bool { get }
}

extension AgentPayload {
    var isIdle: Bool { false }
}

// MARK: - Per-agent implementations

struct ClaudePayload: AgentPayload {
    let eventKey: String
    let notificationMessage: String?
    let sessionId: String?
    let cwd: String?
    let isIdle: Bool

    init(_ dict: [String: Any]) {
        eventKey            = dict["hook_event_name"] as? String ?? ""
        notificationMessage = dict["last_assistant_message"] as? String
                           ?? dict["message"] as? String
        sessionId           = dict["session_id"] as? String
        cwd                 = dict["cwd"] as? String
        isIdle              = dict["notification_type"] as? String == "idle_prompt"
    }
}

struct GeminiPayload: AgentPayload {
    let eventKey: String
    let notificationMessage: String?
    let sessionId: String?
    let cwd: String?

    init(_ dict: [String: Any]) {
        eventKey            = dict["event_type"] as? String
                           ?? dict["event"] as? String
                           ?? dict["notification_type"] as? String
                           ?? ""
        notificationMessage = dict["message"] as? String
                           ?? dict["prompt_response"] as? String
        sessionId           = dict["session_id"] as? String
        cwd                 = dict["cwd"] as? String
    }
}

struct CodexPayload: AgentPayload {
    let eventKey: String
    let notificationMessage: String?
    let sessionId: String?
    let cwd: String?

    init(_ dict: [String: Any]) {
        eventKey            = dict["type"] as? String ?? ""
        notificationMessage = dict["last-assistant-message"] as? String
        sessionId           = dict["thread-id"] as? String
        cwd                 = dict["cwd"] as? String
    }
}

struct UnknownAgentPayload: AgentPayload {
    let eventKey: String
    let notificationMessage: String? = nil
    let sessionId: String? = nil
    let cwd: String?

    init(_ dict: [String: Any]) {
        eventKey = dict["hook_event_name"] as? String
                ?? dict["event_type"] as? String
                ?? dict["event"] as? String
                ?? dict["notification_type"] as? String
                ?? dict["type"] as? String
                ?? ""
        cwd      = dict["cwd"] as? String
    }
}

// MARK: - Factory

func parseJSON(from raw: String) -> [String: Any]? {
    guard
        let data = raw.data(using: .utf8),
        let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    else { return nil }
    return obj
}

func makePayload(agent: String, from dict: [String: Any]) -> any AgentPayload {
    switch agent.lowercased() {
    case "claude": return ClaudePayload(dict)
    case "gemini": return GeminiPayload(dict)
    case "codex":  return CodexPayload(dict)
    default:       return UnknownAgentPayload(dict)
    }
}
