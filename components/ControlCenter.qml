import QtQuick

Item {
    id: root

    width: pill.width
    height: pill.height
    anchors.centerIn: pill

    visible: opacity > 0.01
    opacity: shell.active === "controlCenter" ? 1 : 0

    onDismissed: shell.active = "none"

    Behavior on opacity {
        NumberAnimation {
            duration: shell.active === "controlCenter" ? 320 : 160
            easing.type: shell.active === "controlCenter" ? Easing.OutQuint : Easing.OutCubic
        }
    }

    property bool active: shell.active === "controlCenter"

    signal dismissed

    readonly property int gap: 10
    readonly property int padH: 12
    readonly property real unitWidth: (availWidth - gap * 2) / 3
    readonly property real availWidth: Math.max(0, width - padH * 2)

    function spanWidth(span) {
        return span <= 0 ? 0 : (unitWidth * span) + (gap * (span - 1));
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

            Text {
                id: back
                text: "\uf060"
                font.pixelSize: 13
                anchors.leftMargin: 10
                anchors.left: parent.left
                font.family: "Font Awesome 7 Free Solid"
                anchors.verticalCenter: parent.verticalCenter
                color: theme.withAlpha(theme.fg, backMouse.containsMouse ? 1.0 : 0.65)
            }

            MouseArea {
                id: backMouse
                anchors.fill: back
                anchors.margins: -8
                hoverEnabled: true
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
                id: wifi
                on: true
                icon: "\uf1eb"
                title: "Wi-Fi"
                height: parent.height
                subtitle: "Atlantis 5G"
                width: root.spanWidth(1)

                MouseArea {
                    anchors.fill: parent
                    onClicked: wifi.on = !wifi.on
                    cursorShape: Qt.PointingHandCursor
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

                MouseArea {
                    anchors.fill: parent
                    onClicked: audio.on = !audio.on
                    cursorShape: Qt.PointingHandCursor
                }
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

                MouseArea {
                    anchors.fill: parent
                    onClicked: bt.on = !bt.on
                    cursorShape: Qt.PointingHandCursor
                }
            }

            ControlTile {
                id: peace
                on: true
                icon: "\uf7b6"
                title: "Peace"
                subtitle: "On"
                height: parent.height
                width: root.spanWidth(1)

                MouseArea {
                    anchors.fill: parent
                    onClicked: peace.on = !peace.on
                    cursorShape: Qt.PointingHandCursor
                }
            }

            ControlTile {
                id: nightLight
                on: true
                icon: "\uf186"
                subtitle: "On"
                title: "Night Light"
                height: parent.height
                width: root.spanWidth(1)

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: nightLight.on = !nightLight.on
                }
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
