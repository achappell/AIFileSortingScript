# AI File Sorter Pro

A professional, macOS-native background organization suite that uses Gemini AI to intelligently categorize and sort your files into hierarchical folder structures.

## 🚀 Key Features

*   **AI-Powered Categorization**: Uses Gemini 1.5 Flash (or 2.0/2.5) to analyze filenames and move them based on your custom natural language rules.
*   **Hierarchical Sorting**: Automatically creates nested project folders (e.g., `Toys/Pokemon/Pikachu/`) based on AI suggestions.
*   **Smart Duplicate Protection**: Uses SHA256 content hashing to detect identical files. It deletes true duplicates from your inbox while safely renaming name collisions.
*   **Context-Aware**: Automatically scans your existing destination folders and tells the AI to reuse established project names.
*   **Energy Efficient**: Built with Swift and `FSEvents` for zero-polling, low-CPU monitoring.
*   **Native Dashboard**: A standalone SwiftUI macOS app to visualize your sorting history, daily metrics, and activity charts.

## 🛠 Installation

### 1. Build the Daemon
```bash
swift build -c release
cp .build/release/AIFileSortingScript /usr/local/bin/ai-file-sorter
```

### 2. Configure
Create the config directory and your `config.json`:
```bash
mkdir -p ~/.config/ai-file-sorter
```

**Example `config.json` (3D Printing Optimization):**
```json
{
  "api_key_env_var": "GEMINI_API_KEY",
  "model": "gemini-flash-latest",
  "log_file": "~/.local/share/ai-file-sorter/history.csv",
  "watch_folders": [
    {
      "path": "~/Downloads/Inbox",
      "rules": "Categorize files into: 'Toys', 'Tools', or 'Household'. Identify the Collection (e.g., 'Pokemon') and the Project (e.g., 'Pikachu'). Return as 'Category/Collection/Project'.",
      "destinations": {
        "Toys": "~/Documents/3DPrinting/Toys",
        "Tools": "~/Documents/3DPrinting/Tools",
        "Household": "~/Documents/3DPrinting/Household"
      }
    }
  ]
}
```

### 3. Save your API Key
Add your key to your shell profile:
```bash
echo 'export GEMINI_API_KEY="your_key_here"' >> ~/.zshrc
source ~/.zshrc
```

## 📊 Sorter Visualizer (Mac App)

The visualizer provides a native dashboard for your sorting logs.

1.  Open `AIFileSorting/AIFileSorting.xcodeproj` in Xcode.
2.  Press **Cmd + R** to run.
3.  **Features**:
    *   **Dashboard**: Today's totals and 7-day activity bar charts.
    *   **Destinations**: An expandable tree view showing totals for every category and project folder.
    *   **History**: A full, searchable table of every file move.
    *   **Finder Integration**: Reveal any file or project folder in Finder with one click.

## 🧪 Testing

This project includes a professional test suite covering logic, stress, and performance.

*   **Daemon Tests**: `swift test` (Covers SHA256 hashing, concurrent stress loads of 100+ files, and config parsing).
*   **Visualizer Tests**: Open Xcode and press **Cmd + U** (Covers hierarchical tree building performance and UI navigation).

## 🎛 Running as a Background Service

Create `~/Library/LaunchAgents/com.user.aifilesorter.plist`:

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
        <string>YOUR_ACTUAL_API_KEY</string>
    </dict>
</dict>
</plist>
```
Load with: `launchctl load ~/Library/LaunchAgents/com.user.aifilesorter.plist`
