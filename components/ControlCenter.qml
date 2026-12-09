import QtQuick
import Quickshell.Io

Item {
    id: root

    width: pill.width
    height: pill.height
    anchors.centerIn: pill

    visible: opacity > 0.01
    onDismissed: shell.active = "none"
    opacity: shell.active === "controlCenter" ? 1 : 0

    Behavior on opacity {
        NumberAnimation {
            duration: shell.active === "controlCenter" ? 320 : 160
            easing.type: shell.active === "controlCenter" ? Easing.OutQuint : Easing.OutCubic
        }
    }

    signal dismissed

    readonly property real preferredWidth: Math.min(480, shell.width * 0.4)
    readonly property real preferredHeight: 12 + brightness.y + brightness.height + 12

    property bool active: shell.active === "controlCenter"
    readonly property int gap: 10
    readonly property int padH: 12
    readonly property real unitWidth: (availWidth - gap * 2) / 3
    readonly property real availWidth: Math.max(0, width - padH * 2)

    // * Wifi-Network
    readonly property string netName: (net.value || "").trim()
    readonly property bool wifiOn: (wifiRadio.value || "").trim() === "enabled"
    readonly property bool netConnected: netName !== "" && netName !== "Disconnected"
    readonly property string netLabel: !wifiOn ? "Off" : (netConnected ? netName : "Not connected")

    function spanWidth(span) {
        return span <= 0 ? 0 : (unitWidth * span) + (gap * (span - 1));
    }

    function toggleWifi() {
        wifiToggleProc.command = ["nmcli", "radio", "wifi", root.wifiOn ? "off" : "on"];
        wifiToggleProc.running = true;
        wifiPollTimer.restart();
    }

    Process {
        id: wifiToggleProc
        running: false
    }

    Timer {
        id: wifiPollTimer
        interval: 100
        repeat: false
        onTriggered: {
            net.refresh();
            wifiList.refresh();
            wifiRadio.refresh();
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.active
        onActivated: root.dismissed()
    }

    Item {
        anchors.fill: parent
        anchors.topMargin: 14
        anchors.leftMargin: root.padH
        anchors.rightMargin: root.padH

        // * Header
        Item {
            id: header
            height: 24
            width: parent.width

            IconButton {
                fg: theme.fg
                glyph: "\uf060"
                onClicked: root.dismissed()
            }

            Text {
                color: theme.fg
                font.weight: 600
                font.pixelSize: 15
                anchors.leftMargin: 40
                text: "Control Center"
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        // * Wi-Fi / Audio (3-col grid: 1 span + 2 span)
        Row {
            id: rowA
            height: 46
            spacing: root.gap
            width: parent.width
            anchors.topMargin: 12
            anchors.top: header.bottom

            ControlTile {
                on: wifiOn
                icon: "\uf1eb"
                title: "Wi-Fi"
                subtitle: netLabel
                height: parent.height
                width: root.spanWidth(1)
                iconToggle: toggleWifi
                openAction: () => {
                    if (!wifiOn) {
                        toggleWifi();
                    }

                    shell.active = "network";
                }
            }

            ControlTile {
                id: audio
                on: true
                icon: "\uf028"
                title: "Audio"
                height: parent.height
                width: root.spanWidth(2)
                subtitle: "Raptor Lake-P/U/H cAVS HDMI / DisplayPort 1"

                iconToggle: () => audio.on = !audio.on
            }
        }

        // * Bluetooth / Peace / Night light (3-col grid: 1 + 1 + 1)
        Row {
            id: rowB
            height: 44
            spacing: root.gap
            width: parent.width
            anchors.topMargin: 12
            anchors.top: rowA.bottom

            ControlTile {
                id: bt
                on: false
                icon: "\uf294"
                subtitle: "Off"
                title: "Bluetooth"
                height: parent.height
                width: root.spanWidth(1)

                iconToggle: () => bt.on = !bt.on
            }

            ControlTile {
                id: peace
                on: true
                icon: "\uf7b6"
                title: "Peace"
                subtitle: "On"
                height: parent.height
                width: root.spanWidth(1)

                iconToggle: () => peace.on = !peace.on
            }

            ControlTile {
                id: nightLight
                on: true
                icon: "\uf186"
                subtitle: "On"
                title: "Night Light"
                height: parent.height
                width: root.spanWidth(1)

                iconToggle: () => Qt.on = !Qt.on
            }
        }

        // * Volume
        LevelSlider {
            id: volume
            level: 0.36
            icon: "\uf028"
            width: parent.width
            anchors.topMargin: 12
            anchors.top: rowB.bottom
        }

        // * Brightness
        LevelSlider {
            id: brightness
            level: 0.44
            icon: "\uf185"
            width: parent.width
            anchors.topMargin: 12
            anchors.top: volume.bottom
        }
    }
}
