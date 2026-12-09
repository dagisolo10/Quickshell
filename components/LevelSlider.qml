import QtQuick

Rectangle {
    id: bar

    property string icon
    property real level: 0.5

    height: 32
    clip: true
    radius: height / 2
    color: theme.withAlpha(theme.fg, 0.06)

    Rectangle {
        height: bar.height
        radius: bar.radius
        color: theme.accent
        width: bar.width * Math.max(0, Math.min(1, bar.level))
    }

    Item {
        x: 4
        width: 24
        height: parent.height

        Text {
            text: bar.icon
            font.pixelSize: 12
            anchors.centerIn: parent
            color: theme.withAlpha(theme.bg, 0.85)
            font.family: "Font Awesome 7 Free Solid"
        }
    }
}
