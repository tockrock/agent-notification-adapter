# agent-notification-adapter

Small Swift CLI that receives hook/notification JSON from AI agent CLIs, pretty-prints it, and appends it to a log file for side-by-side comparison.

## What It Does

- Accepts JSON from:
  - `stdin` (Claude Code, Gemini CLI)
  - positional argument (Codex)
- Detects event type from common fields:
  - `hook_event_name` (Claude Code)
  - `event_type` (Gemini CLI)
  - `type` (Codex)
- Writes formatted output to `stderr`
- Keeps `stdout` empty (safer for hook systems expecting structured stdout)
- Appends logs to `~/.agent-notifications.log` by default

## Requirements

- macOS 13+
- Swift 5.9+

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
agent-notification-adapter [--agent <name>] [--log <path>] [--no-file] [json]
```

Options:

- `--agent`, `-a`: agent label in output (default: `unknown`)
- `--log`, `-l`: log file path (default: `~/.agent-notifications.log`)
- `--no-file`: disable file logging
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
  '{"type":"agent-turn-complete","thread_id":"t1"}'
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

## Hook Configuration

Use the release binary path in your CLI config.

Claude Code (`~/.claude/settings.json`):

```json
{
  "hooks": {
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

## Notes

- If input JSON cannot be parsed, the raw payload is still included with a `[PARSE ERROR]` marker.
- Log writes are append-only.
