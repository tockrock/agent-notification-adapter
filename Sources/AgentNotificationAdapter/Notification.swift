import Foundation
import Subprocess

struct TerminalNotification {
    let title: String
    let message: String
    let group: String?

    init(agent: String, payload: any AgentPayload) {
        let cwd = payload.cwd ?? ""
        let project = cwd.isEmpty ? "" : URL(fileURLWithPath: cwd).lastPathComponent
        title   = project.isEmpty ? agent : "\(agent) — \(project)"
        message = payload.notificationMessage
               ?? (payload.eventKey.isEmpty ? "event received" : payload.eventKey)
        group   = payload.sessionId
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
    func sendNotification(payload: any AgentPayload) async throws {
        try await TerminalNotification(agent: agent, payload: payload).send()
    }
}
