import QtQuick
import QtQuick.Layouts

RowLayout {
    spacing: 2

    Repeater {
        model: 4

        Rectangle {
            id: bar

            property real level: 0.2
            required property int index

            width: 2.5
            radius: width / 2
            height: Math.max(3, media.height * (media.player.isPlaying ? level : 0.2))

            anchors.verticalCenter: parent.verticalCenter
            color: media.player.isPlaying ? shell.colors.theme_accent : shell.colors.theme_fg_muted

            Behavior on height {
                NumberAnimation {
                    easing.type: Easing.OutCubic
                    duration: Math.max(60, 150 / Math.max(0.1, media.motion))
                }
            }

            Timer {
                repeat: true
                running: media.player.isPlaying
                onTriggered: bar.level = 0.2 + Math.random() * 0.3
                interval: Math.max(80, (170 + bar.index * 25) / Math.max(0.1, media.motion))
            }
        }
    }
}
