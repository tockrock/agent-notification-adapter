import ArgumentParser
import Foundation
import Subprocess

@main
struct AgentNotificationAdapter: AsyncParsableCommand {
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

    mutating func run() async throws {
        let raw: String
        if let json {
            // Codex CLI passes JSON as a command argument
            raw = json
        } else {
            // Claude Code and Gemini CLI pipe JSON via stdin
            raw = readStdin()
        }

        let payload = parsePayload(from: raw)
        let eventKey = extractEventKey(from: payload)
        let output = format(raw: raw, eventKey: eventKey)

        // Write to stderr so it's visible in a terminal without interfering with
        // hook stdout parsing (Gemini requires stdout to be valid JSON only)
        fputs(output + "\n", stderr)

        // Always write to the log file unless explicitly disabled
        if !noFile {
            appendToFile(content: output + "\n", path: resolvedLogPath)
        }

        if notify {
            try await sendNotification(eventKey: eventKey, payload: payload ?? [:])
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

    private func parsePayload(from raw: String) -> [String: Any]? {
        guard
            let data = raw.data(using: .utf8),
            let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        return obj
    }

    private func extractEventKey(from payload: [String: Any]?) -> String {
        guard let obj = payload else { return "" }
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

    private func sendNotification(eventKey: String, payload: [String: Any]) async throws {
        // Title: agent + project directory name derived from cwd
        let cwd = payload["cwd"] as? String ?? ""
        let project = cwd.isEmpty ? "" : URL(fileURLWithPath: cwd).lastPathComponent
        let title = project.isEmpty ? agent : "\(agent) — \(project)"

        // Message: prefer the agent's human-readable content over the event key
        let message = payload["message"] as? String                // Claude Code Notification / Gemini Notification
            ?? payload["prompt_response"] as? String               // Gemini AfterAgent
            ?? payload["last-assistant-message"] as? String        // Codex CLI
            ?? (eventKey.isEmpty ? "event received" : eventKey)    // fallback

        // Session ID → -group so a new notification replaces the previous one
        let sessionId = payload["session_id"] as? String           // Claude Code / Gemini
            ?? payload["thread-id"] as? String                     // Codex CLI

        var args = ["-title", title, "-message", message]
        if let sessionId {
            args += ["-group", sessionId]
        }

        _ = try await Subprocess.run(
            .name("terminal-notifier"),
            arguments: Arguments(args),
            output: .discarded,
            error: .discarded
        )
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
