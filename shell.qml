import QtQuick
import Quickshell
import Quickshell.Io
import QtQuick.Layouts
import "components"

PanelWindow {
    id: shell

    property int themeRevision: 0
    function withAlpha(col, a) {
        if (!col) {
            return Qt.rgba(1, 1, 1, a);
        }
        var c = Qt.color(col);
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    property int shellHeight: 36
    property int maxExpandedHeight: 136

    property int animSpeed: 500
    property bool expanded: true
    property string active: "none"
    readonly property var actionStates: ["lock", "suspend", "logout", "shutdown", "clock", "reboot"]
    readonly property bool isActionMode: !!actionStates.find(action => {
        console.log(action.toLowerCase(), shell.active.toLowerCase(), action.toLowerCase() == shell.active.toLowerCase());
        return action.toLowerCase() === shell.active.toLowerCase();
    })

    FileView {
        id: themeCss
        watchChanges: true
        path: "/home/ayakashi/.local/state/omarchy/current/theme/waybar.css"
        onFileChanged: {
            themeCss.reload();
            shell.themeRevision += 1;
        }
        onLoadFailed: error => console.warn("Failed to load waybar.css:", error)
    }

    readonly property var colors: {
        void (shell.themeRevision);
        const raw = themeCss.text();

        const map = {};
        const regEx = /@define-color\s+([a-zA-Z0-9_-]+)\s+(#[0-9a-fA-F]{3,8})\s*;/g;

        let m;
        while ((m = regEx.exec(raw)) !== null) {
            map[m[1]] = m[2];
        }

        map.theme_good = "#30d158";

        return map;
    }

    anchors {
        top: true
        left: true
        right: true
    }

    margins {
        top: 6
    }

    mask: Region {
        item: pill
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
        property int padding: 20

        radius: 16
        color: "#040e0d"

        function targetWidth() {
            console.log("shell.isActionMode", shell.isActionMode);
            if (shell.isActionMode) {
                return (actionLoader.item ? actionLoader.item.implicitWidth : 200) + padding * 2;
            }
            if (shell.active === "power") {
                return Math.max(powerRow.implicitWidth + padding * 2, 240);
            }
            return label.implicitWidth + 48;
        }

        function targetHeight() {
            if (shell.isActionMode) {
                return (actionLoader.item ? actionLoader.item.implicitHeight : 48) + padding;
            }
            if (shell.active === "power") {
                return Math.max(powerRow.implicitHeight + padding, 48);
            }
            return 30;
        }

        implicitWidth: targetWidth()
        implicitHeight: targetHeight()

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter

        MouseArea {
            hoverEnabled: true
            anchors.fill: parent
            // onExited: shell.active = "none"
            onClicked: shell.active = "power"
            // onEntered: shell.active = "power"
        }

        // * clock
        Text {
            id: label
            opacity: shell.active === "none" ? 1 : 0
            visible: opacity > 0.01

            font.weight: 600
            color: "#f5e2c5"
            font.pixelSize: 12
            elide: Text.ElideRight
            Layout.maximumWidth: 400
            anchors.centerIn: parent
            font.family: 'Font Awesome'
            text: Qt.formatDateTime(clock.date, "hh:mm:ss")

            Behavior on opacity {
                NumberAnimation {
                    duration: shell.animSpeed
                    easing.type: Easing.OutQuint
                }
            }
        }

        // * power buttons row
        Rectangle {
            id: powerContainer

            width: pill.width
            height: pill.height
            color: "transparent"
            radius: pill.radius
            visible: opacity > 0.01
            anchors.centerIn: parent
            opacity: shell.active === "power" ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: shell.animSpeed
                    easing.type: Easing.OutQuint
                }
            }

            RowLayout {
                id: powerRow
                spacing: 8
                anchors.centerIn: parent

                PowerButton {
                    icon: "\uf023"
                    label: "Lock"
                    active: shell.active === "lock"
                }

                PowerButton {
                    icon: "\uf186"
                    label: "Suspend"
                    active: shell.active === "suspend"
                }

                PowerButton {
                    icon: "\uf2f5"
                    label: "LogOut"
                    active: shell.active === "logout"
                }

                PowerButton {
                    icon: "\uf011"
                    label: "Shutdown"
                    active: shell.active === "shutdown"
                }

                PowerButton {
                    icon: "\uf021"
                    label: "Reboot"
                    active: shell.active === "reboot"
                }

                PowerButton {
                    icon: "\udb82\udd54"
                    label: "Clock"
                    active: shell.active === "clock"
                }
            }
        }

        // * active power action visual
        Loader {
            id: actionLoader
            anchors.centerIn: parent
            active: shell.isActionMode
            visible: opacity > 0.01
            opacity: shell.isActionMode ? 1 : 0
            sourceComponent: {
                switch (shell.active.toLowerCase()) {
                case "lock":
                    return lockView;
                case "suspend":
                    return suspendView;
                case "logout":
                    return logoutView;
                case "shutdown":
                    return shutdownView;
                case "reboot":
                    return rebootView;
                case "clock":
                    return clockView;
                default:
                    return null;
                }
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: shell.animSpeed
                    easing.type: Easing.OutQuint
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

    Component {
        id: lockView
        RowLayout {
            spacing: 12
            Text {
                text: "\uf023"
                font.pixelSize: 12
                font.weight: Font.Black
                font.family: "Font Awesome 7 Free Solid"
                color: shell.colors.theme_accent || "#f5e2c5"
            }
            Text {
                font.weight: 600
                color: "#f5e2c5"
                font.pixelSize: 11
                text: "Lock Session"
            }
        }
    }

    Component {
        id: suspendView
        RowLayout {
            spacing: 12
            Text {
                text: "\uf186"
                font.pixelSize: 12
                color: "#89b4fa"
                font.weight: Font.Black
                font.family: "Font Awesome 7 Free Solid"
            }
            Text {
                font.weight: 600
                color: "#f5e2c5"
                font.pixelSize: 11
                text: "Suspend System"
            }
        }
    }

    Component {
        id: logoutView
        RowLayout {
            spacing: 12
            Text {
                text: "\uf2f5"
                font.pixelSize: 12
                font.weight: Font.Black
                color: "#f9e2af"
                font.family: "Font Awesome 7 Free Solid"
            }
            Text {
                font.weight: 600
                color: "#f5e2c5"
                font.pixelSize: 11
                text: "Log Out Session"
            }
        }
    }

    Component {
        id: shutdownView
        RowLayout {
            spacing: 12
            Text {
                text: "\uf011"
                color: "#f38ba8"
                font.pixelSize: 12
                font.weight: Font.Black
                font.family: "Font Awesome 7 Free Solid"
            }
            Text {
                text: "Shut Down"
                font.weight: 600
                color: "#f5e2c5"
                font.pixelSize: 11
            }
        }
    }

    Component {
        id: rebootView
        RowLayout {
            spacing: 12
            Text {
                text: "\uf021"
                color: "#a6e3a1"
                font.pixelSize: 12
                font.weight: Font.Black
                font.family: "Font Awesome 7 Free Solid"
            }
            Text {
                font.weight: 600
                color: "#f5e2c5"
                font.pixelSize: 11
                text: "Reboot System"
            }
        }
    }

    Component {
        id: clockView
        Text {
            font.weight: 600
            color: "#f5e2c5"
            font.pixelSize: 11
            text: Qt.formatDateTime(clock.date, "hh:mm:ss")
        }
    }
}
