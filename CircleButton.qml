import QtQuick

Item {
    id: btn

    property string icon: ""
    property int size: 34
    property int iconSize: 18
    property bool accent: false
    property bool filled: true
    property bool active: true

    signal clicked

    implicitWidth: size
    implicitHeight: size
    opacity: active ? 1 : 0.3

    Behavior on opacity {
        NumberAnimation {
            duration: 140
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: Math.min(width, height) / 2
        color: btn.accent ? (shell.colors.theme_accent || "#89b4fa") : hover.hovered && btn.active ? shell.withAlpha(shell.colors.theme_fg || "#cdd6f4", 0.1) : "transparent"
        border.width: btn.accent ? 0 : 1
        border.color: shell.withAlpha(shell.colors.theme_border || "#45475a", btn.accent ? 0 : 0.5)
        scale: hover.hovered && btn.active ? 1.06 : 1.0

        Behavior on color {
            ColorAnimation {
                duration: 140
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: 140
                easing.type: Easing.OutCubic
            }
        }
    }

    Text {
        anchors.centerIn: parent
        text: btn.icon
        font.family: "Material Symbols Rounded"
        font.pixelSize: btn.iconSize
        font.variableAxes: btn.filled ? ({
                "FILL": 1,
                "wght": 600
            }) : ({
                "FILL": 0
            })
        color: btn.accent ? (shell.colors.theme_bg || "#1e1e2e") : (shell.colors.theme_fg || "#cdd6f4")
    }

    HoverHandler {
        id: hover
        enabled: btn.active
    }

    MouseArea {
        anchors.fill: parent
        enabled: btn.active
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }
}
