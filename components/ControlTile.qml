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

        Rectangle {
            radius: width / 2
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            Layout.alignment: Qt.AlignVCenter
            color: tile.on ? theme.withAlpha(theme.bg, 0.16) : theme.withAlpha(theme.accent, 0.25)

            Text {
                id: iconText
                text: tile.icon
                font.pixelSize: 12
                anchors.centerIn: parent
                color: tile.on ? theme.bg : theme.fg
                font.family: "Font Awesome 7 Free Solid"

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (typeof iconToggle === "function") {
                            iconToggle();
                        }
                    }
                }
            }
        }

        ColumnLayout {
            spacing: 2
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
