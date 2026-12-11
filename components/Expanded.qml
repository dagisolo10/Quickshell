import QtQuick
import Quickshell
import Quickshell.Io
import QtQuick.Layouts
import Quickshell.Widgets
import Quickshell.Services.Mpris

Item {
    id: expandedView

    width: pill.width
    height: pill.height
    anchors.centerIn: pill

    property int imageSize: 32
    property int maximumWidth: 200
    property real preferredWidth: row.implicitWidth + 32
    property real preferredHeight: row.implicitHeight + 26

    visible: opacity > 0.01
    signal dismissed // ! comment
    onDismissed: shell.active = "none" // ! comment
    opacity: shell.active === "expanded" ? 1 : 0

    // * Battery
    readonly property bool charging: batRaw === "charging"
    readonly property var batParts: (bat.value || "").trim().split(/\r?\n/)
    readonly property string batRaw: (batParts[0] || "").trim().toLowerCase()
    readonly property int percent: {
        const raw = parseInt((batParts[1] || "0").replace("%", "").trim(), 10);
        return Number.isNaN(raw) ? 0 : Math.max(0, Math.min(100, raw));
    }

    readonly property color levelAccent: {
        if (expandedView.percent <= 15)
            return theme.bad;
        if (expandedView.charging || expandedView.percent >= 100)
            return theme.good;
        if (expandedView.percent <= 30)
            return theme.warn;
        return theme.fgMuted;
    }

    function iconName() {
        if (expandedView.charging)
            return "battery_android_frame_bolt";
        if (expandedView.percent <= 10)
            return "battery_android_0";
        if (expandedView.percent <= 25)
            return "battery_android_1";
        if (expandedView.percent <= 40)
            return "battery_android_2";
        if (expandedView.percent <= 55)
            return "battery_android_3";
        if (expandedView.percent <= 70)
            return "battery_android_4";
        if (expandedView.percent <= 85)
            return "battery_android_5";
        if (expandedView.percent < 100)
            return "battery_android_6";
        return "battery_android_full";
    }

    Behavior on opacity {
        NumberAnimation {
            duration: shell.active === "expanded" ? 320 : 160
            easing.type: shell.active === "expanded" ? Easing.OutQuint : Easing.OutCubic
        }
    }

    MouseArea {
        hoverEnabled: true
        anchors.fill: parent
        enabled: shell.active === "expanded"
        onExited: {
            if (shell.active === "expanded") {
                shell.active = "none";
            }
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    RowLayout {
        id: row
        spacing: 120
        anchors.centerIn: parent

        // * Media Section
        RowLayout {
            id: mediaSection
            spacing: 10

            CoverImage {
                id: coverArt
                artUrl: shell.player.trackArtUrl
                imageSize: expandedView.imageSize
                visible: shell.player && shell.player.trackArtUrl !== ""
            }

            Rectangle {
                id: artBox
                radius: 8
                clip: true
                width: expandedView.imageSize
                height: expandedView.imageSize
                visible: !shell.player || !coverArt.visible
                color: theme.withAlpha(theme.fgPrimary, 0.08)

                Text {
                    text: "\uf001"
                    font.pixelSize: 13
                    anchors.centerIn: parent
                    font.family: "Font Awesome"
                    color: theme.withAlpha(theme.fgPrimary, 0.65)
                }
            }

            ColumnLayout {
                spacing: 6
                Layout.fillWidth: true
                Layout.maximumWidth: expandedView.maximumWidth

                RowLayout {
                    spacing: 5
                    Layout.fillWidth: true

                    EqualizerBars {}

                    Text {
                        id: trackTitle
                        color: theme.fg
                        font.weight: 700
                        font.pixelSize: 12
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        font.family: "Font Awesome"
                        text: shell.player ? (shell.player.trackTitle || "Unknown track") : "Nothing playing"

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton

                            Timer {
                                id: toggleTimer
                                interval: 200
                                repeat: false
                                onTriggered: {
                                    if (shell.player) {
                                        shell.player.togglePlaying();
                                    }
                                }
                            }

                            onClicked: mouse => {
                                if (!shell.player) {
                                    return;
                                }
                                if (mouse.button === Qt.RightButton) {
                                    toggleTimer.stop();
                                    shell.player.previous();
                                } else if (mouse.button === Qt.LeftButton) {
                                    toggleTimer.restart();
                                }
                            }

                            onDoubleClicked: mouse => {
                                if (!shell.player) {
                                    return;
                                }
                                if (mouse.button === Qt.LeftButton) {
                                    toggleTimer.stop();
                                    shell.player.next();
                                }
                            }
                        }
                    }
                }

                Text {
                    id: trackArtist
                    font.weight: 600
                    font.pixelSize: 10
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.family: "Font Awesome"
                    color: theme.withAlpha(theme.fg, 0.5)
                    text: shell.player ? (shell.player.trackArtist || "Unknown artist") : "Play something and it will show up here"
                }
            }
        }

        // * Center Clock
        ColumnLayout {
            id: clockColumn
            spacing: 2
            anchors.centerIn: parent

            Text {
                id: time
                font.weight: 700
                font.pixelSize: 20
                color: theme.fgPrimary
                font.family: "Font Awesome"
                Layout.alignment: Qt.AlignHCenter
                text: Qt.formatDateTime(clock.date, "hh:mm")
            }

            Text {
                id: date
                font.weight: 500
                font.pixelSize: 11
                font.family: "Font Awesome"
                Layout.alignment: Qt.AlignHCenter
                color: theme.withAlpha(theme.fgMuted, 1)
                text: Qt.formatDateTime(clock.date, "dddd, MMMM d")
            }
        }

        // * Right Status Pill
        Rectangle {
            radius: 12
            color: theme.bgAlt
            width: settingsRow.implicitWidth + 24
            height: settingsRow.implicitHeight + 12

            RowLayout {
                id: settingsRow
                spacing: 16
                anchors.centerIn: parent

                Text {
                    id: wifi
                    text: "\uf1eb"
                    font.weight: 600
                    font.pixelSize: 13
                    font.family: "Font Awesome"
                    color: wifiNetworkView.wifiOn ? theme.good : theme.fg

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: shell.active = "network"
                    }
                }

                Text {
                    id: bt
                    text: "\uf294"
                    font.weight: 600
                    font.pixelSize: 13
                    font.family: "Font Awesome"
                    color: bluetoothView.devices.some(device => device.connected) ? theme.good : theme.fg

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: shell.active = "bluetooth"
                    }
                }

                RowLayout {
                    spacing: 4

                    Text {
                        id: battery
                        font.weight: 600
                        font.pixelSize: 16
                        text: expandedView.iconName()
                        color: expandedView.levelAccent
                        font.family: "Material Symbols Rounded"
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        id: batteryPercent
                        font.weight: 700
                        font.pixelSize: 11
                        font.family: "Font Awesome"
                        color: expandedView.levelAccent
                        text: expandedView.percent + "%"
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: shell.active = "power"
                    }
                }
            }
        }
    }
}
