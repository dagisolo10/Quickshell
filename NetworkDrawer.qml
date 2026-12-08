import QtQuick
import QtQuick.Layouts

// Wi-Fi settings: radio toggle and nearby network list.
ColumnLayout {
    id: root

    required property var shell

    property bool wifiOn: false
    property string listText: ""

    signal toggleRequested
    signal connectRequested(string ssid)
    signal disconnectRequested

    spacing: 6

    function parseWifi(text) {
        const lines = (text || "").trim().split(/\n/).filter(l => l.trim() !== "");
        const out = [];
        const seen = {};
        for (const line of lines) {
            // IN-USE:SSID:SIGNAL:SECURITY
            const parts = line.split(":");
            const inUse = parts[0] === "*";
            const signal = parts.length > 2 ? parts[parts.length - 2] : "";
            const security = parts.length > 2 ? parts[parts.length - 1] : "";
            const ssid = parts.slice(1, Math.max(1, parts.length - 2)).join(":").trim();
            if (!ssid || seen[ssid])
                continue;
            seen[ssid] = true;
            out.push({
                ssid: ssid,
                signal: parseInt(signal, 10) || 0,
                security: security || "Open",
                active: inUse
            });
        }
        out.sort((a, b) => (b.active - a.active) || (b.signal - a.signal));
        return out.slice(0, 8);
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Text {
            Layout.fillWidth: true
            text: root.wifiOn ? "Wi-Fi is on" : "Wi-Fi is off"
            font.pixelSize: 10
            color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.9)
        }

        Rectangle {
            Layout.preferredWidth: 58
            Layout.preferredHeight: 24
            radius: 12
            color: root.wifiOn ? (shell.colors.theme_accent || "#89b4fa") : shell.withAlpha(shell.colors.theme_border || "#45475a", 0.6)

            Text {
                anchors.centerIn: parent
                text: root.wifiOn ? "On" : "Off"
                font.pixelSize: 9
                font.weight: 700
                color: root.wifiOn ? (shell.colors.theme_bg || "#1e1e2e") : (shell.colors.theme_fg || "#cdd6f4")
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleRequested()
            }
        }
    }

    Repeater {
        model: root.parseWifi(root.listText)

        delegate: Rectangle {
            required property var modelData

            Layout.fillWidth: true
            implicitHeight: 36
            radius: 10
            color: modelData.active ? shell.withAlpha(shell.colors.theme_good || "#30d158", 0.14) : (wifiHover.hovered ? shell.withAlpha(shell.colors.theme_fg || "#cdd6f4", 0.06) : "transparent")
            border.width: modelData.active ? 1 : 0
            border.color: shell.withAlpha(shell.colors.theme_good || "#30d158", 0.35)

            HoverHandler {
                id: wifiHover
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    text: modelData.active ? "wifi" : (modelData.security === "Open" || modelData.security === "" ? "wifi" : "wifi_lock")
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    color: modelData.active ? (shell.colors.theme_good || "#30d158") : (shell.colors.theme_fg_muted || "#9aa1b7")
                }

                Text {
                    Layout.fillWidth: true
                    text: modelData.ssid
                    font.pixelSize: 10
                    color: shell.colors.theme_fg || "#cdd6f4"
                    elide: Text.ElideRight
                }

                Text {
                    text: modelData.active ? "Connected" : (modelData.signal + "%")
                    font.pixelSize: 9
                    color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.8)
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (modelData.active)
                        root.disconnectRequested();
                    else
                        root.connectRequested(modelData.ssid);
                }
            }
        }
    }

    Text {
        visible: root.wifiOn && root.parseWifi(root.listText).length === 0
        text: "No networks found"
        font.pixelSize: 10
        color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.7)
    }
}
