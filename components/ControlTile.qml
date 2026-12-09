import QtQuick
import QtQuick.Layouts

Rectangle {
    id: tile

    property string icon
    property string title
    property string subtitle
    property bool on: false

    property var iconToggle: null
    property var openAction: null

    radius: 16
    implicitHeight: 48
    color: tile.on ? theme.accent : theme.withAlpha(theme.fg, 0.06)

    Behavior on color {
        ColorAnimation {
            duration: 180
        }
    }

    RowLayout {
        anchors {
            fill: parent
            topMargin: 8
            leftMargin: 12
            rightMargin: 12
            bottomMargin: 8
        }
        spacing: 10

        IconButton {
            glyph: tile.icon
            fg: tile.on ? theme.bg : theme.fg
            onClicked: {
                if (typeof tile.iconToggle === "function")
                    tile.iconToggle();
            }
        }

        ColumnLayout {
            spacing: 0
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (typeof openAction === "function") {
                        openAction();
                    }
                }
            }

            Text {
                text: tile.title
                font.weight: 700
                font.pixelSize: 12
                Layout.fillWidth: true
                elide: Text.ElideRight
                color: tile.on ? theme.bg : theme.fg
            }

            Text {
                font.weight: 600
                font.pixelSize: 10
                text: tile.subtitle
                elide: Text.ElideRight
                Layout.fillWidth: true
                font.letterSpacing: -0.4
                color: tile.on ? theme.withAlpha(theme.bg, 0.75) : theme.withAlpha(theme.fg, 0.55)
            }
        }
    }
}
