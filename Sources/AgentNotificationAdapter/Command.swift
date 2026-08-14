import ArgumentParser
import Foundation

@main
struct AgentNotificationAdapter: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "agent-notification-adapter",
        abstract: "Receive and display notifications from AI agent CLIs for comparison."
    )

    @Option(name: .shortAndLong, help: "Agent name (claude, gemini, codex)")
    var agent: Agent

    @Option(name: .shortAndLong, help: "File path to append log output (default: ~/.agent-notifications.log)")
    var log: String?

    @Flag(name: .long, help: "Disable writing to the log file")
    var noFile: Bool = false

    @Flag(inversion: .prefixedNo, help: "Send macOS notification via activate-notifier (default: on)")
    var notify: Bool = true

    @Flag(name: .long, help: "Remove existing notification for this session instead of posting one")
    var remove: Bool = false

    @Option(name: .long, help: "Sound to play with the notification ('default' for the system notification sound, or a name from System Settings > Sound)")
    var sound: String = "Blow"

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

        let dict = parseJSON(from: raw)
        let payload = makePayload(agent: agent, from: dict ?? [:])

        if remove {
            if let sessionId = payload.sessionId {
                do {
                    try await TerminalNotification.remove(group: sessionId)
                } catch {
                    fputs("[\(agent.rawValue)] remove error: \(error)\n", stderr)
                }
            }
            return
        }

        guard !payload.isIdle else { return }

        let output = format(dict: dict, eventKey: payload.eventKey)

        // Write to stderr so it's visible in a terminal without interfering with
        // hook stdout parsing (Gemini requires stdout to be valid JSON only)
        fputs(output + "\n", stderr)

        // Always write to the log file unless explicitly disabled
        if !noFile {
            appendToFile(content: output + "\n", path: resolvedLogPath)
        }

        if notify {
            await sendNotification(payload: payload)
        }

        // stdout is intentionally silent — hooks treat empty stdout as "proceed"
    }
}
