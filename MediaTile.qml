import QtQuick
import QtQuick.Layouts

// Now-playing card: cover, track metadata, equalizer and transport controls.
Rectangle {
    id: tile

    required property var shell
    required property var player

    implicitHeight: 132
    radius: 18
    color: shell.withAlpha(shell.colors.theme_bg_alt || "#353543", 0.5)
    border.width: 1
    border.color: shell.withAlpha(shell.colors.theme_border || "#45475a", 0.3)

    RowLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 14

        CoverImage {
            imageSize: 62
            artUrl: tile.player ? (tile.player.trackArtUrl || "") : ""
        }

        Rectangle {
            visible: !tile.player || !tile.player.trackArtUrl
            Layout.preferredWidth: 62
            Layout.preferredHeight: 62
            radius: 14
            color: shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.14)
            border.width: 1
            border.color: shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.3)

            Text {
                anchors.centerIn: parent
                text: "music_note"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 24
                color: shell.colors.theme_accent || "#89b4fa"
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: tile.player ? (tile.player.trackTitle || "Unknown track") : "Nothing playing"
                    font.pixelSize: 15
                    font.weight: 700
                    color: shell.colors.theme_fg || "#cdd6f4"
                    elide: Text.ElideRight
                }

                EqualizerBars {
                    visible: tile.player && tile.player.isPlaying
                    playing: tile.player ? tile.player.isPlaying : false
                    barMaxHeight: 15
                }
            }

            Text {
                Layout.fillWidth: true
                text: tile.player ? (tile.player.trackArtist || "Unknown artist") : "Play something and it will show up here"
                font.pixelSize: 10
                color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.9)
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                visible: tile.player && tile.player.trackAlbum
                text: tile.player ? (tile.player.trackAlbum || "") : ""
                font.pixelSize: 9
                color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.65)
                elide: Text.ElideRight
            }
        }

        RowLayout {
            spacing: 8

            CircleButton {
                icon: "skip_previous"
                iconSize: 18
                filled: true
                active: tile.player && tile.player.canGoPrevious
                onClicked: {
                    if (tile.player)
                        tile.player.previous();
                }
            }

            CircleButton {
                icon: tile.player && tile.player.isPlaying ? "pause" : "play_arrow"
                size: 46
                iconSize: 24
                accent: true
                filled: true
                active: tile.player && tile.player.canTogglePlaying
                onClicked: {
                    if (tile.player)
                        tile.player.togglePlaying();
                }
            }

            CircleButton {
                icon: "skip_next"
                iconSize: 18
                filled: true
                active: tile.player && tile.player.canGoNext
                onClicked: {
                    if (tile.player)
                        tile.player.next();
                }
            }
        }
    }
}
