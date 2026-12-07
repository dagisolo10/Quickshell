import QtQuick
import QtQuick.Layouts

Rectangle {
    id: tile

    property string icon: ""
    property string label: ""
    property string value: ""
    property string hint: ""
    property color accent: shell.colors.theme_accent ? shell.colors.theme_accent : "#89b4fa"
    property bool on: true
    property bool showDot: false

    default property alias extra: extraSlot.data
    signal clicked
    signal rightClicked

    implicitHeight: 132
    implicitWidth: 150
    radius: 18
    clip: true
    color: hover.hovered ? shell.withAlpha(shell.colors.theme_bg_alt || "#353543", 0.92) : shell.withAlpha(shell.colors.theme_bg_alt || "#353543", 0.46)
    border.width: 1
    border.color: hover.hovered ? shell.withAlpha(accent, 0.55) : shell.withAlpha(shell.colors.theme_border || "#45475a", 0.3)

    scale: hover.hovered ? 1.025 : 1.0
    z: hover.hovered ? 2 : 1

    Behavior on color {
        ColorAnimation {
            duration: 160
        }
    }
    Behavior on border.color {
        ColorAnimation {
            duration: 160
        }
    }
    Behavior on scale {
        NumberAnimation {
            duration: 160
            easing.type: Easing.OutCubic
        }
    }

    HoverHandler {
        id: hover
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                tile.rightClicked();
            else
                tile.clicked();
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 13
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: tile.icon
                font.family: "Material Symbols Rounded"
                font.pixelSize: 16
                font.variableAxes: ({
                        "FILL": 1,
                        "wght": 500
                    })
                color: tile.accent
            }

            Text {
                Layout.fillWidth: true
                text: tile.label
                font.pixelSize: 10
                font.weight: 600
                color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.9)
                elide: Text.ElideRight
            }

            Rectangle {
                visible: tile.showDot
                Layout.preferredWidth: 6
                Layout.preferredHeight: 6
                radius: 3
                color: tile.on ? (shell.colors.theme_good || "#30d158") : shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.45)
            }
        }

        Text {
            Layout.fillWidth: true
            text: tile.value
            font.pixelSize: 18
            font.weight: 700
            color: shell.colors.theme_fg || "#cdd6f4"
            elide: Text.ElideRight
        }

        Text {
            Layout.fillWidth: true
            visible: text !== ""
            text: tile.hint
            font.pixelSize: 9
            color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.8)
            elide: Text.ElideRight
        }

        Item {
            id: extraSlot
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: 3
            clip: true
        }
    }
}
