import QtQuick

Rectangle {
    id: btn
    property string glyph: ""
    property color fg: "white"
    property bool spinning: false
    signal clicked

    width: 24
    height: 24
    radius: 12
    scale: btnMouse.pressed ? 0.88 : 1
    color: Qt.alpha(fg, btnMouse.pressed ? 0.2 : btnMouse.containsMouse ? 0.15 : 0.125)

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
        font.pixelSize: 11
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
