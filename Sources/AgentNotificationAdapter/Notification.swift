import Foundation
import Subprocess

struct TerminalNotification {
    let title: String
    let message: String
    let group: String?

    init(agent: String, eventKey: String, payload: [String: Any]) {
        // Title: agent + project directory name derived from cwd
        let cwd = payload["cwd"] as? String ?? ""
        let project = cwd.isEmpty ? "" : URL(fileURLWithPath: cwd).lastPathComponent
        title = project.isEmpty ? agent : "\(agent) — \(project)"

        // Message: prefer the agent's human-readable content over the event key
        message = payload["last_assistant_message"] as? String // Claude Code Stop
            ?? payload["message"] as? String                   // Claude Code Notification / Gemini Notification
            ?? payload["prompt_response"] as? String           // Gemini AfterAgent
            ?? payload["last-assistant-message"] as? String    // Codex CLI
            ?? (eventKey.isEmpty ? "event received" : eventKey) // fallback

        // Session ID → -group so a new notification replaces the previous one
        group = payload["session_id"] as? String               // Claude Code / Gemini
            ?? payload["thread-id"] as? String                 // Codex CLI
    }

    func send() async throws {
        var args = ["-title", title, "-message", message]
        if let group {
            args += ["-group", group]
        }
        _ = try await Subprocess.run(
            .name("terminal-notifier"),
            arguments: Arguments(args),
            output: .discarded,
            error: .discarded
        )
    }
}

extension AgentNotificationAdapter {
    func sendNotification(eventKey: String, payload: [String: Any]) async throws {
        try await TerminalNotification(agent: agent, eventKey: eventKey, payload: payload).send()
    }
}
