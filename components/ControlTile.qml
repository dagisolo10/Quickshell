import QtQuick

Rectangle {
    id: tile

    property string icon
    property string title
    property string subtitle
    property bool on: false
    property bool openable: false

    signal clicked
    signal openClicked

    function mix(a, b, t) {
        const ca = Qt.color(a);
        const cb = Qt.color(b);
        return Qt.rgba(ca.r + (cb.r - ca.r) * t, ca.g + (cb.g - ca.g) * t, ca.b + (cb.b - ca.b) * t, 1.0);
    }

    readonly property color surface: theme.bgAlt
    readonly property color surfaceHover: mix(theme.bgAlt, theme.fg, 0.07)
    readonly property color surfaceActive: mix(theme.bgAlt, theme.accent, 0.16)

    radius: 18
    border.width: 1
    implicitWidth: 150
    implicitHeight: 94
    scale: bodyMouse.pressed ? 0.97 : 1
    color: tile.on ? surfaceActive : (hover.hovered ? surfaceHover : surface)
    border.color: tile.on ? theme.withAlpha(theme.accent, 0.42) : theme.withAlpha(theme.fg, 0.08)

    Behavior on color {
        ColorAnimation {
            duration: 220
            easing.type: Easing.OutCubic
        }
    }

    Behavior on border.color {
        ColorAnimation {
            duration: 220
            easing.type: Easing.OutCubic
        }
    }

    Behavior on scale {
        NumberAnimation {
            duration: 120
            easing.type: Easing.OutQuad
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: tile.radius
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.rgba(1, 1, 1, tile.on ? 0.07 : 0.025)
            }
            GradientStop {
                position: 0.55
                color: "transparent"
            }
            GradientStop {
                position: 1
                color: Qt.rgba(0, 0, 0, tile.on ? 0.0 : 0.05)
            }
        }
    }

    Item {
        z: 1
        anchors.margins: 14
        anchors.fill: parent

        IconButton {
            size: 13
            cornerRadius: 10
            glyph: tile.icon
            onClicked: tile.clicked()
            bg: tile.on ? theme.accent : theme.withAlpha(theme.fg, 0.07)
            fg: tile.on ? theme.bg : theme.withAlpha(theme.fg, 0.8)
        }

        Rectangle {
            width: 6
            height: 6
            radius: 3
            anchors.topMargin: 6
            anchors.top: parent.top
            anchors.right: parent.right
            color: tile.on ? theme.accent : theme.withAlpha(theme.fg, 0.18)

            Behavior on color {
                ColorAnimation {
                    duration: 220
                }
            }
        }

        Text {
            font.weight: 700
            text: tile.title
            font.pixelSize: 12
            elide: Text.ElideRight
            anchors.bottomMargin: 3
            anchors.left: parent.left
            anchors.right: parent.right
            font.family: "Font Awesome"
            anchors.bottom: subtitleText.top
            color: theme.withAlpha(theme.fg, tile.on ? 1.0 : 0.92)
        }

        Text {
            id: subtitleText
            font.weight: 600
            font.pixelSize: 10
            text: tile.subtitle
            elide: Text.ElideRight
            font.letterSpacing: -0.2
            anchors.left: parent.left
            font.family: "Font Awesome"
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            color: tile.on ? theme.accent : theme.withAlpha(theme.fg, 0.48)
        }
    }

    HoverHandler {
        id: hover
    }

    MouseArea {
        id: bodyMouse
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.openable ? tile.openClicked() : tile.clicked()
    }
}
