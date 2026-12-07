import QtQuick

// A small self-contained equalizer. Heights are animated directly (never
// through a layout) so the bars stay perfectly stable on their baseline.
Item {
    id: equalizer

    property bool playing: true
    property real motion: 1
    property real barMaxHeight: 16
    property real barWidth: 2.5
    property real barSpacing: 2

    property color accent: shell.colors.theme_accent ? shell.colors.theme_accent : "#89b4fa"
    property color idleColor: shell.colors.theme_fg_muted ? shell.colors.theme_fg_muted : "#9aa1b7"

    readonly property int barCount: 4

    implicitWidth: barCount * barWidth + (barCount - 1) * barSpacing
    implicitHeight: barMaxHeight

    Repeater {
        model: equalizer.barCount

        Rectangle {
            id: bar
            required property int index

            property real level: 0.2

            x: bar.index * (equalizer.barWidth + equalizer.barSpacing)
            width: equalizer.barWidth
            height: Math.max(3, equalizer.barMaxHeight * (equalizer.playing ? level : 0.2))
            y: (equalizer.barMaxHeight - height) / 2
            radius: width / 2
            color: equalizer.playing ? equalizer.accent : equalizer.idleColor

            Behavior on height {
                NumberAnimation {
                    duration: Math.max(90, 170 / Math.max(0.2, equalizer.motion))
                    easing.type: Easing.OutSine
                }
            }

            Timer {
                repeat: true
                running: equalizer.playing
                interval: Math.max(55, (105 + bar.index * 14) / Math.max(0.2, equalizer.motion))
                triggeredOnStart: true
                onTriggered: {
                    const floor = 0.16 + bar.index * 0.025;
                    const ceiling = 0.62 + bar.index * 0.3;
                    const next = floor + Math.random() * (ceiling - floor);
                    // Chase the new target from where the bar already is, so
                    // rapid updates read as continuous motion instead of a
                    // sequence of independent jumps.
                    bar.level = Math.max(floor - 0.1, Math.min(ceiling, bar.level + (next - bar.level) * 0.7));
                }
            }
        }
    }
}
