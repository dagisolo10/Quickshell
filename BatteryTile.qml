import QtQuick

// Battery tile. Accent and icon follow charge level and charging state.
DashTile {
    id: tile

    required property var shell

    property int percent: 0
    property bool charging: false
    property string status: ""

    readonly property color levelAccent: {
        if (tile.percent <= 15)
            return shell.colors.theme_bad || "#f38ba8";
        if (tile.charging || tile.percent >= 100)
            return shell.colors.theme_good || "#30d158";
        if (tile.percent <= 30)
            return shell.colors.theme_warn || "#f9e2af";
        return shell.colors.theme_accent || "#89b4fa";
    }

    function iconName() {
        if (tile.charging)
            return "battery_charging_full";
        if (tile.percent <= 10)
            return "battery_android_0";
        if (tile.percent <= 25)
            return "battery_android_1";
        if (tile.percent <= 40)
            return "battery_android_2";
        if (tile.percent <= 55)
            return "battery_android_3";
        if (tile.percent <= 70)
            return "battery_android_4";
        if (tile.percent <= 85)
            return "battery_android_5";
        if (tile.percent < 100)
            return "battery_android_6";
        return "battery_android_full";
    }

    icon: tile.iconName()
    label: "Battery"
    value: tile.percent + "%"
    hint: tile.status
    accent: tile.levelAccent

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: 4
        radius: 2
        color: shell.withAlpha(shell.colors.theme_border || "#45475a", 0.5)

        Rectangle {
            width: parent.width * tile.percent / 100
            height: parent.height
            radius: 2
            color: tile.levelAccent

            Behavior on width {
                NumberAnimation {
                    duration: 300
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}
