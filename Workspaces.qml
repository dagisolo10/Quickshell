import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: wsRow
    spacing: 6

    readonly property int size: 6

    implicitWidth: wsRow.childrenRect.width
    implicitHeight: 24

    Repeater {
        model: Hyprland.workspaces

        Item {
            id: wsItem

            required property var modelData
            readonly property bool isOccupied: modelData.toplevels.values.length > 0
            readonly property int targetWidth: modelData.active ? wsRow.size * 4 : wsRow.size

            Layout.preferredWidth: targetWidth
            Layout.preferredHeight: 24
            Layout.alignment: Qt.AlignVCenter

            Behavior on Layout.preferredWidth {
                NumberAnimation {
                    duration: 500
                    easing.type: Easing.OutCubic
                }
            }

            Rectangle {
                width: parent.width
                height: wsRow.size
                radius: height / 2
                anchors.centerIn: parent
                color: wsItem.modelData.active ? shell.colors.theme_accent : wsItem.modelData.urgent ? shell.colors.theme_bad : wsItem.modelData.hasFullscreen ? shell.colors.theme_good : wsItem.isOccupied ? shell.withAlpha(shell.colors.theme_fg_muted, 0.7) : shell.colors.theme_bg_alt
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: wsItem.modelData.activate()
            }
        }
    }
}
