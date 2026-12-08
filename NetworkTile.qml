import QtQuick

// Network tile. Value is supplied by the parent (active connection or state).
DashTile {
    id: tile

    required property var shell

    property bool wifiOn: false
    property bool connected: false

    icon: tile.wifiOn ? (tile.connected ? "wifi" : "wifi_find") : "wifi_off"
    label: "Network"
    accent: tile.connected ? (shell.colors.theme_good || "#30d158") : (shell.colors.theme_fg_muted || "#9aa1b7")
    on: tile.wifiOn && tile.connected
    showDot: true

    Text {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: tile.wifiOn ? "Wi-Fi enabled" : "Wi-Fi disabled"
        font.pixelSize: 9
        color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.6)
    }
}
