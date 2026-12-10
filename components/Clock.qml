import QtQuick
import QtQuick.Layouts
import Quickshell

Item {
    anchors.centerIn: parent
    implicitWidth: clockLabel.implicitWidth + 32
    implicitHeight: clockLabel.implicitHeight + 20

    visible: opacity > 0.01
    opacity: shell.active === "none" ? 1 : 0

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    MouseArea {
        hoverEnabled: true
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onEntered: shell.active = "expanded"
    }

    RowLayout {
        id: clockLabel
        spacing: 8
        anchors.centerIn: parent

        EqualizerBars {}

        Text {
            font.weight: 600
            font.pixelSize: 12
            color: theme.fgPrimary
            font.family: "Font Awesome"
            text: Qt.formatDateTime(clock.date, "hh:mm")
        }
    }

    Behavior on opacity {
        NumberAnimation {
            duration: shell.animSpeed
            easing.type: Easing.OutQuint
        }
    }
}
