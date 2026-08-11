# agent-notification-adapter

You start an AI agent task and go do something else. This tool taps you on the shoulder — via a macOS notification — when the agent finishes or needs your attention. It works with Claude Code, Gemini CLI, and Codex CLI simultaneously, normalising their different hook formats into a single notification and log stream.

**The problem it solves**: each AI agent CLI uses its own hook format and delivery mechanism. Without an adapter, you'd need a separate notification script per CLI, and they'd all log to different places. This tool handles all three with one binary, one log file, and one macOS notification centre group per session.

## What It Does

- Fires a macOS notification (via [`activate-notifier`](https://github.com/nickhoffmann/activate-notifier)) when an agent completes a turn or sends a notification:
  - **Title**: `agent — project` (project name derived from the working directory)
  - **Message**: the agent's final response or notification text
  - **Group**: one notification slot per session — new events replace the previous one rather than stacking up
- Dismisses the notification automatically when you submit a new prompt (supported for Claude Code and Gemini CLI)
- Appends a timestamped, pretty-printed log of every event to `~/.agent-notifications.log`
- Accepts JSON from three different sources:
  - `stdin` (Claude Code, Gemini CLI)
  - positional argument (Codex)
- Keeps `stdout` silent so hook systems that expect empty or structured stdout continue to work
- Silently ignores idle Claude Code prompts (`notification_type: idle_prompt`) to avoid noise

## Requirements

- macOS 13+
- Swift 6.1+
- [`activate-notifier`](https://github.com/nickhoffmann/activate-notifier) on `PATH`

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
- `--no-notify`: disable macOS notification via `activate-notifier`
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
- `activate-notifier` is looked up via `PATH`. Hooks may run with a minimal environment, so ensure `PATH` includes the directory where `activate-notifier` is installed.
