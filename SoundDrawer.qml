import QtQuick
import QtQuick.Layouts

// Sound settings: on/off, output device list.
ColumnLayout {
    id: root

    required property var shell

    property bool muted: false
    property string sinksText: ""
    property string defaultSinkText: ""

    signal toggleMuteRequested
    signal sinkSelected(string name)

    readonly property string defaultSink: defaultSinkText.trim()

    spacing: 6

    function parseSinks(text) {
        try {
            const arr = JSON.parse((text || "[]").trim() || "[]");
            return arr.map(s => {
                const p = s.properties || {};
                return {
                    name: s.name || "",
                    description: s.description || p["node.nick"] || p["device.description"] || s.name || "Output"
                };
            }).filter(s => s.name !== "");
        } catch (e) {
            return (text || "").trim().split(/\n/).filter(l => l).map(l => {
                const parts = l.split("\t");
                return {
                    name: parts[0] || l.trim(),
                    description: parts[1] || parts[0] || l.trim()
                };
            });
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Text {
            Layout.fillWidth: true
            text: root.muted ? "Sound is muted" : "Sound is on"
            font.pixelSize: 10
            color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.9)
        }

        Rectangle {
            Layout.preferredWidth: 58
            Layout.preferredHeight: 24
            radius: 12
            color: !root.muted ? (shell.colors.theme_accent || "#89b4fa") : shell.withAlpha(shell.colors.theme_border || "#45475a", 0.6)

            Text {
                anchors.centerIn: parent
                text: root.muted ? "Off" : "On"
                font.pixelSize: 9
                font.weight: 700
                color: !root.muted ? (shell.colors.theme_bg || "#1e1e2e") : (shell.colors.theme_fg || "#cdd6f4")
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleMuteRequested()
            }
        }
    }

    Text {
        text: "Output device"
        font.pixelSize: 10
        color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.9)
    }

    Repeater {
        model: root.parseSinks(root.sinksText)

        delegate: Rectangle {
            required property var modelData

            Layout.fillWidth: true
            implicitHeight: 36
            radius: 10
            color: (modelData.name === root.defaultSink || sinkHover.hovered) ? shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.14) : "transparent"
            border.width: modelData.name === root.defaultSink ? 1 : 0
            border.color: shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.35)

            HoverHandler {
                id: sinkHover
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    text: modelData.name === root.defaultSink ? "radio_button_checked" : "radio_button_unchecked"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    color: modelData.name === root.defaultSink ? (shell.colors.theme_accent || "#89b4fa") : (shell.colors.theme_fg_muted || "#9aa1b7")
                }

                Text {
                    Layout.fillWidth: true
                    text: modelData.description
                    font.pixelSize: 10
                    color: shell.colors.theme_fg || "#cdd6f4"
                    elide: Text.ElideRight
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.sinkSelected(modelData.name)
            }
        }
    }

    Text {
        visible: root.parseSinks(root.sinksText).length === 0
        text: "No outputs found"
        font.pixelSize: 10
        color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.7)
    }
}
