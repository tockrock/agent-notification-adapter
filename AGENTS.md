# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

```bash
# Resolve dependencies and build (debug)
swift build

# Release build (binary at .build/release/agent-notification-adapter)
swift build -c release

# Run tests
swift test

# Run a single test
swift test --filter <TestName>
```

## Architecture

Single-target Swift Package Manager executable.

```
Package.swift
Sources/AgentNotificationAdapter/
  Command.swift      — @main struct, CLI flags, run()
  Payload.swift      — parsePayload, extractEventKey
  Formatting.swift   — format, prettyPrint
  Notification.swift — TerminalNotification struct + sendNotification
  IO.swift           — readStdin, appendToFile
```

`TerminalNotification` encapsulates the title, message, and group derived from the hook payload, and exposes a `send()` method that invokes `activate-notifier` via `swift-subprocess`.

**Dependencies**: `swift-argument-parser` (Apple) for CLI argument handling; `swift-subprocess` (swiftlang) for spawning `activate-notifier`.

## How It Works

The tool acts as a hook/notification receiver for three AI agent CLIs. Each CLI delivers data differently:

| CLI | Input method | Event field |
|-----|-------------|-------------|
| Claude Code | JSON on **stdin** | `hook_event_name` |
| Gemini CLI | JSON on **stdin** | `event_type` |
| Codex CLI | JSON as **positional argument** | `type` |

The tool reads whichever input is present and pretty-prints the JSON with a header (agent name + timestamp + event type).

Claude Code payloads with `notification_type: idle_prompt` are silently ignored (no output, log entry, or notification).

**Output routing:**
- **stderr** — formatted output, visible in a terminal without interfering with hook processing
- **stdout** — intentionally silent; hooks treat empty stdout as "proceed" (Gemini requires stdout to be valid JSON)
- **`~/.agent-notifications.log`** — default log file, always written unless `--no-file` is passed
- **macOS notification** — sent via `activate-notifier` (on by default, disable with `--no-notify`):
  - Title: `agent: project` (last component of `cwd`)
  - Message: `last_assistant_message` (Claude Code Stop), `message` (Claude/Gemini Notification), `prompt_response` (Gemini AfterAgent), `last-assistant-message` (Codex), or event key as fallback
  - Group: `session_id` / `thread-id` — replaces previous notification for the same session

CLI flags: `--agent <name>`, `--log <path>` (override default log path), `--no-file` (disable logging), `--no-notify` (disable macOS notification), `--remove` (dismiss existing notification for this session), `--sound <name>` (sound to play with the notification; default `Blow` — pass `default` for the system notification sound, or any name from System Settings > Sound).

## Hook Configuration

After `swift build -c release`, configure each CLI to call the binary:

**Claude Code** (`~/.claude/settings.json`):
```json
{
  "hooks": {
    "PreToolUse": [{ "hooks": [{ "type": "command", "command": "/path/to/.build/release/agent-notification-adapter --agent claude --remove" }] }],
    "Stop": [{ "hooks": [{ "type": "command", "command": "/path/to/.build/release/agent-notification-adapter --agent claude" }] }],
    "Notification": [{ "hooks": [{ "type": "command", "command": "/path/to/.build/release/agent-notification-adapter --agent claude" }] }]
  }
}
```

**Gemini CLI** (`~/.gemini/settings.json`):
```json
{
  "hooks": {
    "BeforeAgent": [
      {
        "matcher": ".*",
        "hooks": [
          {
            "type": "command",
            "command": "/path/to/.build/release/agent-notification-adapter --agent gemini --remove"
          }
        ]
      }
    ],
    "Notification": [
      {
        "matcher": ".*",
        "hooks": [
          {
            "type": "command",
            "command": "/path/to/.build/release/agent-notification-adapter --agent gemini"
          }
        ]
      }
    ],
    "AfterAgent": [
      {
        "matcher": ".*",
        "hooks": [
          {
            "type": "command",
            "command": "/path/to/.build/release/agent-notification-adapter --agent gemini"
          }
        ]
      }
    ]
  }
}
```

