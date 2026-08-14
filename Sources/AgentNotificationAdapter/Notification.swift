import Foundation
import Subprocess

struct TerminalNotification {
    let title: String
    let message: String
    let group: String?
    let sound: String

    init(agent: String, payload: any AgentPayload, sound: String) {
        let cwd = payload.cwd ?? ""
        let project = cwd.isEmpty ? "" : URL(fileURLWithPath: cwd).lastPathComponent
        title   = project.isEmpty ? agent : "\(agent): \(project)"
        message = payload.notificationMessage
               ?? (payload.eventKey.isEmpty ? "event received" : payload.eventKey)
        group   = payload.sessionId
        self.sound = sound
    }

    static func remove(group: String) async throws {
        _ = try await Subprocess.run(
            .name("activate-notifier"),
            arguments: Arguments(["-remove", group]),
            output: .discarded,
            error: .discarded
        )
    }

    func send() async throws {
        var args = ["-title", title, "-message", message, "-sound", sound]
        if let group {
            args += ["-group", group]
        }
        _ = try await Subprocess.run(
            .name("activate-notifier"),
            arguments: Arguments(args),
            output: .discarded,
            error: .discarded
        )
    }
}

extension AgentNotificationAdapter {
    func sendNotification(payload: any AgentPayload) async {
        do {
            try await TerminalNotification(agent: agent.rawValue, payload: payload, sound: sound).send()
        } catch {
            fputs("[\(agent.rawValue)] notification error: \(error)\n", stderr)
        }
    }
}
