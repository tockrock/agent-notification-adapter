import Foundation

extension AgentNotificationAdapter {
    func format(raw: String, dict: [String: Any]?, eventKey: String) -> String {
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let separator = String(repeating: "═", count: 46)
        let divider   = String(repeating: "─", count: 46)
        let eventHint = eventKey.isEmpty ? "" : "\nevent: \(eventKey)"
        let pretty = dict.flatMap { prettyPrint($0) } ?? "[PARSE ERROR]\n\(raw)"

        return """
        \(separator)
        [\(agent.rawValue)] \(timestamp)\(eventHint)
        \(divider)
        \(pretty)
        \(separator)
        """
    }

    private func prettyPrint(_ dict: [String: Any]) -> String? {
        guard let pretty = try? JSONSerialization.data(
            withJSONObject: dict,
            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        ) else { return nil }
        return String(data: pretty, encoding: .utf8)
    }
}
