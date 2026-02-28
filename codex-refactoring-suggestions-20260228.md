# Codex Refactoring Suggestions (2026-02-28)

## Findings (ordered by severity)

1. **High: notification transport errors currently fail the whole command**  
   `run()` calls `try await sendNotification(...)` without recovery, so missing `terminal-notifier` / PATH issues return non-zero and can break hook execution.  
   Ref: `Sources/AgentNotificationAdapter/Command.swift:65`, `Sources/AgentNotificationAdapter/Notification.swift:32`

2. **Medium: file logging failures are silent and non-observable**  
   All file I/O errors are swallowed with `try?`, and parent directories are not created for custom paths. Logging can fail without any signal.  
   Ref: `Sources/AgentNotificationAdapter/IO.swift:12`

3. **Medium: test infrastructure is missing**  
   `swift build` succeeds, but `swift test` fails with “no tests found.” There is no `testTarget` in package definition.  
   Ref: `Package.swift:11`

4. **Low: orchestration and domain logic are still centralized in the command type**  
   `Command.swift` owns input selection, payload factory use, formatting, logging, and notification dispatch. This works now, but raises change risk as agent-specific behavior grows.  
   Ref: `Sources/AgentNotificationAdapter/Command.swift:33`

## Current state

- `swift build`: passes.
- `swift test`: fails only due to missing tests/`Tests` target.

## Restructuring plan (recommended)

1. Introduce a small `AppRunner` service (`run(input:options:)`) and keep `Command` as argument parsing + delegation only.
2. Add protocol-backed adapters:
   - `PayloadParser` (per-agent extraction)
   - `Notifier` (`TerminalNotifier`, `NoopNotifier`)
   - `LogWriter` (append with explicit error handling)
3. Change failure policy:
   - parse/format/log/notifier errors should be non-fatal by default (write diagnostics to `stderr`, return success for hook safety).
   - reserve non-zero exits for invalid CLI usage only.
4. Add `Tests/AgentNotificationAdapterTests` with focused coverage:
   - Claude idle suppression
   - message selection precedence per agent
   - `--remove` behavior with/without session id
   - parse error formatting path
   - non-fatal notifier/logging failures
5. Optionally split source folders for readability:
   - `Core/` (`Payload`, `Formatting`)
   - `Infra/` (`Notification`, `IO`)
   - `CLI/` (`Command`, `AppRunner`)
