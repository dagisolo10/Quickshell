import QtQuick
import Quickshell
import Quickshell.Hyprland

// Workspace tile: active workspace plus a segmented, animated workspace track.
DashTile {
    id: tile

    required property var shell

    readonly property var activeWs: {
        const list = Hyprland.workspaces.values || [];
        return list.find(w => w.active) || null;
    }

    icon: "view_week"
    label: "Workspaces"
    value: tile.activeWs ? String(tile.activeWs.id) : "—"
    hint: tile.activeWs ? (tile.activeWs.toplevels.values.length + " window" + (tile.activeWs.toplevels.values.length === 1 ? "" : "s")) : "No workspace"
    onClicked: {
        if (tile.activeWs)
            tile.activeWs.activate();
    }

    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        width: wsRow.width + 14
        height: 30

        Rectangle {
            anchors.fill: parent
            radius: 999
            color: shell.withAlpha(shell.colors.theme_bg || "#1e1e2e", 0.5)
            border.width: 1
            border.color: shell.withAlpha(shell.colors.theme_border || "#45475a", 0.35)
        }

        Row {
            id: wsRow
            anchors.centerIn: parent
            spacing: 4

            Repeater {
                model: Hyprland.workspaces

                delegate: Rectangle {
                    id: wsPill
                    required property var modelData

                    property bool current: modelData.active

                    width: current ? 60 : 30
                    height: 22
                    radius: 7
                    color: current ? (shell.colors.theme_accent || "#89b4fa") : modelData.urgent ? shell.withAlpha(shell.colors.theme_bad || "#f38ba8", 0.85) : wsHover.hovered ? shell.withAlpha(shell.colors.theme_fg || "#cdd6f4", 0.12) : "transparent"

                    Behavior on width {
                        NumberAnimation {
                            duration: 220
                            easing.type: Easing.OutCubic
                        }
                    }
                    Behavior on color {
                        ColorAnimation {
                            duration: 160
                        }
                    }

                    HoverHandler {
                        id: wsHover
                        enabled: !wsPill.current
                    }

                    Text {
                        anchors.centerIn: parent
                        text: wsPill.modelData.id
                        font.pixelSize: 10
                        font.weight: 700
                        color: wsPill.current ? (shell.colors.theme_bg || "#1e1e2e") : shell.withAlpha(shell.colors.theme_fg || "#cdd6f4", 0.8)
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wsPill.modelData.activate()
                    }
                }
            }
        }
    }
}
