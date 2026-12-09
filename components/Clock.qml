// Clock.qml
import QtQuick
import Quickshell

Item {
    anchors.centerIn: parent
    implicitWidth: label.implicitWidth + 48
    implicitHeight: label.implicitHeight + 20

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    MouseArea {
        hoverEnabled: true
        anchors.fill: parent
        onClicked: {
            if (shell.active === "controlCenter") {
                themeSwitcher.focusSearch();
            } else if (shell.active === "none") {
                shell.active = "controlCenter";
            }
        }
    }

    Text {
        id: label
        color: theme.fg
        font.weight: 600
        font.pixelSize: 12
        elide: Text.ElideRight
        visible: opacity > 0.01
        anchors.centerIn: parent
        font.family: 'Font Awesome'
        opacity: shell.active === "none" ? 1 : 0
        text: Qt.formatDateTime(clock.date, "hh:mm:ss")

        Behavior on opacity {
            NumberAnimation {
                duration: shell.animSpeed
                easing.type: Easing.OutQuint
            }
        }
    }
}
