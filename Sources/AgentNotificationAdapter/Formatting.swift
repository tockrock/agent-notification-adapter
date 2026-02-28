import Foundation

extension AgentNotificationAdapter {
    func format(raw: String, eventKey: String) -> String {
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let separator = String(repeating: "═", count: 46)
        let divider   = String(repeating: "─", count: 46)
        let eventHint = eventKey.isEmpty ? "" : "\nevent: \(eventKey)"
        let pretty = prettyPrint(raw) ?? "[PARSE ERROR]\n\(raw)"

        return """
        \(separator)
        [\(agent.rawValue)] \(timestamp)\(eventHint)
        \(divider)
        \(pretty)
        \(separator)
        """
    }

    private func prettyPrint(_ raw: String) -> String? {
        guard
            let data = raw.data(using: .utf8),
            let obj = try? JSONSerialization.jsonObject(with: data),
            let pretty = try? JSONSerialization.data(
                withJSONObject: obj,
                options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            )
        else { return nil }
        return String(data: pretty, encoding: .utf8)
    }
}
