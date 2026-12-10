import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

Item {
    id: powerProfile

    width: pill.width
    height: pill.height
    anchors.centerIn: pill

    property int padding: 20
    property real preferredWidth: contentRow.implicitWidth + 24
    property real preferredHeight: contentRow.implicitHeight + 24

    readonly property string activeProfile: powerPoller.value.trim()

    visible: opacity > 0.01
    opacity: shell.active === "power" ? 1 : 0

    Behavior on opacity {
        NumberAnimation {
            duration: shell.active === "power" ? 320 : 160
            easing.type: shell.active === "power" ? Easing.OutQuint : Easing.OutCubic
        }
    }

    function refresh() {
        powerGetProc.running = true;
    }

    function setPowerProfile(nextProfile) {
        powerSetProc.command = ["powerprofilesctl", "set", nextProfile];
        powerSetProc.running = true;
        Qt.callLater(() => powerProfile.refresh());
    }

    Process {
        id: powerSetProc
        running: false
    }

    Process {
        id: powerGetProc
        running: false
        command: ["powerprofilesctl", "get"]
        stdout: SplitParser {
            onRead: data => {
                powerProfile.profile = data.trim();
            }
        }
    }

    RowLayout {
        id: contentRow
        spacing: 12
        anchors.centerIn: parent

        Repeater {
            model: [
                {
                    id: "power-saver",
                    label: "Saver",
                    icon: "energy_savings_leaf"
                },
                {
                    id: "balanced",
                    label: "Balanced",
                    icon: "balance"
                },
                {
                    id: "performance",
                    label: "Performance",
                    icon: "bolt"
                }
            ]

            delegate: Rectangle {
                id: profileCard

                required property var modelData
                readonly property bool active: powerProfile.activeProfile === modelData.id

                radius: 12
                implicitHeight: 38
                border.width: active ? 1.5 : 1
                Layout.preferredWidth: active ? 116 : 104
                scale: active ? 1.02 : (ppHover.hovered ? 1.01 : 1.0)
                border.color: active ? theme.accent : (ppHover.hovered ? theme.withAlpha(theme.fg, 0.22) : theme.withAlpha(theme.border, 0.25))
                color: active ? theme.withAlpha(theme.accent, 0.28) : (ppHover.hovered ? theme.withAlpha(theme.fg, 0.09) : theme.withAlpha(theme.fg, 0.04))

                Behavior on Layout.preferredWidth {
                    NumberAnimation {
                        duration: 200
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on scale {
                    NumberAnimation {
                        duration: 180
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on color {
                    ColorAnimation {
                        duration: 160
                    }
                }

                Behavior on border.color {
                    ColorAnimation {
                        duration: 160
                    }
                }

                HoverHandler {
                    id: ppHover
                }

                RowLayout {
                    spacing: 6
                    anchors.centerIn: parent

                    Text {
                        font.pixelSize: 15
                        text: modelData.icon
                        font.family: "Material Symbols Rounded"
                        color: profileCard.active ? theme.accent : theme.fgMuted
                    }

                    Text {
                        font.pixelSize: 10
                        text: modelData.label
                        font.family: "SF Mono"
                        font.weight: profileCard.active ? 700 : 500
                        color: profileCard.active ? theme.fg : theme.withAlpha(theme.fgMuted, 0.85)
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: powerProfile.setPowerProfile(modelData.id)
                }
            }
        }
    }
}
