# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

This is a custom Quickshell configuration inspired by Noctalia shell. It's a minimal Wayland bar/panel configuration that runs on Quickshell and provides i3status-like aesthetics with modern functionality.

The configuration is located within a dotfiles repository at `.config/quickshell/` and includes a vendored copy of Noctalia shell source code in `.src/noctalia-shell/` for reference, though the active configuration is the custom implementation in the root.

## Architecture

### Entry Point and Configuration System

- **shell.qml**: The entry point that creates a `ShellRoot` with `Variants` to instantiate `Bar` on each screen
- **qmldir**: Module definition file that registers singletons and components:
  - `GlobalConfig` is registered as a singleton (1.0)
  - `Bar` is registered as a component (1.0)
- **GlobalConfig.qml**: Singleton configuration object containing all theming, colors, dimensions, timing intervals, and system commands. This is the central place to modify appearance and behavior

### Bar Structure

**Bar.qml** is a `PanelWindow` with three main sections in a horizontal layout:
1. **Left**: Workspaces widget + separator + Window Title
2. **Center**: Spacer (expands to push left/right sections apart)
3. **Right**: System widgets (SystemTray, NetworkWidget, MemoryWidget, CpuWidget, VolumeWidget, Clock, PowerMenu) with separators between each

All widgets are located in the `widgets/` directory and follow a consistent pattern.

### Widget Architecture

Widgets are self-contained QML components that:
- Import from `".."` to access the singleton `GlobalConfig`
- Use `Process` with `SplitParser` to execute shell commands and parse output
- Use `Timer` for periodic updates (intervals configured in GlobalConfig)
- Follow i3status-inspired color coding: good/degraded/urgent states
- Provide popups for detailed information when clicked
- Have implicit dimensions based on content + `GlobalConfig.widgetPadding`

**Common widget patterns:**
- **System stats widgets** (CPU, Memory, Network): Poll `/proc` files or system commands via `Process`, parse output, display percentage/stats, use color coding for thresholds
- **Workspace widget**: Detects compositor (`XDG_CURRENT_DESKTOP`), supports Hyprland and Niri via their respective CLI tools (`hyprctl`, `niri msg`), uses JSON parsing for workspace data
- **SystemTray**: Uses Quickshell's `SystemTray` service, displays tray icons with left/middle/right click support, integrates with `TrayMenu` for context menus
- **Interactive widgets** (Volume, PowerMenu): Show popups with controls, execute system commands via `Process`

### Process Execution Pattern

All widgets use the Quickshell `Process` component pattern:
```qml
Process {
    id: processName
    command: ["sh", "-c", "shell command here"]
    stdout: SplitParser {
        onRead: data => {
            // Parse and update properties
        }
    }
    onExited: (code) => {
        // Handle completion
    }
}
```

For JSON output, widgets accumulate data in a buffer string and parse in `onExited`.

### Compositor Integration

The **Workspaces widget** demonstrates compositor-agnostic design:
1. Detects compositor on startup via `$XDG_CURRENT_DESKTOP`
2. Loads compositor-specific workspace logic (Hyprland uses `hyprctl`, Niri uses `niri msg`)
3. Polls workspace state periodically (500ms timer)
4. Provides workspace switching via compositor-specific commands

## Noctalia Shell Reference

The `.src/noctalia-shell/` directory contains the full Noctalia shell source code for reference. Key differences:
- Noctalia is a comprehensive shell with modules for Bar, Dock, Notifications, OSD, LockScreen, DesktopWidgets, Panels, etc.
- This custom config is a simplified bar-only implementation
- Noctalia uses a more complex architecture with Commons (shared utilities), Modules, Cards, and Settings
- The reference implementation can be consulted for advanced widget patterns or compositor integrations

## Color Scheme and Theming

All theming is centralized in **GlobalConfig.qml**:
- i3status-inspired palette (black background, white foreground, status colors)
- Color properties: `backgroundColor`, `foregroundColor`, `dimmedColor`, `activeColor`, `urgentColor`, `borderColor`, `goodColor`, `degradedColor`, `badColor`
- Typography: `fontFamily` (defaults to "CaskaydiaCove Nerd Font"), `fontSize`, `fontSizeLarge`, `fontWeight`
- Dimensions: `barHeight`, `spacing`, `widgetPadding`
- Animation durations: `animationDuration`, `popupAnimationDuration`
- Update intervals for different widget types

To change the entire look, edit GlobalConfig.qml properties.

## Development Workflow

### Testing Configuration

Quickshell reloads configuration automatically on file changes. To manually reload:
```bash
# If running via systemd or as a process:
killall quickshell && quickshell
```

### Adding New Widgets

1. Create a new `.qml` file in `widgets/` directory
2. Import `".."` to access GlobalConfig
3. Follow the existing widget pattern (Item with implicit dimensions, Process for data, Timer for updates)
4. Add the widget to `Bar.qml` in the appropriate section (left/center/right)
5. Add separators as needed

### Debugging

Widgets intentionally fail silently (try/catch blocks) to avoid breaking the bar. To debug:
- Check Quickshell output for Process errors
- Add `console.log()` statements in QML for debugging
- Test shell commands manually before integrating into Process
- Verify JSON parsing with test data

### Compositor Support

To add support for a new compositor (Sway, etc.):
1. Update `Workspaces.qml` `detectCompositor()` to recognize the new compositor
2. Add compositor-specific workspace loading function (e.g., `loadSwayWorkspaces()`)
3. Add Process definitions for workspace querying and switching
4. Update the Timer to call the new loading function
5. Ensure JSON parsing matches the compositor's output format

## Important Notes

- **No build system**: This is a QML configuration, not compiled code. Changes take effect on Quickshell reload.
- **Quickshell dependency**: This requires Quickshell to be installed and running as the Wayland compositor's panel/bar.
- **Singleton pattern**: GlobalConfig is a QML singleton, changes affect all widgets immediately.
- **Process execution**: All system interaction happens via Quickshell's `Process` component, not direct shell access.
- **Multi-monitor**: The `Variants { model: Quickshell.screens }` pattern in shell.qml ensures the bar appears on all screens.
