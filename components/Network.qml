import QtQuick
import QtQuick.Layouts

Item {
    anchors.fill: parent
    anchors.margins: 14
    visible: opacity > 0.01
    opacity: shell.active === "network" ? 1 : 0

    Behavior on opacity {
        NumberAnimation {
            duration: Math.round(shell.animSpeed * 0.6)
            easing.type: Easing.OutQuint
        }
    }

    ListModel {
        id: wifiModel
        // 1 connected (Known)
        ListElement {
            ssid: "Atlantis 5G"
            status: "connected"
            group: "Known Networks"
            signal: "Strong"
            secured: true
        }
        // 2 saved / not connected (Known)
        ListElement {
            ssid: "ASTU-Campus"
            status: "saved"
            group: "Known Networks"
            signal: "Good"
            secured: true
        }
        ListElement {
            ssid: "Home-Mesh-2G"
            status: "saved"
            group: "Known Networks"
            signal: "Fair"
            secured: true
        }
        // 2 available (Other)
        ListElement {
            ssid: "Cafe-Guest"
            status: "available"
            group: "Other Networks"
            signal: "Good"
            secured: false
        }
        ListElement {
            ssid: "FiberNet-8840"
            status: "available"
            group: "Other Networks"
            signal: "Weak"
            secured: true
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // Header row
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                width: 24
                height: 24
                radius: 12
                color: theme.withAlpha(theme.fg, 0.08)

                Text {
                    text: "\uf060"
                    color: theme.fg
                    font.pixelSize: 11
                    anchors.centerIn: parent
                    font.family: "Font Awesome 7 Free Solid"
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: shell.active = "controlCenter"
                }
            }

            Text {
                color: theme.fg
                font.weight: 600
                font.pixelSize: 14
                text: "Wi-Fi Networks"
                Layout.fillWidth: true
            }

            Text {
                text: wifiModel.count + " found"
                font.pixelSize: 11
                color: theme.withAlpha(theme.fg, 0.55)
            }
        }

        // Network list split into Known Networks and Other Networks
        ListView {
            id: wifiList
            clip: true
            spacing: 6
            model: wifiModel
            Layout.fillWidth: true
            Layout.fillHeight: true

            section.property: "group"
            section.criteria: ViewSection.FullString
            section.labelPositioning: ViewSection.InlineLabels

            section.delegate: Column {
                width: wifiList.width
                topPadding: section === "Other Networks" ? 8 : 2
                bottomPadding: 4
                spacing: 6

                // Separator line before "Other Networks"
                Rectangle {
                    visible: section === "Other Networks"
                    width: parent.width
                    height: 1
                    color: theme.withAlpha(theme.fg, 0.12)
                }

                Text {
                    text: section
                    font.pixelSize: 10
                    font.weight: 700
                    font.letterSpacing: 0.5
                    color: theme.withAlpha(theme.fg, 0.55)
                }
            }

            delegate: Rectangle {
                height: 44
                radius: 12
                width: wifiList.width
                color: model.status === "connected" ? theme.withAlpha(theme.accent, 0.22) : theme.withAlpha(theme.fg, rowMouse.containsMouse ? 0.09 : 0.05)

                Behavior on color {
                    ColorAnimation {
                        duration: 150
                    }
                }

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: 12
                        rightMargin: 12
                    }
                    spacing: 10

                    Text {
                        text: "\uf1eb"
                        font.pixelSize: 12
                        font.family: "Font Awesome 7 Free Solid"
                        color: model.status === "connected" ? theme.accent : theme.fg
                    }

                    ColumnLayout {
                        spacing: 1
                        Layout.fillWidth: true

                        Text {
                            color: theme.fg
                            text: model.ssid
                            font.pixelSize: 12
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            font.weight: model.status === "connected" ? 700 : 600
                        }

                        Text {
                            font.pixelSize: 10
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            color: model.status === "connected" ? theme.accent : theme.withAlpha(theme.fg, 0.6)
                            text: model.status === "connected" ? "Connected · " + model.signal : model.status === "saved" ? "Saved (Not connected) · " + model.signal : "Available (New) · " + model.signal
                        }
                    }

                    Text {
                        font.pixelSize: 11
                        font.family: "Font Awesome 7 Free Solid"
                        text: model.status === "connected" ? "\uf00c" : (model.secured ? "\uf023" : "")
                        color: model.status === "connected" ? theme.accent : theme.withAlpha(theme.fg, 0.5)
                    }
                }

                MouseArea {
                    id: rowMouse
                    hoverEnabled: true
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        for (var i = 0; i < wifiModel.count; ++i) {
                            var item = wifiModel.get(i);
                            if (item.ssid === model.ssid) {
                                item.status = "connected";
                                item.group = "Known Networks";
                            } else if (item.status === "connected") {
                                item.status = "saved";
                            }
                        }
                    }
                }
            }
        }
    }
}
