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

Single-target Swift Package Manager executable with one source file.

```
Package.swift
Sources/AgentNotificationAdapter/main.swift   ← entire implementation
```

**Dependency**: `swift-argument-parser` (Apple) for CLI argument handling.

## How It Works

The tool acts as a hook/notification receiver for three AI agent CLIs. Each CLI delivers data differently:

| CLI | Input method | Event field |
|-----|-------------|-------------|
| Claude Code | JSON on **stdin** | `hook_event_name` |
| Gemini CLI | JSON on **stdin** | `event_type` |
| Codex CLI | JSON as **positional argument** | `type` |

The tool reads whichever input is present, pretty-prints the JSON with a header (agent name + timestamp + event type), and optionally appends to a log file.

## Hook Configuration

After `swift build -c release`, configure each CLI to call the binary:

**Claude Code** (`~/.claude/settings.json`):
```json
{
  "hooks": {
    "Notification": [{ "hooks": [{ "type": "command", "command": "/path/to/.build/release/agent-notification-adapter --agent claude" }] }]
  }
}
```

**Gemini CLI** (`.geminicli/settings.json`):
```json
{
  "hooks": {
    "AfterTool": [{ "command": "/path/to/.build/release/agent-notification-adapter --agent gemini" }]
  }
}
```

**Codex CLI** (`~/.codex/config.toml`):
```toml
notify = ["/path/to/.build/release/agent-notification-adapter", "--agent", "codex"]
```

## Manual Testing

```bash
# Claude Code / Gemini mode (stdin)
echo '{"hook_event_name":"PreToolUse","session_id":"abc","tool_name":"Bash"}' \
  | .build/release/agent-notification-adapter --agent claude

# Codex mode (positional argument)
.build/release/agent-notification-adapter --agent codex \
  '{"type":"agent-turn-complete","thread-id":"t1","last-assistant-message":"done"}'

# With log file
echo '{"event_type":"AfterTool"}' \
  | .build/release/agent-notification-adapter --agent gemini --log /tmp/notifications.log
```
