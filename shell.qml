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
    property string active: "none" // "none" | "themes" | "controlCenter" | "network"
    property bool dismissAreaEnabled: shell.active !== "none"

    IpcHandler {
        target: "theme"
        function toggle(): void {
            shell.active = shell.active === "themes" ? "none" : "themes";
        }
    }

    IpcHandler {
        target: "controlCenter"
        function toggle(): void {
            shell.active = shell.active === "controlCenter" ? "none" : "controlCenter";
        }
    }

    IpcHandler {
        target: "network"
        function toggle(): void {
            shell.active = shell.active === "network" ? "none" : "network";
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

    WlrLayershell.keyboardFocus: shell.dismissAreaEnabled ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: Region {
        item: shell.dismissAreaEnabled ? dismissRegion : pill
    }

    Item {
        id: dismissRegion
        z: -1
        anchors.fill: parent

        MouseArea {
            anchors.fill: parent
            onClicked: shell.active = "none"
            enabled: shell.dismissAreaEnabled
        }
    }

    color: "transparent"
    exclusiveZone: shell.shellHeight
    implicitHeight: shell.maxExpandedHeight

    Rectangle {
        id: pill

        clip: true
        color: "#040e0d"

        function targetRadius() {
            switch (shell.active) {
            case "themes":
                return 24;
            case "controlCenter":
                return 20;
            case "network":
                return 20;
            default:
                return 16;
            }
        }

        function targetWidth() {
            switch (shell.active) {
            case "themes":
                return Math.min(720, shell.width * 0.6);
            case "controlCenter":
                return Math.min(500, shell.width * 0.45);
            case "network":
                return Math.min(440, shell.width * 0.3);
            default:
                return clockItem.implicitWidth + 48;
            }
        }

        function targetHeight() {
            switch (shell.active) {
            case "themes":
                return 180;
            case "controlCenter":
                return 252;
            case "network":
                return 310;
            default:
                return 30;
            }
        }

        radius: targetRadius()
        implicitWidth: targetWidth()
        implicitHeight: targetHeight()

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter

        Clock {
            id: clockItem
        }

        ThemeSwitcher {
            id: themeSwitcher
        }

        ControlCenter {
            id: controlCenter
        }

        Network {
            id: wifiNetworkView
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
