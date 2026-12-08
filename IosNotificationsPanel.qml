import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

// Drop-down notification center for the ancs4linux feed. Opens from the bar
// dot (or ALT+N) as a top-right panel under the bar.
PanelWindow {
    id: root

    required property var shell
    required property var feed

    property bool open: false
    property real reveal: open ? 1 : 0

    Behavior on reveal {
        NumberAnimation {
            duration: root.open ? 300 : 200
            easing.type: root.open ? Easing.OutQuint : Easing.OutCubic
        }
    }

    // Used by the relative timestamps so they refresh on their own.
    property int tick: 0

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    color: "transparent"
    visible: open || reveal > 0.001
    exclusiveZone: 0

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-ios-notifications"

    mask: Region {
        item: open ? fullMask : null
    }

    Item {
        id: fullMask
        anchors.fill: parent
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.open
        onClicked: root.hide()
    }

    function show() {
        themeSwitcher.hide();
        dashboard.hide();
        open = true;
        Qt.callLater(() => panel.forceActiveFocus());
    }

    function hide() {
        open = false;
    }

    function toggle() {
        if (open)
            hide();
        else
            show();
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root.tick += 1
    }

    function relativeTime(ts) {
        const elapsed = Math.max(0, Date.now() - (ts || Date.now()));
        const minutes = Math.floor(elapsed / 60000);
        if (minutes < 1)
            return "now";
        if (minutes < 60)
            return minutes + "m";
        const hours = Math.floor(minutes / 60);
        if (hours < 24)
            return hours + "h";
        return Math.floor(hours / 24) + "d";
    }

    function appIcon(appId, appName) {
        const s = ((appId || "") + " " + (appName || "")).toLowerCase();
        if (s.indexOf("sms") !== -1 || s.indexOf("message") !== -1)
            return "chat_bubble";
        if (s.indexOf("mail") !== -1)
            return "mail";
        if (s.indexOf("phone") !== -1 || s.indexOf("call") !== -1)
            return "call";
        if (s.indexOf("calendar") !== -1)
            return "calendar_month";
        if (s.indexOf("whatsapp") !== -1 || s.indexOf("signal") !== -1)
            return "forum";
        if (s.indexOf("telegram") !== -1)
            return "send";
        if (s.indexOf("instagram") !== -1)
            return "photo_camera";
        if (s.indexOf("music") !== -1 || s.indexOf("spotify") !== -1)
            return "music_note";
        if (s.indexOf("reminder") !== -1 || s.indexOf("todo") !== -1)
            return "checklist";
        if (s.indexOf("health") !== -1)
            return "favorite";
        if (s.indexOf("bank") !== -1)
            return "account_balance";
        return "notifications";
    }

    Rectangle {
        id: panel
        anchors.right: parent.right
        anchors.rightMargin: 18
        y: 46 - 8 * (1 - root.reveal)
        width: Math.min(400, root.width - 36)
        height: Math.min(root.height - 70, body.implicitHeight + 28)
        radius: 18
        clip: true
        opacity: root.reveal
        scale: 0.97 + 0.03 * root.reveal
        transformOrigin: Item.TopRight
        color: shell.withAlpha(shell.colors.theme_bg || "#1e1e2e", 0.97)
        border.width: 1
        border.color: shell.withAlpha(shell.colors.theme_border || "#45475a", 0.4)

        focus: root.open
        Keys.onEscapePressed: root.hide()

        MouseArea {
            anchors.fill: parent
            onClicked: mouse => mouse.accepted = true
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            color: "transparent"
            border.width: 1
            border.color: shell.withAlpha(shell.colors.theme_fg || "#ffffff", 0.04)
        }

        ColumnLayout {
            id: body
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 9

                Rectangle {
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
                    radius: 10
                    color: shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.16)
                    border.width: 1
                    border.color: shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.4)

                    Text {
                        anchors.centerIn: parent
                        text: "iphone"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 17
                        font.variableAxes: ({
                                "FILL": 1,
                                "wght": 500
                            })
                        color: shell.colors.theme_accent || "#89b4fa"
                    }
                }

                ColumnLayout {
                    spacing: 0
                    Text {
                        text: "iPhone"
                        font.pixelSize: 12
                        font.weight: 700
                        color: shell.colors.theme_fg || "#cdd6f4"
                    }
                    Text {
                        text: root.feed.count === 0 ? "Notifications" : (root.feed.count + (root.feed.count === 1 ? " notification" : " notifications"))
                        font.pixelSize: 9
                        color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.8)
                    }
                }

                Item {
                    Layout.fillWidth: true
                }

                Rectangle {
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    radius: 13
                    color: closeHover.hovered ? shell.withAlpha(shell.colors.theme_fg || "#cdd6f4", 0.1) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "close"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 15
                        color: shell.colors.theme_fg_muted || "#9aa1b7"
                    }

                    HoverHandler {
                        id: closeHover
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.hide()
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: shell.withAlpha(shell.colors.theme_border || "#45475a", 0.28)
            }

            // Notification list
            Flickable {
                Layout.fillWidth: true
                implicitHeight: root.feed.count > 0 ? Math.min(430, listCol.implicitHeight) : 0
                visible: root.feed.count > 0
                contentWidth: width
                contentHeight: listCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick

                Behavior on implicitHeight {
                    NumberAnimation {
                        duration: 220
                        easing.type: Easing.OutCubic
                    }
                }

                Column {
                    id: listCol
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: root.feed.items

                        delegate: Rectangle {
                            id: card
                            required property var modelData

                            width: listCol.width
                            height: cardBody.implicitHeight + 24
                            radius: 13
                            color: cardHover.hovered ? shell.withAlpha(shell.colors.theme_bg_alt || "#353543", 0.72) : shell.withAlpha(shell.colors.theme_bg_alt || "#353543", 0.4)
                            border.width: 1
                            border.color: shell.withAlpha(shell.colors.theme_border || "#45475a", 0.25)

                            Behavior on color {
                                ColorAnimation {
                                    duration: 140
                                }
                            }

                            HoverHandler {
                                id: cardHover
                            }

                            ColumnLayout {
                                id: cardBody
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 11
                                spacing: 5

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 7

                                    Rectangle {
                                        Layout.preferredWidth: 22
                                        Layout.preferredHeight: 22
                                        radius: 7
                                        color: shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.14)

                                        Text {
                                            anchors.centerIn: parent
                                            text: root.appIcon(card.modelData.appId, card.modelData.appName)
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 13
                                            color: shell.colors.theme_accent || "#89b4fa"
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: card.modelData.appName
                                        font.pixelSize: 9
                                        font.weight: 600
                                        color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.9)
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: {
                                            void root.tick;
                                            return root.relativeTime(card.modelData.ts);
                                        }
                                        font.pixelSize: 8
                                        color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.6)
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: 18
                                        Layout.preferredHeight: 18
                                        radius: 9
                                        color: dismissHover.hovered ? shell.withAlpha(shell.colors.theme_fg || "#cdd6f4", 0.12) : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: "close"
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 11
                                            color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", dismissHover.hovered ? 0.95 : 0.55)
                                        }

                                        HoverHandler {
                                            id: dismissHover
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.feed.dismiss(card.modelData)
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: text !== ""
                                    text: card.modelData.title
                                    font.pixelSize: 11
                                    font.weight: 700
                                    color: shell.colors.theme_fg || "#cdd6f4"
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: text !== ""
                                    text: card.modelData.body
                                    font.pixelSize: 10
                                    color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.95)
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 8
                                    elide: Text.ElideRight
                                    lineHeight: 0.95
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.topMargin: 2
                                    spacing: 6
                                    visible: card.modelData.positive !== "" || card.modelData.negative !== ""

                                    Rectangle {
                                        visible: card.modelData.positive !== ""
                                        implicitWidth: positiveText.implicitWidth + 20
                                        implicitHeight: 22
                                        radius: 11
                                        color: positiveHover.hovered ? (shell.colors.theme_accent || "#89b4fa") : shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.16)
                                        border.width: 1
                                        border.color: shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.4)

                                        Text {
                                            id: positiveText
                                            anchors.centerIn: parent
                                            text: card.modelData.positive
                                            font.pixelSize: 9
                                            font.weight: 700
                                            color: positiveHover.hovered ? (shell.colors.theme_bg || "#1e1e2e") : (shell.colors.theme_accent || "#89b4fa")
                                        }

                                        HoverHandler {
                                            id: positiveHover
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.feed.invoke(card.modelData, true);
                                                root.feed.removeLocal(card.modelData);
                                            }
                                        }
                                    }

                                    Rectangle {
                                        visible: card.modelData.negative !== ""
                                        implicitWidth: negativeText.implicitWidth + 20
                                        implicitHeight: 22
                                        radius: 11
                                        color: negativeHover.hovered ? shell.withAlpha(shell.colors.theme_fg || "#cdd6f4", 0.14) : "transparent"
                                        border.width: 1
                                        border.color: shell.withAlpha(shell.colors.theme_border || "#45475a", 0.4)

                                        Text {
                                            id: negativeText
                                            anchors.centerIn: parent
                                            text: card.modelData.negative
                                            font.pixelSize: 9
                                            font.weight: 600
                                            color: shell.withAlpha(shell.colors.theme_fg || "#cdd6f4", 0.85)
                                        }

                                        HoverHandler {
                                            id: negativeHover
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.feed.invoke(card.modelData, false);
                                                root.feed.removeLocal(card.modelData);
                                            }
                                        }
                                    }

                                    Item {
                                        Layout.fillWidth: true
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Empty state
            Item {
                Layout.fillWidth: true
                implicitHeight: root.feed.count > 0 ? 0 : 150
                visible: root.feed.count === 0

                ColumnLayout {
                    anchors.centerIn: parent
                    width: parent.width - 30
                    spacing: 7

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "notifications_off"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 28
                        color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.55)
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "No notifications"
                        font.pixelSize: 11
                        font.weight: 600
                        color: shell.withAlpha(shell.colors.theme_fg || "#cdd6f4", 0.85)
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignHCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: "Notifications from your paired iPhone will collect here."
                        font.pixelSize: 9
                        color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.75)
                        wrapMode: Text.WordWrap
                    }

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 3
                        implicitWidth: previewText.implicitWidth + 22
                        implicitHeight: 24
                        radius: 12
                        color: previewHover.hovered ? shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.22) : shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.1)
                        border.width: 1
                        border.color: shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.35)

                        Text {
                            id: previewText
                            anchors.centerIn: parent
                            text: "Show a sample"
                            font.pixelSize: 9
                            font.weight: 600
                            color: shell.colors.theme_accent || "#89b4fa"
                        }

                        HoverHandler {
                            id: previewHover
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.feed.preview()
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.preferredWidth: 5
                    Layout.preferredHeight: 5
                    radius: 3
                    color: root.feed.ready ? (shell.colors.theme_good || "#30d158") : (root.feed.lastError !== "" ? (shell.colors.theme_bad || "#d88d91") : (shell.colors.theme_warn || "#f9e2af"))
                }

                Text {
                    Layout.fillWidth: true
                    text: root.feed.ready ? "Listening for iPhone notifications" : (root.feed.lastError !== "" ? "Listener unavailable" : "Waiting for ancs4linux…")
                    font.pixelSize: 8
                    color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.65)
                    elide: Text.ElideRight
                }

                Text {
                    visible: root.feed.count > 0
                    text: "Clear all"
                    font.pixelSize: 8
                    font.weight: 600
                    color: clearHover.hovered ? (shell.colors.theme_accent || "#89b4fa") : shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.8)

                    HoverHandler {
                        id: clearHover
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.feed.clearAll()
                    }
                }
            }
        }
    }
}
