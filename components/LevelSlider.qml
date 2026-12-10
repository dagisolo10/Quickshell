import QtQuick

Rectangle {
    id: bar

    signal levelChangedByUser(real value)

    property string icon
    property string label: ""
    property real level: 0.5
    property bool dragging: false
    readonly property int percent: Math.round(bar.clampedLevel * 100)
    readonly property real clampedLevel: Math.max(0, Math.min(1, bar.level))

    readonly property int inset: 16
    readonly property int trackHeight: 8

    function levelAt(x) {
        return Math.max(0, Math.min(1, (x - bar.inset) / Math.max(1, bar.width - bar.inset * 2)));
    }

    height: 52
    radius: 16
    color: theme.bg

    Text {
        text: bar.icon
        font.family: "Font Awesome 7 Free Solid"
        font.pixelSize: 13
        x: bar.inset
        anchors.baseline: labelText.baseline
        color: theme.accent
    }

    Text {
        id: labelText
        text: bar.label
        x: bar.inset + 22
        y: 12
        font.family: "SF Mono"
        font.pixelSize: 12
        font.weight: 600
        color: theme.fg
    }

    Text {
        text: bar.percent + "%"
        anchors.baseline: labelText.baseline
        anchors.right: parent.right
        anchors.rightMargin: bar.inset
        font.family: "SF Mono"
        font.pixelSize: 11
        color: theme.withAlpha(theme.fg, 0.5)
    }

    Rectangle {
        id: track
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: bar.inset
        anchors.rightMargin: bar.inset
        anchors.bottomMargin: 12
        height: bar.trackHeight
        radius: height / 2
        color: theme.withAlpha(theme.fg, 0.08)

        Rectangle {
            width: track.width * bar.clampedLevel
            height: parent.height
            radius: parent.radius
            color: theme.accent
        }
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
