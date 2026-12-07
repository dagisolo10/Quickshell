import Quickshell.Services.Mpris
import QtQuick.Layouts
import QtQuick
import Quickshell.Widgets
import Quickshell.Hyprland

Rectangle {
    id: media

    property real motion: 1
    readonly property var imageSize: 20
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null

    width: implicitWidth
    height: implicitHeight

    implicitHeight: 30
    implicitWidth: row.implicitWidth + 30

    border.width: 1
    border.color: shell.withAlpha(shell.colors.theme_border, 0.3)

    radius: height / 2
    color: colors.theme_bg

    RowLayout {
        id: row
        spacing: 8
        anchors.centerIn: parent

        // Workspaces
        Workspaces {}

        // Cover image
        CoverImage {
            artUrl: media.player.trackArtUrl
            imageSize: media.imageSize
        }

        // Fallback for cover image
        Text {
            text: "music_note"
            color: shell.colors.theme_good
            font.family: "Material Symbols Rounded"
            visible: media.player.trackArtUrl === ""
        }

        // Media metadata
        Text {
            id: labelText
            font.weight: 600
            font.pixelSize: 11
            elide: Text.ElideRight
            Layout.maximumWidth: 160
            color: shell.colors.theme_fg
            anchors.verticalCenter: parent.verticalCenter
            text: media.player ? `${media.player.trackTitle || ""} — ${media.player.trackArtist || "Unknown"}` : "Nothing playing"
        }

        // Equalizer
        EqualizerBars {
            playing: media.player ? media.player.isPlaying : false
            motion: media.motion
        }
    }
}
