import QtQuick

Item {
    id: equalizer

    readonly property int barCount: 4

    property real barSpacing: 2
    property real barWidth: 2.5
    property bool fromBottom: false
    property int bottomY: fromBottom ? 2 : 1
    property real motion: fromBottom ? 1 : 0.8
    property real barMaxHeight: fromBottom ? 14 : 10
    property bool playing: !!shell.player.isPlaying

    property color accent: theme.accent
    property color idleColor: theme.fgMuted

    visible: equalizer.playing
    implicitHeight: barMaxHeight
    implicitWidth: barCount * barWidth + (barCount - 1) * barSpacing

    Repeater {
        model: equalizer.barCount

        Rectangle {
            id: bar
            required property int index

            property real level: 0.2

            x: bar.index * (equalizer.barWidth + equalizer.barSpacing)
            y: (equalizer.barMaxHeight - height) / equalizer.bottomY

            radius: width / 2
            width: equalizer.barWidth
            height: Math.max(3, equalizer.barMaxHeight * (equalizer.playing ? level : 0.2))
            color: equalizer.playing ? equalizer.accent : equalizer.idleColor

            Behavior on height {
                NumberAnimation {
                    duration: Math.max(90, 170 / Math.max(0.2, equalizer.motion))
                    easing.type: Easing.OutSine
                }
            }

            Timer {
                repeat: true
                triggeredOnStart: true
                running: equalizer.playing
                interval: Math.max(55, (95 + bar.index * 17) / Math.max(0.2, equalizer.motion))
                onTriggered: {
                    const floor = 0.2;
                    const ceiling = 1.0;
                    const target = floor + Math.random() * (ceiling - floor);
                    const nextLevel = bar.level + (target - bar.level) * 0.75;
                    bar.level = Math.max(0.12, Math.min(1.0, nextLevel));
                }
            }
        }
    }
}
