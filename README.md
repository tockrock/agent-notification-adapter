# agent-notification-adapter

Small Swift CLI that receives hook/notification JSON from AI agent CLIs, pretty-prints it, and appends it to a log file for side-by-side comparison.

## What It Does

- Accepts JSON from:
  - `stdin` (Claude Code, Gemini CLI)
  - positional argument (Codex)
- Detects event type from common fields:
  - `hook_event_name` (Claude Code)
  - `event_type`, `event`, `notification_type` (Gemini CLI)
  - `type` (Codex)
- Writes formatted output to `stderr`
- Keeps `stdout` empty (safer for hook systems expecting structured stdout)
- Appends logs to `~/.agent-notifications.log` by default
- Ignores idle Claude Code notifications (`notification_type: idle_prompt`)
- Sends a macOS notification via `terminal-notifier` (on by default):
  - **Title**: `agent — project` (project derived from `cwd`)
  - **Message**: `last_assistant_message` (Claude Code Stop), `message` (Claude/Gemini Notification), `prompt_response` (Gemini AfterAgent), `last-assistant-message` (Codex), or event key as fallback
  - **Group**: session ID, so each session's notification replaces the previous one

## Requirements

- macOS 13+
- Swift 6.1+
- [`terminal-notifier`](https://github.com/julienXX/terminal-notifier) on `PATH` (e.g. `brew install terminal-notifier`)

## Build

```bash
swift build -c release
```

Binary path:

```bash
.build/release/agent-notification-adapter
```

## CLI Usage

```bash
agent-notification-adapter [--agent <name>] [--log <path>] [--no-file] [--no-notify] [--remove] [json]
```

Options:

- `--agent`, `-a`: agent label in output (default: `unknown`)
- `--log`, `-l`: log file path (default: `~/.agent-notifications.log`)
- `--no-file`: disable file logging
- `--no-notify`: disable macOS notification via `terminal-notifier`
- `--remove`: dismiss the existing notification for this session instead of posting one
- `json` argument: raw JSON payload (if omitted, reads from `stdin`)

## Examples

Read JSON from `stdin`:

```bash
echo '{"hook_event_name":"PreToolUse","tool_name":"Bash"}' \
  | .build/release/agent-notification-adapter --agent claude
```

Pass JSON as positional argument:

```bash
.build/release/agent-notification-adapter --agent codex \
  '{"type":"agent-turn-complete","thread-id":"t1"}'
```

Custom log path:

```bash
echo '{"event_type":"AfterTool"}' \
  | .build/release/agent-notification-adapter --agent gemini --log /tmp/agent-notifications.log
```

Disable file logging:

```bash
echo '{"hook_event_name":"Stop"}' \
  | .build/release/agent-notification-adapter --agent claude --no-file
```

Disable macOS notification:

```bash
echo '{"hook_event_name":"Stop"}' \
  | .build/release/agent-notification-adapter --agent claude --no-notify
```

## Hook Configuration

Use the release binary path in your CLI config.

Claude Code (`~/.claude/settings.json`):

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "/ABS/PATH/.build/release/agent-notification-adapter --agent claude --remove"
          }
        ]
      }
    ],
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "/ABS/PATH/.build/release/agent-notification-adapter --agent claude"
          }
        ]
      }
    ],
    "Notification": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "/ABS/PATH/.build/release/agent-notification-adapter --agent claude"
          }
        ]
      }
    ]
  }
}
```

Gemini CLI (`~/.gemini/settings.json`):

```json
{
  "hooks": {
    "BeforeAgent": [
      {
        "matcher": ".*",
        "hooks": [
          {
            "type": "command",
            "command": "/ABS/PATH/.build/release/agent-notification-adapter --agent gemini --remove"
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
            "command": "/ABS/PATH/.build/release/agent-notification-adapter --agent gemini"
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
            "command": "/ABS/PATH/.build/release/agent-notification-adapter --agent gemini"
          }
        ]
      }
    ]
  }
}
```

Codex CLI (`~/.codex/config.toml`):

```toml
notify = ["/ABS/PATH/.build/release/agent-notification-adapter", "--agent", "codex"]
```

> **Note**: Codex only exposes a `notify` hook for `agent-turn-complete`. There is no pre-turn hook, so automatic notification dismissal (`--remove`) is not supported for Codex.

## Notes

- If input JSON cannot be parsed, the raw payload is still included with a `[PARSE ERROR]` marker.
- Log writes are append-only.
- `terminal-notifier` is looked up via `PATH`. Hooks may run with a minimal environment, so ensure `PATH` includes the Homebrew bin directory (e.g. `/opt/homebrew/bin`) or install `terminal-notifier` system-wide.
