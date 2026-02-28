import ArgumentParser
import Foundation

@main
struct AgentNotificationAdapter: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "agent-notification-adapter",
        abstract: "Receive and display notifications from AI agent CLIs for comparison."
    )

    @Option(name: .shortAndLong, help: "Agent name tag (e.g. claude, codex, gemini)")
    var agent: String = "unknown"

    @Option(name: .shortAndLong, help: "File path to append log output (default: ~/.agent-notifications.log)")
    var log: String?

    @Flag(name: .long, help: "Disable writing to the log file")
    var noFile: Bool = false

    @Flag(inversion: .prefixedNo, help: "Send macOS notification via terminal-notifier (default: on)")
    var notify: Bool = true

    @Argument(help: "JSON payload (if omitted, reads from stdin — used by Claude Code and Gemini CLI)")
    var json: String?

    private var resolvedLogPath: String {
        log ?? (FileManager.default.homeDirectoryForCurrentUser.path + "/.agent-notifications.log")
    }

    mutating func run() throws {
        let raw: String
        if let json {
            // Codex CLI passes JSON as a command argument
            raw = json
        } else {
            // Claude Code and Gemini CLI pipe JSON via stdin
            raw = readStdin()
        }

        let eventKey = extractEventKey(from: raw)
        let output = format(raw: raw, eventKey: eventKey)

        // Write to stderr so it's visible in a terminal without interfering with
        // hook stdout parsing (Gemini requires stdout to be valid JSON only)
        fputs(output + "\n", stderr)

        // Always write to the log file unless explicitly disabled
        if !noFile {
            appendToFile(content: output + "\n", path: resolvedLogPath)
        }

        if notify {
            sendNotification(eventKey: eventKey)
        }

        // stdout is intentionally silent — hooks treat empty stdout as "proceed"
    }

    private func readStdin() -> String {
        var lines: [String] = []
        while let line = readLine(strippingNewline: false) {
            lines.append(line)
        }
        return lines.joined()
    }

    private func extractEventKey(from raw: String) -> String {
        guard
            let data = raw.data(using: .utf8),
            let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return "" }
        // Each CLI uses a different field name for the event type
        return obj["hook_event_name"] as? String   // Claude Code
            ?? obj["event_type"] as? String        // Gemini CLI (standard hooks)
            ?? obj["event"] as? String             // Gemini CLI (standard hooks fallback)
            ?? obj["notification_type"] as? String // Gemini CLI (Notification hook)
            ?? obj["type"] as? String              // Codex CLI
            ?? ""
    }

    private func format(raw: String, eventKey: String) -> String {
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let separator = String(repeating: "═", count: 46)
        let divider   = String(repeating: "─", count: 46)
        let eventHint = eventKey.isEmpty ? "" : "\nevent: \(eventKey)"
        let pretty = prettyPrint(raw) ?? "[PARSE ERROR]\n\(raw)"

        return """
        \(separator)
        [\(agent)] \(timestamp)\(eventHint)
        \(divider)
        \(pretty)
        \(separator)
        """
    }

    private func sendNotification(eventKey: String) {
        let message = eventKey.isEmpty ? "event received" : eventKey
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/local/bin/terminal-notifier")
        process.arguments = ["-title", agent, "-message", message]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try? process.run()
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

    private func appendToFile(content: String, path: String) {
        let url = URL(fileURLWithPath: path)
        guard let data = content.data(using: .utf8) else { return }
        if FileManager.default.fileExists(atPath: path) {
            guard let handle = try? FileHandle(forWritingTo: url) else { return }
            handle.seekToEndOfFile()
            handle.write(data)
            try? handle.close()
        } else {
            try? data.write(to: url)
        }
    }
}
