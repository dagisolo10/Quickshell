import QtQuick

// Bluetooth tile. Value is supplied by the parent (connected device or state).
DashTile {
    id: tile

    required property var shell

    property bool adapterOn: false

    icon: "bluetooth"
    label: "Bluetooth"
    accent: tile.adapterOn ? (shell.colors.theme_accent || "#89b4fa") : (shell.colors.theme_fg_muted || "#9aa1b7")
    on: tile.adapterOn
    showDot: true

    Text {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: tile.adapterOn ? "devices connected" : "adapter off"
        font.pixelSize: 9
        color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.6)
    }
}
