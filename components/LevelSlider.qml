import QtQuick

Rectangle {
    id: bar

    // ── API ─────────────────────────────────────────────
    property string icon: ""
    property real level: 0.5             // 0..1, set by the parent
    property bool muted: false
    property bool dragging: false

    signal moved(real value)
    signal levelChangedByUser(real value) // same as moved, old name
    signal iconClicked

    // ── Look ────────────────────────────────────────────
    property real dragValue: 0
    readonly property int pad: 14
    readonly property real clampedLevel: Math.max(0, Math.min(1, dragging ? dragValue : level))
    readonly property int percent: Math.round(clampedLevel * 100)

    // colors of the icon / value text depending on what is behind them
    readonly property color onTrack: theme.withAlpha(theme.fg, 0.75)
    readonly property color onFill: muted ? theme.fg : theme.bg
    readonly property color fillColor: muted ? theme.withAlpha(theme.accent, 0.35) : theme.accent

    function emitLevel(v) {
        bar.moved(v);
        bar.levelChangedByUser(v);
    }

    // The fill's rounded end is a circle whose centre follows the pointer, so
    // 0% is a full circle (never an oval) and 100% fills the whole bar.
    function levelAt(x) {
        return Math.max(0, Math.min(1, (x - bar.height / 2) / Math.max(1, bar.width - bar.height)));
    }

    height: 32
    radius: height / 2
    color: theme.withAlpha(theme.fg, area.containsMouse ? 0.12 : 0.08)

    Behavior on color {
        ColorAnimation {
            duration: 120
        }
    }

    // Lift the pill slightly while dragging. A transform (not height) keeps
    // the layout and the panel's own height completely still.
    transform: Scale {
        origin.x: bar.width / 2
        origin.y: bar.height / 2
        xScale: bar.dragging ? 1.015 : 1
        yScale: bar.dragging ? 1.12 : 1

        Behavior on xScale {
            NumberAnimation {
                duration: 160
                easing.type: Easing.OutCubic
            }
        }
        Behavior on yScale {
            NumberAnimation {
                duration: 160
                easing.type: Easing.OutCubic
            }
        }
    }

    // ── Layer 1: icon + value in "on the empty track" colors ──
    Text {
        text: bar.icon
        color: bar.onTrack
        font.pixelSize: 15
        x: (bar.height - width) / 2
        font.family: "Font Awesome 7 Free Solid"
        anchors.verticalCenter: parent.verticalCenter
    }

    Text {
        font.weight: 700
        color: bar.onTrack
        font.pixelSize: 12
        text: bar.percent + "%"
        x: bar.width - width - bar.pad
        anchors.verticalCenter: parent.verticalCenter
    }

    // ── Layer 2: the fill, with the same icon + value drawn again in
    //    "on the fill" colors. The fill clips them, so wherever its edge
    //    cuts through the text, each side shows the right color. ──
    Rectangle {
        id: fill
        clip: true
        radius: height / 2
        color: bar.fillColor
        height: parent.height
        width: bar.height + (bar.width - bar.height) * bar.clampedLevel

        Behavior on width {
            enabled: !bar.dragging
            NumberAnimation {
                duration: 140
                easing.type: Easing.OutCubic
            }
        }
        Behavior on color {
            ColorAnimation {
                duration: 150
            }
        }

        Text {
            text: bar.icon
            color: bar.onFill
            font.pixelSize: 15
            x: (bar.height - width) / 2
            font.family: "Font Awesome 7 Free Solid"
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            font.weight: 700
            color: bar.onFill
            font.pixelSize: 12
            text: bar.percent + "%"
            x: bar.width - width - bar.pad
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    // ── Input ───────────────────────────────────────────
    MouseArea {
        id: area
        hoverEnabled: true
        anchors.fill: parent
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        onReleased: bar.dragging = false
        onCanceled: bar.dragging = false
        onPressed: m => {
            bar.dragging = true;
            bar.dragValue = bar.levelAt(m.x);
            bar.emitLevel(bar.dragValue);
        }
        onPositionChanged: m => {
            if (!bar.dragging)
                return;
            bar.dragValue = bar.levelAt(m.x);
            bar.emitLevel(bar.dragValue);
        }
        onWheel: w => {
            const step = w.angleDelta.y > 0 ? 0.05 : -0.05;
            bar.emitLevel(Math.max(0, Math.min(1, bar.level + step)));
            w.accepted = true;
        }
    }

    // Clicking the icon circle mutes / unm-utes
    MouseArea {
        width: bar.height
        height: bar.height
        onClicked: bar.iconClicked()
        cursorShape: Qt.PointingHandCursor
    }
}
