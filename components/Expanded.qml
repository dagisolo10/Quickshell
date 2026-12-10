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
                spacing: 2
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
                    }
                }

                Text {
                    id: trackArtist
                    font.weight: 600
                    font.pixelSize: 10
                    font.family: "SF Mono"
                    Layout.fillWidth: true
                    elide: Text.ElideRight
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
                font.pixelSize: 16
                color: theme.fgPrimary
                font.family: "Font Awesome"
                Layout.alignment: Qt.AlignHCenter
                text: Qt.formatDateTime(clock.date, "hh:mm")
            }

            Text {
                id: date
                font.weight: 600
                font.pixelSize: 10
                font.family: "Font Awesome"
                Layout.alignment: Qt.AlignHCenter
                color: theme.withAlpha(theme.fgPrimary, 0.45)
                text: Qt.formatDateTime(clock.date, "dddd, MMMM d")
            }
        }

        // * Right Status Pill
        Rectangle {
            radius: 12
            color: theme.bg
            width: settingsRow.implicitWidth + 24
            height: settingsRow.implicitHeight + 12

            RowLayout {
                id: settingsRow
                spacing: 12
                anchors.centerIn: parent

                Text {
                    id: wifi
                    text: "\uf1eb"
                    font.weight: 600
                    font.pixelSize: 13
                    font.family: "Font Awesome"
                    color: wifiNetworkView.wifiOn ? theme.good : theme.fg

                    MouseArea {
                        id: wifiMouse
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: shell.active = "network"
                    }
                }

                Text {
                    id: battery
                    text: "\uf240"
                    color: theme.fg
                    font.weight: 600
                    font.pixelSize: 13
                    font.family: "Font Awesome"
                }
            }
        }
    }
}
