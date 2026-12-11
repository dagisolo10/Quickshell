import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

ColumnLayout {
    id: iosSection
    Layout.fillWidth: true
    spacing: 10

    property bool ready: false
    property string lastError: ""
    property int tick: 0
    readonly property int maxFeedHeight: 235

    // ── Logic (unchanged) ───────────────────────────────────
    function makeKey(deviceHandle, id) {
        return String(deviceHandle || "") + ":" + String(id);
    }

    function appGlyph(appName) {
        const s = (appName || "").toLowerCase();
        if (s.indexOf("message") !== -1 || s.indexOf("sms") !== -1)
            return "\uf075"; // comment
        if (s.indexOf("mail") !== -1)
            return "\uf0e0"; // envelope
        if (s.indexOf("phone") !== -1 || s.indexOf("call") !== -1)
            return "\uf095"; // phone
        if (s.indexOf("whatsapp") !== -1 || s.indexOf("telegram") !== -1 || s.indexOf("signal") !== -1)
            return "\uf1d8"; // paper-plane
        if (s.indexOf("calendar") !== -1)
            return "\uf133"; // calendar
        if (s.indexOf("music") !== -1 || s.indexOf("spotify") !== -1)
            return "\uf001"; // music
        if (s.indexOf("instagram") !== -1 || s.indexOf("photo") !== -1)
            return "\uf030"; // camera
        if (s.indexOf("reminder") !== -1 || s.indexOf("todo") !== -1)
            return "\uf0ae"; // tasks
        return "\uf0f3";     // bell
    }

    function relativeTime(ts) {
        const elapsed = Math.max(0, Date.now() - (ts || Date.now()));
        const mins = Math.floor(elapsed / 60000);
        if (mins < 1)
            return "now";
        if (mins < 60)
            return mins + "m";
        const hrs = Math.floor(mins / 60);
        if (hrs < 24)
            return hrs + "h";
        return Math.floor(hrs / 24) + "d";
    }

    function snapshotRows(filterFn) {
        const next = [];
        for (let i = 0; i < notifModel.count; i++) {
            const cur = notifModel.get(i);
            if (!filterFn || filterFn(cur)) {
                next.push({
                    key: cur.key,
                    notifId: cur.notifId,
                    deviceHandle: cur.deviceHandle,
                    appName: cur.appName,
                    title: cur.title,
                    body: cur.body,
                    ts: cur.ts
                });
            }
        }
        return next;
    }

    function handleLine(line) {
        line = (line || "").trim();
        if (!line)
            return;

        let msg = null;
        try {
            msg = JSON.parse(line);
        } catch (e) {
            return;
        }
        if (!msg || !msg.kind)
            return;

        if (msg.kind === "ready") {
            ready = true;
            lastError = "";
        } else if (msg.kind === "show") {
            const entry = {
                key: makeKey(msg.device_handle, msg.id),
                notifId: Number(msg.id),
                deviceHandle: String(msg.device_handle || ""),
                appName: String(msg.app_name || "iOS"),
                title: String(msg.title || ""),
                body: String(msg.body || ""),
                ts: Date.now()
            };

            const rest = snapshotRows(cur => cur.key !== entry.key).slice(0, 29);
            notifList.sync([entry].concat(rest), row => row.key);
        } else if (msg.kind === "dismiss") {
            const targetId = Number(msg.id);
            notifList.sync(snapshotRows(cur => cur.notifId !== targetId), row => row.key);
        } else if (msg.kind === "error") {
            ready = false;
            lastError = msg.message || "listener error";
        }
    }

    function preview() {
        handleLine(JSON.stringify({
            kind: "show",
            device_handle: "preview",
            app_name: "Messages",
            id: Date.now() % 100000,
            title: "iPhone Connected",
            body: "ANCS notifications are live and ready."
        }));
    }

    function removeByKey(key) {
        notifList.sync(snapshotRows(cur => cur.key !== key), row => row.key);
    }

    function dismissRow(row) {
        removeByKey(row.key);
        if (!row.deviceHandle || row.deviceHandle === "preview")
            return;
        actionProc.exec(["gdbus", "call", "--system", "--dest", "ancs4linux.Observer", "--object-path", "/", "--method", "ancs4linux.Observer.InvokeDeviceAction", row.deviceHandle, String(row.notifId), "false"]);
    }

    // sweeps the cards away one by one (local only, same as before)
    function clearAll() {
        if (notifModel.count > 0)
            clearTimer.start();
    }

    ListModel {
        id: notifModel
    }

    Timer {
        interval: 30000
        running: notifModel.count > 0
        repeat: true
        onTriggered: iosSection.tick += 1
    }

    Timer {
        id: clearTimer
        interval: 60
        repeat: true
        onTriggered: {
            const rows = iosSection.snapshotRows();
            if (rows.length === 0) {
                stop();
                return;
            }
            rows.shift();
            notifList.sync(rows, row => row.key);
        }
    }

    Process {
        id: listener
        command: ["/usr/bin/python3", "/home/ayakashi/.config/quickshell/ios-notifications.py"]
        running: true

        stdout: SplitParser {
            onRead: line => iosSection.handleLine(line)
        }

        onExited: {
            iosSection.ready = false;
            retryTimer.restart();
        }
    }

    Timer {
        id: retryTimer
        interval: 10000
        onTriggered: listener.running = true
    }

    Process {
        id: actionProc
        running: false
    }

    // ── Header ──────────────────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        // live orb: solid dot, plus a ripple that fades outward while connected
        Item {
            Layout.preferredWidth: 18
            Layout.preferredHeight: 18

            Rectangle {
                id: ripple
                width: 8
                height: 8
                radius: 4
                anchors.centerIn: parent
                color: "transparent"
                border.width: 1
                border.color: theme.accent
                visible: iosSection.ready

                ParallelAnimation {
                    running: iosSection.ready
                    loops: Animation.Infinite

                    NumberAnimation {
                        target: ripple
                        property: "scale"
                        from: 1
                        to: 2.4
                        duration: 2400
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: ripple
                        property: "opacity"
                        from: 0.75
                        to: 0
                        duration: 2400
                        easing.type: Easing.OutCubic
                    }
                }
            }

            Rectangle {
                width: 8
                height: 8
                radius: 4
                anchors.centerIn: parent
                color: iosSection.ready ? theme.accent : theme.withAlpha(theme.fg, 0.35)

                Behavior on color {
                    ColorAnimation {
                        duration: 200
                    }
                }

                SequentialAnimation on opacity {
                    running: !iosSection.ready
                    loops: Animation.Infinite
                    NumberAnimation {
                        to: 0.3
                        duration: 700
                    }
                    NumberAnimation {
                        to: 1
                        duration: 700
                    }
                }
            }
        }

        RowLayout {
            spacing: 6

            Text {
                text: "iPhone"
                color: theme.fg
                font.weight: 600
                font.pixelSize: 12
                Layout.alignment: Qt.AlignBaseline
            }

            Text {
                font.pixelSize: 10
                font.family: "SF Mono"
                color: theme.withAlpha(theme.fg, 0.5)
                Layout.alignment: Qt.AlignBaseline
                text: !iosSection.ready ? "Connecting…" : notifModel.count === 0 ? "Connected" : notifModel.count + (notifModel.count === 1 ? " notification" : " notifications")
            }
        }

        Item {
            Layout.fillWidth: true
        }

        IconButton {
            visible: notifModel.count > 0
            glyph: "\uf1f8"
            fg: theme.fg
            onClicked: iosSection.clearAll()
        }
    }

    // ── Empty / status card ─────────────────────────────────
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 64
        radius: 18
        visible: notifModel.count === 0
        color: theme.withAlpha(theme.fg, 0.05)
        border.width: 1
        border.color: theme.withAlpha(theme.fg, 0.05)

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 12

            Rectangle {
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
                radius: 12
                color: theme.withAlpha(theme.accent, 0.14)

                Text {
                    anchors.centerIn: parent
                    visible: iosSection.ready
                    text: "\uf1f6"
                    font.pixelSize: 14
                    color: theme.accent
                    font.family: "Font Awesome 7 Free Solid"
                }

                Spinner {
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    running: !iosSection.ready
                    color: theme.accent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    text: iosSection.ready ? "All caught up" : "Waiting for ancs4linux…"
                    font.pixelSize: 12
                    font.weight: 700
                    color: theme.fg
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: iosSection.ready ? "Notifications from your iPhone land here" : (iosSection.lastError !== "" ? iosSection.lastError : "Connecting to your iPhone")
                    font.pixelSize: 10
                    font.family: "SF Mono"
                    color: theme.withAlpha(theme.fg, 0.5)
                    elide: Text.ElideRight
                }
            }

            Rectangle {
                visible: false // todo: dev
                radius: 12
                implicitHeight: 24
                scale: testMouse.pressed ? 0.94 : 1
                implicitWidth: testLabel.implicitWidth + 18
                color: theme.withAlpha(theme.accent, testMouse.containsMouse ? 0.3 : 0.16)

                Behavior on color {
                    ColorAnimation {
                        duration: 120
                    }
                }
                Behavior on scale {
                    NumberAnimation {
                        duration: 100
                    }
                }

                Text {
                    id: testLabel
                    font.weight: 600
                    text: "Send test"
                    font.pixelSize: 10
                    color: theme.accent
                    font.family: "SF Mono"
                    anchors.centerIn: parent
                }

                MouseArea {
                    id: testMouse
                    hoverEnabled: true
                    anchors.fill: parent
                    onClicked: iosSection.preview()
                    cursorShape: Qt.PointingHandCursor
                }
            }
        }
    }

    // ── Feed ────────────────────────────────────────────────
    Item {
        Layout.fillWidth: true
        visible: notifModel.count > 0
        Layout.preferredHeight: Math.min(iosSection.maxFeedHeight, notifList.contentHeight)

        Behavior on Layout.preferredHeight {
            NumberAnimation {
                duration: 200
                easing.type: Easing.OutCubic
            }
        }

        AnimatedList {
            id: notifList
            anchors.fill: parent
            model: notifModel

            delegate: Item {
                id: notifItem
                required property real ts
                required property string key
                required property int notifId
                required property string title
                required property string body
                required property string appName
                required property string deviceHandle

                property bool expanded: false
                // 1 = just arrived, fades to 0 over ten minutes
                readonly property real freshness: {
                    void iosSection.tick;
                    return Math.max(0, 1 - (Date.now() - notifItem.ts) / 600000);
                }
                readonly property bool expandable: bodyText.truncated || expanded

                width: notifList.width
                height: card.height

                // brand-new notifications get a one-off light sweep
                Component.onCompleted: {
                    if (Date.now() - ts < 3000)
                        shimmerAnim.start();
                }

                // trash icon revealed behind the card while swiping
                Item {
                    anchors.fill: parent
                    opacity: Math.min(1, Math.abs(card.x) / 70)

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        x: card.x > 0 ? 20 : parent.width - width - 20
                        text: "\uf1f8"
                        font.pixelSize: 14
                        color: theme.withAlpha(theme.fg, 0.7)
                        font.family: "Font Awesome 7 Free Solid"
                    }
                }

                Rectangle {
                    id: card
                    width: parent.width
                    height: content.implicitHeight + 24
                    radius: 18
                    clip: true
                    opacity: 1 - Math.min(1, Math.abs(card.x) / (width * 0.9))
                    color: theme.withAlpha(theme.fg, cardHover.hovered ? 0.09 : 0.05)
                    border.width: 1
                    border.color: theme.withAlpha(theme.fg, 0.05)

                    Behavior on color {
                        ColorAnimation {
                            duration: 140
                        }
                    }
                    Behavior on height {
                        NumberAnimation {
                            duration: 200
                            easing.type: Easing.OutCubic
                        }
                    }

                    HoverHandler {
                        id: cardHover
                        cursorShape: notifItem.expandable ? Qt.PointingHandCursor : Qt.ArrowCursor
                    }

                    // tap to expand / collapse long text
                    TapHandler {
                        onTapped: {
                            if (notifItem.expandable)
                                notifItem.expanded = !notifItem.expanded;
                        }
                    }

                    // swipe either way to dismiss
                    DragHandler {
                        target: card
                        xAxis.enabled: true
                        yAxis.enabled: false
                        onActiveChanged: {
                            if (active)
                                return;
                            if (Math.abs(card.x) > card.width * 0.32) {
                                flyOut.to = card.x > 0 ? card.width : -card.width;
                                flyOut.start();
                            } else {
                                snapBack.start();
                            }
                        }
                    }

                    NumberAnimation {
                        id: snapBack
                        target: card
                        property: "x"
                        to: 0
                        duration: 260
                        easing.type: Easing.OutBack
                    }

                    SequentialAnimation {
                        id: flyOut
                        property real to: 0

                        NumberAnimation {
                            target: card
                            property: "x"
                            to: flyOut.to
                            duration: 160
                            easing.type: Easing.InCubic
                        }
                        ScriptAction {
                            script: iosSection.dismissRow({
                                key: notifItem.key,
                                notifId: notifItem.notifId,
                                deviceHandle: notifItem.deviceHandle
                            })
                        }
                    }

                    RowLayout {
                        id: content
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 12
                        spacing: 12

                        // avatar: the ring fades as the notification ages
                        Rectangle {
                            radius: 10
                            border.width: 1.5
                            Layout.preferredWidth: 30
                            Layout.preferredHeight: 30
                            Layout.alignment: Qt.AlignCenter
                            color: theme.withAlpha(theme.accent, 0.14)
                            border.color: theme.withAlpha(theme.accent, 0.1 + 0.6 * notifItem.freshness)

                            Text {
                                font.pixelSize: 10
                                color: theme.accent
                                anchors.centerIn: parent
                                font.family: "Font Awesome 7 Free Solid"
                                text: iosSection.appGlyph(notifItem.appName)
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            // app name · [chevron] time / close
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    font.weight: 700
                                    font.pixelSize: 9
                                    color: theme.accent
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                    font.family: "SF Mono"
                                    font.letterSpacing: 0.8
                                    text: notifItem.appName.toUpperCase()
                                }

                                Text {
                                    text: "\uf078"
                                    font.pixelSize: 8
                                    visible: notifItem.expandable
                                    color: theme.withAlpha(theme.fg, 0.4)
                                    rotation: notifItem.expanded ? 180 : 0
                                    font.family: "Font Awesome 7 Free Solid"

                                    Behavior on rotation {
                                        NumberAnimation {
                                            duration: 200
                                            easing.type: Easing.OutCubic
                                        }
                                    }
                                }

                                // time, swaps for a close button on hover
                                Item {
                                    Layout.preferredHeight: 18
                                    Layout.preferredWidth: Math.max(timeText.implicitWidth, 18)

                                    Text {
                                        id: timeText
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: {
                                            void iosSection.tick;
                                            return iosSection.relativeTime(notifItem.ts);
                                        }
                                        font.pixelSize: 9
                                        font.family: "SF Mono"
                                        color: theme.withAlpha(theme.fg, 0.45)
                                        opacity: cardHover.hovered ? 0 : 1

                                        Behavior on opacity {
                                            NumberAnimation {
                                                duration: 120
                                            }
                                        }
                                    }

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 18
                                        height: 18
                                        radius: 9
                                        opacity: cardHover.hovered ? 1 : 0
                                        scale: closeMouse.pressed ? 0.88 : 1
                                        color: theme.withAlpha(theme.fg, closeMouse.containsMouse ? 0.18 : 0.08)

                                        Behavior on opacity {
                                            NumberAnimation {
                                                duration: 120
                                            }
                                        }
                                        Behavior on scale {
                                            NumberAnimation {
                                                duration: 100
                                            }
                                        }
                                        Behavior on color {
                                            ColorAnimation {
                                                duration: 120
                                            }
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            text: "\uf00d"
                                            font.pixelSize: 8
                                            color: theme.fg
                                            font.family: "Font Awesome 7 Free Solid"
                                        }

                                        MouseArea {
                                            id: closeMouse
                                            anchors.fill: parent
                                            anchors.margins: -4
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: iosSection.dismissRow({
                                                key: notifItem.key,
                                                notifId: notifItem.notifId,
                                                deviceHandle: notifItem.deviceHandle
                                            })
                                        }
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: text !== ""
                                text: notifItem.title
                                font.pixelSize: 12
                                font.weight: 600
                                color: theme.fg
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }

                            Text {
                                id: bodyText
                                Layout.fillWidth: true
                                visible: text !== ""
                                text: notifItem.body
                                font.pixelSize: 11
                                color: theme.withAlpha(theme.fg, 0.72)
                                wrapMode: Text.WordWrap
                                maximumLineCount: notifItem.expanded ? 8 : 2
                                elide: Text.ElideRight
                            }
                        }
                    }

                    // one-off light sweep for fresh arrivals
                    Rectangle {
                        id: shimmer
                        width: 120
                        height: parent.height
                        x: -width
                        visible: shimmerAnim.running

                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop {
                                position: 0.0
                                color: theme.withAlpha(theme.accent, 0)
                            }
                            GradientStop {
                                position: 0.5
                                color: theme.withAlpha(theme.accent, 0.2)
                            }
                            GradientStop {
                                position: 1.0
                                color: theme.withAlpha(theme.accent, 0)
                            }
                        }

                        NumberAnimation {
                            id: shimmerAnim
                            target: shimmer
                            property: "x"
                            from: -120
                            to: card.width
                            duration: 1000
                            easing.type: Easing.InOutSine
                        }
                    }
                }
            }
        }

        // soft fade at the bottom while there's more to scroll
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 28
            visible: notifList.contentHeight > notifList.height + 1 && !notifList.atYEnd

            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: Qt.alpha(pill.color, 0)
                }
                GradientStop {
                    position: 1.0
                    color: pill.color
                }
            }
        }
    }
}
