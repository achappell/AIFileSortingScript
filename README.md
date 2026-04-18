# AI File Sorter

An AI-powered background daemon for macOS that automatically organizes files in watched folders using Gemini.

## Setup

1.  **Build the project**:
    ```bash
    swift build -c release
    ```

2.  **Install the binary**:
    ```bash
    cp .build/release/AIFileSortingScript /usr/local/bin/ai-file-sorter
    ```

3.  **Configure**:
    Create the configuration directory:
    ```bash
    mkdir -p ~/.config/ai-file-sorter
    ```
    Copy the sample config and edit it:
    ```bash
    cp sample_config.json ~/.config/ai-file-sorter/config.json
    ```
    Make sure to set your `GEMINI_API_KEY` in your environment or update the config to use a different env var.

4.  **Create Watch Folders**:
    Based on the sample config, create the test folder:
    ```bash
    mkdir -p ~/Downloads/AIWatcher
    ```

## Running in the Background

To run this as a background service on macOS, create a LaunchAgent:

1.  Create `~/Library/LaunchAgents/com.user.aifilesorter.plist`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.user.aifilesorter</string>
    <key>ProgramArguments</key>
    <array>
        <string>/usr/local/bin/ai-file-sorter</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>EnvironmentVariables</key>
    <dict>
        <key>GEMINI_API_KEY</key>
        <string>YOUR_ACTUAL_API_KEY_HERE</string>
    </dict>
    <key>StandardOutPath</key>
    <string>/tmp/ai-file-sorter.log</string>
    <key>StandardErrorPath</key>
    <string>/tmp/ai-file-sorter.err</string>
</dict>
</plist>
```

2.  Load the agent:
    ```bash
    launchctl load ~/Library/LaunchAgents/com.user.aifilesorter.plist
    ```

## Logging

Actions are logged to the file specified in `config.json` (default: `~/.local/share/ai-file-sorter/history.csv`).
