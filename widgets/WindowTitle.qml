import QtQuick
import Quickshell
import Quickshell.Io
import ".."

Item {
    id: root
    implicitWidth: Math.min(titleText.implicitWidth + GlobalConfig.widgetPadding * 2, 400)
    implicitHeight: GlobalConfig.barHeight

    property string windowTitle: ""
    property string compositor: ""
    property string titleBuffer: ""

    Component.onCompleted: {
        detectCompositor()
    }

    function detectCompositor() {
        compositorDetectProcess.running = true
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
                    root.windowTitle = window.title || window.class || ""
                } catch (e) {
                    root.windowTitle = ""
                }
            }
            titleBuffer = ""
        }
    }

    Process {
        id: niriTitleProcess
        command: ["niri", "msg", "--json", "focused-window"]
        stdout: SplitParser {
            onRead: data => {
                root.titleBuffer += data
            }
        }
        onExited: (code) => {
            if (titleBuffer) {
                try {
                    const window = JSON.parse(titleBuffer)
                    root.windowTitle = window.title || window.app_id || ""
                } catch (e) {
                    root.windowTitle = ""
                }
            }
            titleBuffer = ""
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"

        Text {
            id: titleText
            anchors {
                left: parent.left
                leftMargin: GlobalConfig.widgetPadding
                verticalCenter: parent.verticalCenter
            }
            width: parent.width - GlobalConfig.widgetPadding * 2
            text: windowTitle
            color: GlobalConfig.dimmedColor
            font.family: GlobalConfig.fontFamily
            font.pixelSize: GlobalConfig.fontSize
            font.weight: GlobalConfig.fontWeight
            elide: Text.ElideRight
        }
    }
}
