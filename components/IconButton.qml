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

    radius: btn.cornerRadius
    width: btn.size + btn.padding
    height: btn.size + btn.padding
    scale: btnMouse.pressed ? 0.88 : 1
    color: btnMouse.pressed ? theme.withAlpha(btn.fg, 0.2) : btnMouse.containsMouse ? theme.withAlpha(btn.fg, 0.25) : btn.bg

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
