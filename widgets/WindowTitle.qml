import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."

Item {
    id: root
    implicitWidth: Math.min(titleRow.implicitWidth + GlobalConfig.widgetPadding * 2, 400)
    implicitHeight: GlobalConfig.barHeight

    property string windowTitle: ""
    property string appId: ""
    property string compositor: ""
    property string titleBuffer: ""

    Component.onCompleted: {
        detectCompositor()
    }

    function detectCompositor() {
        compositorDetectProcess.running = true
    }

    // Strip org.*. prefix from app_id (e.g., org.qutebrowser.qutebrowser -> qutebrowser)
    function formatAppId(rawAppId) {
        if (!rawAppId) return ""
        // Match org.<something>.<actualname> pattern
        const match = rawAppId.match(/^org\.[a-zA-Z0-9_-]+\.(.+)$/)
        if (match) {
            return match[1]
        }
        return rawAppId
    }

    Process {
        id: compositorDetectProcess
        command: ["sh", "-c", "echo $XDG_CURRENT_DESKTOP"]
        stdout: SplitParser {
            onRead: data => {
                const desktop = data.trim().toLowerCase()
                if (desktop.includes("hyprland")) {
                    root.compositor = "hyprland"
                } else if (desktop.includes("niri")) {
                    root.compositor = "niri"
                } else {
                    root.compositor = "generic"
                }
                updateWindowTitle()
            }
        }
    }

    Timer {
        interval: 100
        running: compositor !== ""
        repeat: true
        onTriggered: updateWindowTitle()
    }

    function updateWindowTitle() {
        if (compositor === "hyprland") {
            hyprTitleProcess.running = true
        } else if (compositor === "niri") {
            niriTitleProcess.running = true
        }
    }

    Process {
        id: hyprTitleProcess
        command: ["hyprctl", "activewindow", "-j"]
        stdout: SplitParser {
            onRead: data => {
                root.titleBuffer += data
            }
        }
        onExited: (code) => {
            if (titleBuffer) {
                try {
                    const window = JSON.parse(titleBuffer)
                    // Hyprland uses 'class' for the application/process name
                    root.appId = formatAppId(window.class || "")
                    root.windowTitle = window.title || ""
                } catch (e) {
                    root.appId = ""
                    root.windowTitle = ""
                }
            } else {
                root.appId = ""
                root.windowTitle = ""
            }
            titleBuffer = ""
        }
    }

    Process {
        id: niriTitleProcess
        command: ["niri", "msg", "--json", "windows"]
        stdout: SplitParser {
            onRead: data => {
                root.titleBuffer += data
            }
        }
        onExited: (code) => {
            if (titleBuffer) {
                try {
                    const windows = JSON.parse(titleBuffer)
                    const focusedWindow = windows.find(w => w.is_focused)
                    if (focusedWindow) {
                        root.appId = formatAppId(focusedWindow.app_id || "")
                        root.windowTitle = focusedWindow.title || ""
                    } else {
                        root.appId = ""
                        root.windowTitle = ""
                    }
                } catch (e) {
                    console.log("Error parsing niri windows:", e)
                    root.appId = ""
                    root.windowTitle = ""
                }
            } else {
                root.appId = ""
                root.windowTitle = ""
            }
            titleBuffer = ""
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"

        Row {
            id: titleRow
            anchors {
                left: parent.left
                leftMargin: GlobalConfig.widgetPadding
                verticalCenter: parent.verticalCenter
            }
            spacing: 4

            // Process/App name
            Text {
                id: appText
                text: root.appId ? root.appId + ":" : ""
                color: GlobalConfig.activeColor
                font.family: GlobalConfig.fontFamily
                font.pixelSize: GlobalConfig.fontSize
                font.weight: GlobalConfig.fontWeight
                visible: root.appId !== ""
            }

            // Window title
            Text {
                id: titleText
                text: root.windowTitle
                color: GlobalConfig.dimmedColor
                font.family: GlobalConfig.fontFamily
                font.pixelSize: GlobalConfig.fontSize
                font.weight: GlobalConfig.fontWeight
                elide: Text.ElideRight
                maximumLineCount: 1
                visible: root.windowTitle !== ""
            }
        }
    }
}
