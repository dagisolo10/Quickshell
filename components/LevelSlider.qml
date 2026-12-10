import QtQuick

Rectangle {
    id: bar

    signal levelChangedByUser(real value)

    property string icon
    property real level: 0.5
    property bool dragging: false
    readonly property int percent: Math.round(bar.clampedLevel * 100)
    readonly property real clampedLevel: Math.max(0, Math.min(1, bar.level))

    function levelAt(x) {
        return Math.max(0, Math.min(1, x / Math.max(1, bar.width)));
    }

    height: 32
    clip: true
    radius: height / 2
    color: theme.withAlpha(theme.fg, 0.06)

    Rectangle {
        height: bar.height
        radius: bar.radius
        color: theme.accent
        width: bar.width * bar.clampedLevel
    }

    Item {
        x: 4
        width: 24
        height: parent.height

        Text {
            text: bar.icon
            font.pixelSize: 12
            anchors.centerIn: parent
            font.family: "Font Awesome 7 Free Solid"
            color: (bar.width * bar.clampedLevel) < (bar.width * 0.025) ? theme.withAlpha(theme.fg, 0.85) : theme.withAlpha(theme.bg, 0.75)
        }
    }

    Text {
        id: percentLabel
        font.weight: 600
        font.pixelSize: 11
        anchors.rightMargin: 10
        text: bar.percent + "%"
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        color: (bar.width * bar.clampedLevel) > (bar.width - width) ? theme.withAlpha(theme.bg, 0.85) : theme.withAlpha(theme.fg, 0.75)
    }

    MouseArea {
        anchors.fill: parent
        preventStealing: true
        cursorShape: Qt.PointingHandCursor

        onPressed: mouse => {
            bar.dragging = true;
            const next = bar.levelAt(mouse.x);
            bar.level = next;
            bar.levelChangedByUser(next);
        }

        onPositionChanged: mouse => {
            if (!bar.dragging) {
                return;
            }
            const next = bar.levelAt(mouse.x);
            bar.level = next;
            bar.levelChangedByUser(next);
        }

        onReleased: mouse => {
            if (!bar.dragging) {
                return;
            }
            const next = bar.levelAt(mouse.x);
            bar.level = next;
            bar.levelChangedByUser(next);
            bar.dragging = false;
        }

        onCanceled: bar.dragging = false
    }
}
