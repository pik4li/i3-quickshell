# AGENTS.md

This file provides guidance for AI coding agents working with this Quickshell configuration.

## Overview

This is a QML-based Wayland bar configuration for Quickshell. It's **not compiled code** - changes take effect immediately when Quickshell reloads. There is no build system, linter, or test framework.

## Running & Testing

### Running the Bar

```bash
# Run Quickshell (will auto-reload on file changes)
quickshell

# Manually restart to reload configuration
killall quickshell && quickshell

# Run with debug output
quickshell --verbose
```

### Testing Changes

- Quickshell automatically reloads configuration when QML files change
- No build step required - this is interpreted QML, not compiled code
- Test manually by editing files and observing the bar's behavior
- Check terminal output for Process errors or QML warnings
- Use `console.log()` in QML for debugging

### No Unit Tests

There are no automated tests for this QML configuration. Testing is manual and visual.

## Code Style Guidelines

### File Organization

```
.
├── shell.qml           # Entry point - creates ShellRoot with Variants
├── Bar.qml             # Main bar component (PanelWindow)
├── GlobalConfig.qml    # Singleton for all theming/configuration
├── PopupManager.qml    # Singleton for popup state management
├── qmldir              # QML module definition (registers singletons)
└── widgets/            # All widget components
    ├── Workspaces.qml
    ├── Clock.qml
    └── ...
```

### Import Order

Always import in this order:

```qml
import QtQuick
import QtQuick.Layouts        // If using layouts
import Quickshell
import Quickshell.Wayland     // If using PanelWindow
import Quickshell.Io          // If using Process
import Quickshell.Services.*  // If using services (Pipewire, SystemTray, etc.)
import ".."                   // To access GlobalConfig singleton
```

### Accessing GlobalConfig

**GlobalConfig is a singleton** registered in `qmldir`. Access it from widgets:

```qml
import ".."  // Required to access parent module

Item {
    color: GlobalConfig.backgroundColor
    Text {
        font.family: GlobalConfig.fontFamily
        font.pixelSize: GlobalConfig.fontSize
        font.weight: GlobalConfig.fontWeight
        color: GlobalConfig.foregroundColor
    }
}
```

### Widget Structure Pattern

All widgets follow this structure:

```qml
import QtQuick
import Quickshell
import Quickshell.Io
import ".."

Item {
    id: root
    implicitWidth: content.implicitWidth + GlobalConfig.widgetPadding * 2
    implicitHeight: GlobalConfig.barHeight
    
    property var someData: null
    
    // Timer for periodic updates
    Timer {
        interval: GlobalConfig.systemStatsInterval
        running: true
        repeat: true
        onTriggered: updateData()
    }
    
    // Process for executing shell commands
    Process {
        id: dataProcess
        command: ["sh", "-c", "some command"]
        stdout: SplitParser {
            onRead: data => {
                // Parse and update properties
            }
        }
        onExited: (code) => {
            // Handle completion
        }
    }
    
    // Visual content
    Text {
        id: content
        anchors.centerIn: parent
        text: "Widget Text"
        color: GlobalConfig.foregroundColor
        font.family: GlobalConfig.fontFamily
        font.pixelSize: GlobalConfig.fontSize
        font.weight: GlobalConfig.fontWeight
    }
    
    Component.onCompleted: updateData()
    
    function updateData() {
        dataProcess.running = true
    }
}
```

### Process Execution Pattern

Use Quickshell's `Process` component for all shell commands:

```qml
Process {
    id: processName
    command: ["sh", "-c", "shell command here"]
    stdout: SplitParser {
        onRead: data => {
            // Called per line/chunk
            // Parse data and update properties
        }
    }
    onExited: (code) => {
        // Called when process completes
    }
}
```

For JSON output, accumulate in a buffer and parse in `onExited`:

```qml
property string jsonBuffer: ""

Process {
    id: jsonProcess
    command: ["sh", "-c", "command that outputs JSON"]
    stdout: SplitParser {
        onRead: data => {
            root.jsonBuffer += data
        }
    }
    onExited: (code) => {
        if (jsonBuffer) {
            try {
                const result = JSON.parse(jsonBuffer)
                // Process result
            } catch (e) {
                // Silently fail - will retry on next update
            }
        }
        jsonBuffer = ""  // Reset for next run
    }
}
```

### Naming Conventions

