import QtQuick

Rectangle {
    id: btn
    property int size: 11
    property string glyph: ""
    property int padding: 16
    property color fg: "white"
    property bool spinning: false
    property int cornerRadius: height / 2
    property color bg: theme.withAlpha(btn.fg, 0.125)

    signal clicked

    // Blend the button's own colors instead of tinting with `fg` alone, so a
    // custom bg (accent chip, transparent header button, …) keeps its hue.
    function mix(a, b, t) {
        const ca = Qt.color(a);
        const cb = Qt.color(b);
        return Qt.rgba(ca.r + (cb.r - ca.r) * t, ca.g + (cb.g - ca.g) * t, ca.b + (cb.b - ca.b) * t, ca.a + (cb.a - ca.a) * t);
    }

    readonly property bool hasSurface: Qt.color(btn.bg).a > 0.02
    readonly property color hoverColor: btn.hasSurface ? btn.mix(btn.bg, btn.fg, 0.16) : theme.withAlpha(btn.fg, 0.14)
    readonly property color pressedColor: btn.hasSurface ? btn.mix(btn.bg, btn.fg, 0.26) : theme.withAlpha(btn.fg, 0.22)

    radius: btn.cornerRadius
    width: btn.size + btn.padding
    height: btn.size + btn.padding
    scale: btnMouse.pressed ? 0.88 : 1
    color: btnMouse.pressed ? btn.pressedColor : btnMouse.containsMouse ? btn.hoverColor : btn.bg

    Behavior on color {
        ColorAnimation {
            duration: 120
        }
    }

    Behavior on scale {
        NumberAnimation {
            duration: 100
            easing.type: Easing.OutQuad
        }
    }

    Text {
        id: btnGlyph
        color: btn.fg
        text: btn.glyph
        font.pixelSize: btn.size
        anchors.centerIn: parent
        font.family: "Font Awesome 7 Free Solid"
    }

    RotationAnimator {
        from: 0
        to: 360
        duration: 800
        target: btnGlyph
        running: btn.spinning
        loops: Animation.Infinite
        onRunningChanged: if (!running) {
            btnGlyph.rotation = 0;
        }
    }

    MouseArea {
        id: btnMouse
        hoverEnabled: true
        anchors.fill: parent
        onClicked: btn.clicked()
        cursorShape: Qt.PointingHandCursor
    }
}
