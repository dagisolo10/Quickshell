import QtQuick
import QtQuick.Layouts

Rectangle {
    id: pill

    property string icon: ""
    property string label: ""
    property int fontWeight: 500
    property int maxLabelWidth: 400
    property string fontFamily: "SF Mono"
    property color textColor: shell.colors.theme_fg ? shell.colors.theme_fg : "#f5e2c5"
    property color iconColor: shell.colors.theme_accent ? shell.colors.theme_accent : "#30d158"

    implicitHeight: 30
    radius: height / 2
    implicitWidth: row.implicitWidth + 22
    border.width: 1
    border.color: shell.withAlpha(shell.colors.theme_border, 0.3)
    color: shell.colors.theme_bg ? colors.theme_bg : "#040e0d"

    RowLayout {
        id: row
        spacing: 7
        anchors.centerIn: parent

        Text {
            text: pill.icon
            font.pixelSize: 12
            color: pill.iconColor
            visible: pill.icon !== ""
            font.family: "Material Symbols Rounded"
        }

        Text {
            text: pill.label
            font.pixelSize: 12
            color: pill.textColor
            elide: Text.ElideRight
            font.family: fontFamily
            font.weight: fontWeight
            visible: pill.label !== ""
            Layout.maximumWidth: pill.maxLabelWidth
        }
    }
}
