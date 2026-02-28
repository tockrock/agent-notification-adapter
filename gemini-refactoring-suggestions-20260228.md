# Refactoring Suggestions for Agent Notification Adapter
**Date:** 2026-02-28

This document outlines a proposed refactoring strategy for the `agent-notification-adapter` codebase to improve maintainability, testability, and adherence to modern Swift patterns.

---

## 1. Architectural Reorganization
Move away from using multiple extensions on the main `AgentNotificationAdapter` command struct. Instead, introduce dedicated services and models to follow the Single Responsibility Principle.

### Proposed Structure
```text
Sources/AgentNotificationAdapter/
├── Command.swift           # Main entry point and CLI argument handling
├── Models/
│   ├── Agent.swift         # Enum for supported agents
│   └── AgentPayload.swift  # Unified notification models
├── Services/
│   ├── NotificationService.swift # terminal-notifier wrapper
│   ├── LoggingService.swift      # File logging logic
│   └── FormattingService.swift   # Terminal/Log output formatting
└── Utilities/
    └── IO.swift            # Stdin and file I/O helpers
```

---

## 2. Model Improvements & Idiomatic Swift
Replace the current `[String: Any]` dictionary-based parsing with Swift's `Codable` protocol for better type safety and clarity.

### Agent-Specific Parsing
Use `Decodable` with custom `CodingKeys` to map various agent-specific JSON fields (e.g., `hook_event_name`, `event_type`, `type`) to a standardized internal model.

### Agent Enum
Introduce an `Agent` enum to encapsulate agent-specific logic (Claude, Gemini, Codex) and provide a default `unknown` case for extensibility.

---

## 3. Service Extraction
*   **NotificationService**: Encapsulate the `terminal-notifier` dependency. This allows for checking if the tool is installed and providing better error messages.
*   **FormattingService**: Decouple visual formatting (separators, timestamps, agent tags) from the command logic. This makes it easier to update the UI or add new output styles.
*   **LoggingService**: Centralize log file management, ensuring consistent handling of file paths and write errors.

---

## 4. Robustness and Error Handling
*   **Custom Error Types**: Define a `NotificationError` enum to handle parsing failures, I/O issues, and missing dependencies.
*   **Input Validation**: Add explicit validation for input JSON before processing.

---

## 5. Testing Strategy (New)
The project currently lacks a test suite. A robust refactor should include:

*   **Unit Tests**: Create `Tests/AgentNotificationAdapterTests/`.
*   **Parsing Tests**: Verify payload parsing for each agent with real-world sample JSON inputs.
*   **Formatting Tests**: Ensure the `FormattingService` output matches expected layouts.
*   **Mocking**: Mock the `NotificationService` to verify correct arguments are passed without triggering actual macOS notifications during CI/CD.

---

## Conclusion
These changes will transition the project from a single-file script-like structure to a modular, production-ready Swift application that is easier to extend as new AI agents and notification requirements emerge.
