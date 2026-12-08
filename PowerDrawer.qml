import QtQuick
import QtQuick.Layouts

// Power settings: power profile selection.
ColumnLayout {
    id: root

    required property var shell

    property string profile: ""

    signal profileRequested(string profile)

    readonly property string activeProfile: profile.trim()

    spacing: 8

    Text {
        text: "Power profile"
        font.pixelSize: 10
        color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.9)
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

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

                Layout.fillWidth: true
                implicitHeight: 38
                radius: 10
                property bool active: root.activeProfile === modelData.id
                color: active ? shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.16) : (ppHover.hovered ? shell.withAlpha(shell.colors.theme_fg || "#cdd6f4", 0.06) : "transparent")
                border.width: 1
                border.color: active ? shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.4) : shell.withAlpha(shell.colors.theme_border || "#45475a", 0.25)

                HoverHandler {
                    id: ppHover
                }

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        text: modelData.icon
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 14
                        color: profileCard.active ? (shell.colors.theme_accent || "#89b4fa") : (shell.colors.theme_fg_muted || "#9aa1b7")
                    }

                    Text {
                        text: modelData.label
                        font.pixelSize: 10
                        font.weight: profileCard.active ? 700 : 500
                        color: profileCard.active ? (shell.colors.theme_fg || "#cdd6f4") : shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.9)
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.profileRequested(modelData.id)
                }
            }
        }
    }
}
