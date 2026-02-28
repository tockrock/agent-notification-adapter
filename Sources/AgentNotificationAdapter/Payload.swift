import Foundation

extension AgentNotificationAdapter {
    func parsePayload(from raw: String) -> [String: Any]? {
        guard
            let data = raw.data(using: .utf8),
            let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        return obj
    }

    func extractEventKey(from payload: [String: Any]?) -> String {
        guard let obj = payload else { return "" }
        // Each CLI uses a different field name for the event type
        return obj["hook_event_name"] as? String   // Claude Code
            ?? obj["event_type"] as? String        // Gemini CLI (standard hooks)
            ?? obj["event"] as? String             // Gemini CLI (standard hooks fallback)
            ?? obj["notification_type"] as? String // Gemini CLI (Notification hook)
            ?? obj["type"] as? String              // Codex CLI
            ?? ""
    }
}