**Codex CLI** (`~/.codex/config.toml`):
```toml
notify = ["/path/to/.build/release/agent-notification-adapter", "--agent", "codex"]
```

> **Note**: Codex only exposes a `notify` hook for `agent-turn-complete`. There is no pre-turn hook, so `--remove` is not supported for Codex.

## Manual Testing

```bash
# Claude Code idle notification — silently ignored
echo '{"hook_event_name":"Notification","notification_type":"idle_prompt","session_id":"abc"}' \
  | .build/release/agent-notification-adapter --agent claude

# Claude Code Stop hook — uses last_assistant_message
echo '{"hook_event_name":"Stop","session_id":"abc","cwd":"/Users/me/my-project","last_assistant_message":"All done."}' \
  | .build/release/agent-notification-adapter --agent claude

# Claude Code Notification hook — uses message field
echo '{"hook_event_name":"Notification","session_id":"abc","cwd":"/Users/me/my-project","message":"Task complete"}' \
  | .build/release/agent-notification-adapter --agent claude

# Gemini AfterAgent hook — uses prompt_response as the notification message
echo '{"event_type":"AfterAgent","session_id":"xyz","cwd":"/Users/me/my-project","prompt_response":"Done! Here is your result."}' \
  | .build/release/agent-notification-adapter --agent gemini

# Codex mode (positional argument) — uses last-assistant-message
.build/release/agent-notification-adapter --agent codex \
  '{"type":"agent-turn-complete","thread-id":"t1","cwd":"/Users/me/my-project","last-assistant-message":"done"}'

# Override log path
echo '{"event_type":"AfterAgent"}' \
  | .build/release/agent-notification-adapter --agent gemini --log /tmp/notifications.log

# Disable log file entirely
echo '{"hook_event_name":"Stop"}' \
  | .build/release/agent-notification-adapter --agent claude --no-file

# Disable macOS notification
echo '{"hook_event_name":"Stop"}' \
  | .build/release/agent-notification-adapter --agent claude --no-notify

# Remove Claude notification when a new prompt is entered (use with PreToolUse hook)
echo '{"hook_event_name":"PreToolUse","session_id":"abc"}' \
  | .build/release/agent-notification-adapter --agent claude --remove

# Remove Gemini notification when a new prompt is entered (use with BeforeAgent hook)
echo '{"event_type":"BeforeAgent","session_id":"xyz"}' \
  | .build/release/agent-notification-adapter --agent gemini --remove

# Verify stdout is silent (hooks see empty output)
stdout=$(echo '{}' | .build/release/agent-notification-adapter --agent claude 2>/dev/null)
echo "stdout: '${stdout}'"  # should print: stdout: ''
```

## CI & Release

- `.github/workflows/ci.yml` — builds and tests on pull requests (and pushes to non-`main` branches) via `swift build` + `swift test`.
- `.github/workflows/release.yml` — on every push to `main` (except doc-only changes), runs tests, builds a universal (arm64 + x86_64) release binary via `swift build -c release --arch arm64 --arch x86_64`, tags the repo with the next plain integer version (`v1`, `v2`, `v3`, ...  — not semver), and publishes a GitHub Release with the binary tarball attached and auto-generated release notes (`gh release create --generate-notes`). No manual version bumps or release notes required.
- Each release's job summary includes the tarball's SHA256, for use in a future Homebrew formula.

## Future Work

- **Config file for defaults**: Support a project config file (e.g. `~/.agent-notification-adapter.json`) so users can set a default `sound` (and potentially other defaults like `log` path) without passing CLI flags each time or editing the hardcoded default in `Command.swift`. CLI flags should still override any config file value.
- **Homebrew tap formula**: Once a personal tap repo exists, add `Formula/agent-notification-adapter.rb` pointing at the release workflow's tarball (`.../releases/download/vN/agent-notification-adapter-vN-macos.tar.gz`) with the SHA256 from that release's job summary. Since the binary is universal, one URL/checksum covers both Apple Silicon and Intel Macs — no arch-conditional formula logic needed.
