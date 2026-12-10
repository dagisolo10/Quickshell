import QtQuick
import QtQuick.Layouts

Rectangle {
    id: tile

    property string icon
    property string title
    property string subtitle
    property bool on: false

    signal clicked

    function mix(a, b, t) {
        const ca = Qt.color(a);
        const cb = Qt.color(b);
        return Qt.rgba(ca.r + (cb.r - ca.r) * t, ca.g + (cb.g - ca.g) * t, ca.b + (cb.b - ca.b) * t, 1.0);
    }

    readonly property color activeSurface: mix(theme.bg, theme.accent, 0.16)
    readonly property color hoverSurface: mix(theme.bg, theme.fg, 0.04)

    radius: 16
    implicitHeight: 68
    implicitWidth: 150

    color: tile.on ? activeSurface : (hover.hovered ? hoverSurface : theme.bg)

    Behavior on color {
        ColorAnimation {
            duration: 200
            easing.type: Easing.OutCubic
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12

        Text {
            text: tile.icon
            font.family: "Font Awesome 7 Free Solid"
            font.pixelSize: 15
            Layout.alignment: Qt.AlignVCenter
            color: tile.on ? theme.accent : theme.withAlpha(theme.fg, 0.7)
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 2

            Text {
                text: tile.title
                font.family: "SF Mono"
                font.pixelSize: 12
                font.weight: 600
                Layout.fillWidth: true
                elide: Text.ElideRight
                color: tile.on ? theme.fg : theme.withAlpha(theme.fg, 0.9)
            }

            Text {
                text: tile.subtitle
                font.family: "SF Mono"
                font.pixelSize: 10
                font.letterSpacing: -0.3
                Layout.fillWidth: true
                elide: Text.ElideRight
                color: tile.on ? theme.withAlpha(theme.accent, 0.85) : theme.withAlpha(theme.fg, 0.45)
            }
        }

        Rectangle {
            width: 6
            height: 6
            radius: 3
            Layout.alignment: Qt.AlignVCenter
            color: tile.on ? theme.accent : theme.withAlpha(theme.fg, 0.18)

            Behavior on color {
                ColorAnimation {
                    duration: 200
                }
            }
        }
    }

    HoverHandler {
        id: hover
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.clicked()
    }
}
