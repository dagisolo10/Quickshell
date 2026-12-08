import QtQuick
import QtQuick.Layouts

// Bluetooth settings: adapter toggle and paired device list.
ColumnLayout {
    id: root

    required property var shell

    property bool adapterOn: false
    property string devicesText: ""

    signal toggleRequested
    signal deviceToggled(string mac, bool connected)

    spacing: 6

    function parseBtDevices(text) {
        const lines = (text || "").trim().split(/\n/).filter(l => l.trim() !== "");
        return lines.map(line => {
            const parts = line.split("\t");
            return {
                mac: parts[0] || "",
                name: parts[1] || parts[0] || "Device",
                connected: parts[2] === "yes"
            };
        }).filter(d => d.mac !== "").slice(0, 8);
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Text {
            Layout.fillWidth: true
            text: root.adapterOn ? "Bluetooth is on" : "Bluetooth is off"
            font.pixelSize: 10
            color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.9)
        }

        Rectangle {
            Layout.preferredWidth: 58
            Layout.preferredHeight: 24
            radius: 12
            color: root.adapterOn ? (shell.colors.theme_accent || "#89b4fa") : shell.withAlpha(shell.colors.theme_border || "#45475a", 0.6)

            Text {
                anchors.centerIn: parent
                text: root.adapterOn ? "On" : "Off"
                font.pixelSize: 9
                font.weight: 700
                color: root.adapterOn ? (shell.colors.theme_bg || "#1e1e2e") : (shell.colors.theme_fg || "#cdd6f4")
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleRequested()
            }
        }
    }

    Repeater {
        model: root.parseBtDevices(root.devicesText)

        delegate: Rectangle {
            required property var modelData

            Layout.fillWidth: true
            implicitHeight: 36
            radius: 10
            color: modelData.connected ? shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.14) : (btHover.hovered ? shell.withAlpha(shell.colors.theme_fg || "#cdd6f4", 0.06) : "transparent")
            border.width: modelData.connected ? 1 : 0
            border.color: shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.35)

            HoverHandler {
                id: btHover
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    text: modelData.connected ? "bluetooth_connected" : "bluetooth"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    color: modelData.connected ? (shell.colors.theme_accent || "#89b4fa") : (shell.colors.theme_fg_muted || "#9aa1b7")
                }

                Text {
                    Layout.fillWidth: true
                    text: modelData.name
                    font.pixelSize: 10
                    color: shell.colors.theme_fg || "#cdd6f4"
                    elide: Text.ElideRight
                }

                Text {
                    text: modelData.connected ? "Connected" : "Paired"
                    font.pixelSize: 9
                    color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.8)
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.deviceToggled(modelData.mac, modelData.connected)
            }
        }
    }

    Text {
        visible: root.parseBtDevices(root.devicesText).length === 0
        text: root.adapterOn ? "No paired devices" : "Bluetooth is off"
        font.pixelSize: 10
        color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.7)
    }
}
