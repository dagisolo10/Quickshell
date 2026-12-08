import QtQuick

// Volume tile with a draggable level slider. Clicking anywhere else on the
// tile is handled by the parent (opens sound settings).
DashTile {
    id: tile

    required property var shell
    property int volume: 0
    property bool muted: false

    signal volumeRequested(real percent)

    icon: tile.muted ? "volume_off" : (tile.volume <= 0 ? "volume_mute" : (tile.volume < 50 ? "volume_down" : "volume_up"))
    label: "Sound"
    value: tile.volume + "%"
    hint: tile.muted ? "Muted · click for settings" : "Click for settings"
    accent: tile.muted ? (shell.colors.theme_fg_muted || "#9aa1b7") : (shell.colors.theme_accent || "#89b4fa")

    Item {
        id: volumeSlider
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: 18

        property bool dragging: false
        readonly property bool hot: dragging || hover.hovered
        readonly property real fraction: Math.max(0, Math.min(1, tile.volume / 100))

        function valueAt(x) {
            return Math.max(0, Math.min(100, Math.round((x / width) * 100)));
        }

        HoverHandler {
            id: hover
        }

        Rectangle {
            id: volTrack
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: volumeSlider.hot ? 6 : 4
            radius: height / 2
            color: shell.withAlpha(shell.colors.theme_border || "#45475a", 0.55)

            Behavior on height {
                NumberAnimation {
                    duration: 120
                    easing.type: Easing.OutCubic
                }
            }

            Rectangle {
                width: volTrack.width * volumeSlider.fraction
                height: parent.height
                radius: parent.radius
                color: tile.muted ? shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.6) : (shell.colors.theme_accent || "#89b4fa")
            }
        }

        Rectangle {
            id: volKnob
            width: volumeSlider.hot ? 11 : 8
            height: width
            radius: width / 2
            x: Math.max(0, Math.min(volTrack.width - width, volTrack.width * volumeSlider.fraction - width / 2))
            anchors.verticalCenter: volTrack.verticalCenter
            color: shell.colors.theme_fg || "#cdd6f4"
            border.width: 2
            border.color: tile.muted ? shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.7) : (shell.colors.theme_accent || "#89b4fa")
            opacity: volumeSlider.hot ? 1 : 0.85

            Behavior on width {
                NumberAnimation {
                    duration: 120
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    duration: 120
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            anchors.topMargin: -6
            anchors.bottomMargin: -6
            cursorShape: Qt.PointingHandCursor
            preventStealing: true

            onPressed: mouse => {
                volumeSlider.dragging = true;
                tile.volumeRequested(volumeSlider.valueAt(mouse.x));
            }
            onPositionChanged: mouse => {
                if (volumeSlider.dragging)
                    tile.volumeRequested(volumeSlider.valueAt(mouse.x));
            }
            onReleased: mouse => {
                if (!volumeSlider.dragging)
                    return;
                tile.volumeRequested(volumeSlider.valueAt(mouse.x));
                volumeSlider.dragging = false;
            }
            onCanceled: volumeSlider.dragging = false
        }
    }
}
