import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland

RowLayout {
    id: root
    spacing: 6

    readonly property int size: 6

    implicitWidth: root.childrenRect.width

    Repeater {
        model: Hyprland.workspaces

        Item {
            id: wsItem

            required property var modelData
            readonly property bool isOccupied: modelData.toplevels.values.length > 0
            readonly property int targetWidth: modelData.active ? root.size * 4 : root.size

            Layout.preferredHeight: 24
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: targetWidth

            Behavior on Layout.preferredWidth {
                NumberAnimation {
                    duration: 500
                    easing.type: Easing.OutCubic
                }
            }

            Rectangle {
                width: parent.width
                height: root.size
                radius: height / 2
                anchors.centerIn: parent
                color: wsItem.modelData.active ? theme.accent : wsItem.modelData.urgent ? theme.bad : wsItem.modelData.hasFullscreen ? theme.good : wsItem.isOccupied ? theme.withAlpha(theme.fgMuted, 0.7) : theme.border
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: wsItem.modelData.activate()
            }
        }
    }
}
