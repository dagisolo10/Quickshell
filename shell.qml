// Top bar: the clock pill morphs into the theme switcher.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "components"

PanelWindow {
    id: shell

    property int shellHeight: 36
    property int maxExpandedHeight: 640

    property int animSpeed: 500
    property string active: "none"

    IpcHandler {
        target: "theme"

        function toggle(): void {
            shell.active = shell.active === "themes" ? "none" : "themes";
        }
    }

    Themes {
        id: theme
    }

    anchors {
        top: true
        left: true
        right: true
    }

    margins {
        top: 6
    }

    WlrLayershell.keyboardFocus: shell.active === "themes" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: Region {
        item: shell.active === "themes" ? dismissRegion : pill
    }

    Item {
        id: dismissRegion
        z: -1
        anchors.fill: parent

        MouseArea {
            anchors.fill: parent
            onClicked: shell.active = "none"
            enabled: shell.active === "themes"
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    color: "transparent"
    exclusiveZone: shell.shellHeight
    implicitHeight: shell.maxExpandedHeight

    Rectangle {
        id: pill

        clip: true
        color: "#040e0d"
        radius: shell.active === "themes" ? 24 : 16

        function targetWidth() {
            switch (shell.active) {
            case "themes":
                return Math.min(720, shell.width - 200);
            default:
                return label.implicitWidth + 48;
            }
        }

        function targetHeight() {
            switch (shell.active) {
            case "themes":
                return 180;
            default:
                return 30;
            }
        }

        implicitWidth: targetWidth()
        implicitHeight: targetHeight()

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter

        MouseArea {
            hoverEnabled: true
            anchors.fill: parent
            onClicked: {
                if (shell.active === "themes") {
                    themeSwitcher.focusSearch();
                } else {
                    shell.active = "themes";
                }
            }
        }

        // * Clock
        Text {
            id: label
            color: theme.fg
            font.weight: 600
            font.pixelSize: 12
            elide: Text.ElideRight
            visible: opacity > 0.01
            anchors.centerIn: parent
            font.family: 'Font Awesome'
            opacity: shell.active === "none" ? 1 : 0
            text: Qt.formatDateTime(clock.date, "hh:mm:ss")

            Behavior on opacity {
                NumberAnimation {
                    duration: shell.animSpeed
                    easing.type: Easing.OutQuint
                }
            }
        }

        // * theme switcher (lives inside the same morphing pill)
        ThemeSwitcher {
            id: themeSwitcher

            width: parent.width
            height: parent.height
            anchors.centerIn: parent

            themeColors: theme
            surfaceColor: pill.color
            visible: opacity > 0.01
            active: shell.active === "themes"
            opacity: shell.active === "themes" ? 1 : 0

            onDismissed: shell.active = "none"

            Behavior on opacity {
                NumberAnimation {
                    duration: shell.active === "themes" ? 320 : 160
                    easing.type: shell.active === "themes" ? Easing.OutQuint : Easing.OutCubic
                }
            }
        }

        Behavior on implicitWidth {
            NumberAnimation {
                duration: shell.animSpeed
                easing.type: Easing.OutQuint
            }
        }

        Behavior on implicitHeight {
            NumberAnimation {
                duration: shell.animSpeed
                easing.type: Easing.OutQuint
            }
        }

        Behavior on radius {
            NumberAnimation {
                duration: shell.animSpeed
                easing.type: Easing.OutQuint
            }
        }
    }
}
