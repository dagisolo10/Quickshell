import QtQuick
import QtQuick.Layouts

Rectangle {
    id: powerBtn

    required property bool active
    required property string icon
    required property string label

    property int size: 24

    readonly property color bgCol: shell.colors.theme_bg
    readonly property color fgCol: shell.colors.theme_fg
    readonly property color accentCol: shell.colors.theme_accent
    readonly property color surfaceCol: shell.colors.theme_bg_alt

    radius: 6
    width: implicitWidth
    height: implicitHeight
    implicitWidth: col.implicitWidth + 32
    implicitHeight: col.implicitHeight + 14

    color: powerBtn.active ? powerBtn.accentCol : (mouseArea.containsMouse ? shell.withAlpha(powerBtn.surfaceCol, 1) : shell.withAlpha(powerBtn.surfaceCol, 0.4))

    Behavior on radius {
        NumberAnimation {
            duration: 350
            easing.type: Easing.OutQuint
        }
    }

    Behavior on color {
        ColorAnimation {
            duration: 350
            easing.type: Easing.OutQuint
        }
    }

    RowLayout {
        id: col
        spacing: 12
        anchors.centerIn: parent

        Text {
            text: powerBtn.icon
            font.pixelSize: 10
            font.weight: Font.Black
            font.family: "Font Awesome 7 Free Solid"
            color: powerBtn.active ? powerBtn.bgCol : powerBtn.fgCol

            Behavior on color {
                ColorAnimation {
                    duration: 300
                    easing.type: Easing.OutQuint
                }
            }
        }

        Text {
            text: powerBtn.label
            font.pixelSize: 10
            font.weight: 600
            color: powerBtn.active ? powerBtn.bgCol : shell.withAlpha(powerBtn.fgCol, mouseArea.containsMouse ? 1.0 : 0.75)

            Behavior on color {
                ColorAnimation {
                    duration: 300
                    easing.type: Easing.OutQuint
                }
            }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: shell.active = powerBtn.label.toLowerCase().replace(/\s+/g, "")
    }
}
