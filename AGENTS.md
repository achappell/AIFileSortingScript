# AI File Sorter - Agent Guide

This document provides context for AI agents working on this project.

## System Intent
The **AI File Sorter Pro** is a macOS-native suite designed for automated, AI-driven file organization. It consists of a background daemon (Swift Package) and a native dashboard (SwiftUI App).

## Architectural Pillars

1.  **Concurrency & Safety**:
    - **Actor-Based Sorter**: `Sorter.swift` is an `actor` to prevent race conditions during rapid file system events. It tracks `processingPaths` to ensure a single file isn't categorized multiple times simultaneously.
    - **SHA256 Protection**: Uses `CryptoKit` to hash files before moving. Identical content results in the source being deleted to prevent clutter.
2.  **Testability (Refaced Architecture)**:
    - **Classifier Protocol**: The `Sorter` depends on the `Classifier` protocol, not a concrete implementation. This allows for `MockClassifier` usage in unit tests without API costs.
3.  **Real-Time Monitoring**:
    - Uses `FSEvents` (`FileMonitor.swift`) for energy-efficient, recursive directory watching.
4.  **Hierarchical Logic**:
    - Supports deep nesting (`Category/Collection/Project`). The Visualizer (`LogModel.swift`) implements a recursive tree-building algorithm to transform flat CSV logs into an expandable UI.

## Key Components

### Daemon (Swift Package)
- `AIFileSortingScript.swift`: Orchestrator.
- `Sorter.swift`: Core logic actor (Moves, Hashes, Logs).
- `AIClassifier.swift`: Gemini API bridge implementing `Classifier`.
- `FileMonitor.swift`: C-wrapper for macOS `FSEvents`.

### Visualizer (Standalone SwiftUI App)
- `LogModel.swift`: Hierarchical tree parser and statistics engine. Uses modern `@MainActor` and `async/await`.
- `ContentView.swift`: Modern `NavigationSplitView` dashboard with native `Charts`.

## Common Tasks for Agents

### 1. Modifying Move Logic
The `Sorter` actor is the source of truth for file operations. To change how files are renamed or where they go, modify `processFile` within `Sorter.swift`.

### 2. Updating AI Prompts
Prompt logic is located in `AIClassifier.swift`. It includes `knownProjects` context to help the AI maintain consistent folder names.

### 3. Visualizer UI
The visualizer is a standard macOS app. If adding new charts or metrics, update `LogModel.swift` to aggregate the data and `DashboardView` to display it.

## Testing Standards
- **Daemon**: Use `swift test`. Always include a `MockClassifier` to test logic. Use `testStressLoad` as a template for concurrency testing.
- **Visualizer**: Use **Cmd + U** in Xcode. Performance for tree building is verified via `measure { ... }` in `LogModelTests.swift`.

## Development Guidelines
- **Strict Concurrency**: The project is built for Swift 6 readiness. Avoid `DispatchQueue.main`; prefer `@MainActor` and `Task`.
- **Sandbox**: The Visualizer must have **App Sandbox disabled** (or "User Selected Files" enabled) to read the user's log file at `~/.local/share/`.
- **Error Handling**: Log failures to `OSLog` and the console; never crash the background daemon on transient API or IO errors.
