import Foundation
import Subprocess

extension AgentNotificationAdapter {
    func sendNotification(eventKey: String, payload: [String: Any]) async throws {
        // Title: agent + project directory name derived from cwd
        let cwd = payload["cwd"] as? String ?? ""
        let project = cwd.isEmpty ? "" : URL(fileURLWithPath: cwd).lastPathComponent
        let title = project.isEmpty ? agent : "\(agent) — \(project)"

        // Message: prefer the agent's human-readable content over the event key
        let message = payload["last_assistant_message"] as? String // Claude Code Stop
            ?? payload["message"] as? String                       // Claude Code Notification / Gemini Notification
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
}