- **Files**: PascalCase (e.g., `CpuWidget.qml`, `GlobalConfig.qml`)
- **IDs**: camelCase with descriptive suffix (e.g., `cpuText`, `updateTimer`, `dataProcess`)
- **Properties**: camelCase (e.g., `cpuUsagePercent`, `activeWorkspace`)
- **Functions**: camelCase verbs (e.g., `updateCpu()`, `switchWorkspace()`, `showPopup()`)
- **Constants**: camelCase with `readonly` (e.g., `readonly property color volumeColor`)

### Type Annotations

QML is dynamically typed. Use property type hints:

```qml
property int count: 0
property real percentage: 0.0
property string text: ""
property color backgroundColor: "#000000"
property bool isActive: false
property var customObject: null  // For objects/arrays
```

### Error Handling

Widgets **fail silently** to avoid breaking the bar. Use try-catch:

```qml
try {
    const data = JSON.parse(jsonBuffer)
    // Process data
} catch (e) {
    // Silently fail - will retry on next update
    // Optionally log for debugging:
    // console.log("Error parsing JSON:", e)
}
```

### Color Coding Pattern

Use i3status-inspired color states:

```qml
property color statusColor: {
    if (value >= threshold3) return GlobalConfig.badColor      // Red: critical
    if (value >= threshold2) return GlobalConfig.degradedColor // Yellow: warning
    if (value >= threshold1) return GlobalConfig.goodColor     // Green: good
    return GlobalConfig.foregroundColor                         // White: normal
}
```

### Comments

- Use `//` for single-line comments
- Comment complex logic, especially in Process parsing
- Document widget-specific properties at the top
- Explain non-obvious calculations

```qml
// Previous values for delta calculation
property real prevTotal: 0
property real prevIdle: 0

// Usage = (delta_total - delta_idle) / delta_total * 100
root.cpuUsagePercent = ((deltaTotal - deltaIdle) / deltaTotal) * 100
```

## Common Patterns

### Multi-Screen Support

Use `Variants` with `Quickshell.screens` model in `shell.qml`:

```qml
Variants {
    model: Quickshell.screens
    Bar {
        required property var modelData
        screen: modelData
    }
}
```

### Compositor Detection

For compositor-specific features (like workspaces):

```qml
Process {
    id: compositorDetectProcess
    command: ["sh", "-c", "echo $XDG_CURRENT_DESKTOP"]
    stdout: SplitParser {
        onRead: data => {
            const desktop = data.trim().toLowerCase()
            if (desktop.includes("hyprland")) {
                compositor = "hyprland"
            } else if (desktop.includes("niri")) {
                compositor = "niri"
            }
        }
    }
}
```

### Popup Pattern

Widgets with popups should register with `PopupManager`:

```qml
SomePopup {
    id: popup
    onVisibleChanged: {
        if (visible) {
            PopupManager.registerPopup(popup)
        } else {
            PopupManager.unregisterPopup(popup)
        }
    }
}
```

## Adding New Widgets

1. Create `widgets/NewWidget.qml` following the widget structure pattern
2. Import `".."` to access `GlobalConfig`
3. Use `Process` for data gathering, `Timer` for periodic updates
4. Set `implicitWidth` and `implicitHeight` based on content + `GlobalConfig.widgetPadding`
5. Add to `Bar.qml` in the appropriate section (left/center/right)
6. Add `Separator {}` between widgets if needed

## Configuration Changes

**All theming and behavior is configured in `GlobalConfig.qml`**. Never hardcode values that should be configurable.

To add a new configurable property:

```qml
// In GlobalConfig.qml
property int myNewSetting: 42

// In widget
myValue: GlobalConfig.myNewSetting
```

## Important Notes

- **No build system**: Changes take effect on Quickshell reload
- **Singleton pattern**: GlobalConfig changes affect all widgets immediately
- **Multi-monitor**: Handled automatically via `Variants { model: Quickshell.screens }`
- **No TypeScript**: This is pure QML/JavaScript
- **No linting**: No automated code quality checks
- **Process execution**: All system interaction via Quickshell's `Process` component
- **Silent failures**: Widgets catch errors to prevent bar crashes
- **Auto-reload**: Quickshell watches files and reloads on changes

## Debugging Tips

1. Check Quickshell terminal output for errors
2. Add `console.log()` statements in QML
3. Test shell commands manually before adding to `Process`
4. Use try-catch around JSON parsing
5. Verify `GlobalConfig` imports with `import ".."`
6. Check `qmldir` if singletons aren't accessible
