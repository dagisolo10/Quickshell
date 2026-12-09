import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell.Io

Item {
    id: root

    anchors.fill: parent
    anchors.margins: 14
    visible: opacity > 0.01
    opacity: shell.active === "network" ? 1 : 0

    // ── State ───────────────────────────────────────────────
    property string pendingSsid: ""   // currently connecting
    property string failedSsid: ""    // last attempt failed (briefly)
    property string successSsid: ""   // last attempt succeeded (briefly)
    property string promptSsid: ""    // row with the password field open
    property string typedPassword: "" // survives delegate recreation on refresh
    property bool debugRows: false // set true to print the raw flags on each row
    property string forgetArmedSsid: "" // row waiting for "Forget?" confirmation

    readonly property bool wifiOn: (wifiRadio.value || "").trim() === "enabled"
    property bool scanning: false

    readonly property var parsedNetworks: wifiOn ? shell.parseWifi(wifiList.value, knownWifi.value) : []
    readonly property int networkCount: {
        let c = 0;
        for (const n of parsedNetworks)
            if (n.inRange)
                c++;
        return c;
    }

    readonly property real minListHeight: 72   // enough for the "Scanning / Wi-Fi is off" state
    readonly property real maxListHeight: 400 // taller than this and the list scrolls
    readonly property real preferredWidth: Math.min(440, shell.width * 0.3)
    readonly property real preferredHeight: {
        const list = Math.max(minListHeight, Math.min(maxListHeight, availableWifiList.contentHeight));
        return 28 + headerRow.implicitHeight + content.spacing + list;  // 28 = the 14px margins top and bottom
    }

    // Flat list the ListView shows: group headers and networks, in display order.
    ListModel {
        id: netModel
    }

    onParsedNetworksChanged: syncModel()
    Component.onCompleted: syncModel()

    function buildRows(nets) {
        const order = ["Known Networks", "Other Networks", "Out of Range"];
        const rows = [];
        for (const g of order) {
            const items = nets.filter(n => n.group === g);
            if (items.length === 0)
                continue;
            rows.push({
                key: "hdr:" + g,
                kind: "header",
                label: g,
                ssid: "",
                connected: false,
                security: "",
                secured: false,
                strength: 0,
                known: false,
                inRange: true,
                group: g
            });
            for (const n of items) {
                rows.push({
                    key: "net:" + n.ssid,
                    kind: "net",
                    label: "",
                    ssid: n.ssid,
                    connected: n.connected,
                    security: n.security,
                    secured: n.secured,
                    strength: n.signal,
                    known: n.known,
                    inRange: n.inRange,
                    group: n.group
                });
            }
        }
        return rows;
    }

    // Brings netModel in line with the newest scan using remove / move / insert
    // (never a full reset), which is what lets the ListView animate the changes.
    function syncModel() {
        const rows = buildRows(root.parsedNetworks);
        const wanted = {};
        for (const r of rows)
            wanted[r.key] = true;

        // 1. things that disappeared
        for (let i = netModel.count - 1; i >= 0; i--) {
            if (!wanted[netModel.get(i).key])
                netModel.remove(i);
        }

        // 2. walk the target order: keep, move into place, or insert
        for (let i = 0; i < rows.length; i++) {
            const r = rows[i];
            if (i < netModel.count && netModel.get(i).key === r.key) {
                updateRow(i, r);
                continue;
            }
            let from = -1;
            for (let k = i + 1; k < netModel.count; k++) {
                if (netModel.get(k).key === r.key) {
                    from = k;
                    break;
                }
            }
            if (from >= 0) {
                netModel.move(from, i, 1);
                updateRow(i, r);
            } else {
                netModel.insert(i, r);
            }
        }
    }

    function updateRow(i, r) {
        const cur = netModel.get(i);
        for (const k in r) {
            if (cur[k] !== r[k])
                netModel.setProperty(i, k, r[k]);
        }
    }

    Behavior on opacity {
        NumberAnimation {
            duration: Math.round(shell.animSpeed * 0.6)
            easing.type: Easing.OutQuint
        }
    }

    // ── Actions ─────────────────────────────────────────────
    function connectWifi(ssid, password) {
        root.failedSsid = "";
        root.successSsid = "";
        root.promptSsid = "";
        root.pendingSsid = ssid;

        let cmd = ["nmcli", "-w", "20", "device", "wifi", "connect", ssid];
        if (password && password.length > 0) {
            // A failed earlier attempt leaves a profile with no key, which makes
            // later attempts fail too. Drop it, then connect with the new password.
            // ssid/password are passed as $1/$2, never spliced into the script.
            cmd = ["sh", "-c", 'nmcli connection delete id "$1" >/dev/null 2>&1; exec nmcli -w 20 device wifi connect "$1" password "$2"', "sh", ssid, password];
        }

        wifiConnectProc.running = false;
        wifiConnectProc.command = cmd;
        wifiConnectProc.running = true;
        wifiActionTimer.restart();
    }

    function disconnectWifi() {
        wifiDisconnectProc.running = false;
        wifiDisconnectProc.command = ["sh", "-c", "dev=$(nmcli -t -f DEVICE,TYPE,STATE device status | awk -F: '$2==\"wifi\" && $3==\"connected\"{print $1; exit}'); [ -n \"$dev\" ] && nmcli device disconnect \"$dev\""];
        wifiDisconnectProc.running = true;
        wifiActionTimer.restart();
    }

    function forgetWifi(ssid) {
        root.forgetArmedSsid = "";
        if (root.promptSsid === ssid)
            root.promptSsid = "";
        wifiForgetProc.running = false;
        // ssid is passed as a plain argument (no shell), so odd characters are safe
        wifiForgetProc.command = ["nmcli", "connection", "delete", "id", ssid];
        wifiForgetProc.running = true;
    }

    function reScan() {
        if (root.scanning || !root.wifiOn)
            return;
        root.scanning = true;
        wifiReScanProc.command = ["nmcli", "device", "wifi", "rescan"];
        wifiReScanProc.running = true;
        // scans take a few seconds; refresh the list once results have landed
        reScanSettle.restart();
    }

    function toggleWifi() {
        wifiToggleProc.running = false;
        wifiToggleProc.command = ["nmcli", "radio", "wifi", root.wifiOn ? "off" : "on"];
        wifiToggleProc.running = true;
    }

    // ── Processes / timers ──────────────────────────────────
    Process {
        id: wifiConnectProc
        running: false
        onExited: (exitCode, exitStatus) => {
            // A high code means we killed it ourselves (user picked another
            // network mid-connect). Ignore so we don't clobber the new attempt.
            if (exitCode > 128)
                return;

            const ssid = root.pendingSsid;
            root.pendingSsid = "";
            if (exitCode === 0)
                root.successSsid = ssid;
            else
                root.failedSsid = ssid;
            resultTimer.restart();
            wifiActionTimer.restart();
        }
    }

    Process {
        id: wifiDisconnectProc
        running: false
        onExited: wifiActionTimer.restart()
    }

    Process {
        id: wifiForgetProc
        running: false
        onExited: wifiActionTimer.restart()
    }

    // Disarms the "Forget?" confirmation if you don't follow through
    Timer {
        id: forgetArmTimer
        interval: 3000
        onTriggered: root.forgetArmedSsid = ""
    }

    Process {
        id: wifiReScanProc
        running: false
    }

    Timer {
        id: reScanSettle
        interval: 3000
        onTriggered: {
            root.scanning = false;
            wifiActionTimer.restart();
        }
    }

    Process {
        id: wifiToggleProc
        running: false
        onExited: {
            wifiActionTimer.restart();
            wifiKickTimer.restart();
        }
    }

    // After turning Wi-Fi on, give the radio a moment, then scan
    Timer {
        id: wifiKickTimer
        interval: 1500
        onTriggered: if (root.wifiOn)
            root.reScan()
    }

    // Fresh scan every time the page opens
    Connections {
        target: shell
        function onActiveChanged() {
            if (shell.active === "network") {
                root.promptSsid = "";
                root.forgetArmedSsid = "";
                knownWifi.refresh();
                root.reScan();
            }
        }
    }

    // Esc goes back to the Control Center (when the password box isn't open)
    Shortcut {
        sequence: "Escape"
        enabled: shell.active === "network" && root.promptSsid === ""
        onActivated: shell.active = "controlCenter"
    }

    Timer {
        id: wifiActionTimer
        interval: 300
        onTriggered: {
            net.refresh();
            wifiList.refresh();
            knownWifi.refresh();
            wifiRadio.refresh();
        }
    }

    // Clears the success / fail flash
    Timer {
        id: resultTimer
        interval: 2400
        onTriggered: {
            root.failedSsid = "";
            root.successSsid = "";
        }
    }

    // ── Small reusable pieces ───────────────────────────────

    // ── Layout ──────────────────────────────────────────────
    ColumnLayout {
        id: content            // <- add

        anchors.fill: parent
        spacing: 10

        // * Header row
        RowLayout {
            id: headerRow      // <- add

            Layout.fillWidth: true
            spacing: 8

            IconButton {
                glyph: "\uf060"
                fg: theme.fg
                onClicked: shell.active = "controlCenter"
            }

            Text {
                color: theme.fg
                font.weight: 600
                font.pixelSize: 14
                text: "Wi-Fi Networks"
                Layout.fillWidth: true
            }

            Text {
                visible: root.wifiOn
                font.pixelSize: 11
                color: theme.withAlpha(theme.fg, 0.55)
                text: root.scanning ? "Scanning…" : root.networkCount + " found"
            }

            IconButton {
                visible: root.wifiOn
                glyph: "\uf021"
                fg: theme.fg
                spinning: root.scanning
                onClicked: root.reScan()
            }

            // Wi-Fi on/off switch
            Rectangle {
                width: 34
                height: 18
                radius: 9
                color: root.wifiOn ? theme.accent : theme.withAlpha(theme.fg, 0.15)

                Behavior on color {
                    ColorAnimation {
                        duration: 150
                    }
                }

                Rectangle {
                    width: 12
                    height: 12
                    radius: 6
                    anchors.verticalCenter: parent.verticalCenter
                    x: root.wifiOn ? parent.width - width - 3 : 3
                    color: root.wifiOn ? theme.bg : theme.withAlpha(theme.fg, 0.7)

                    Behavior on x {
                        NumberAnimation {
                            duration: 160
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleWifi()
                }
            }
        }

        // * Network list split into Known Networks and Other Networks
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ListView {
                id: availableWifiList
                anchors.fill: parent
                model: netModel

                clip: true
                spacing: 6
                boundsBehavior: Flickable.StopAtBounds

                // Rows slide in, slide out, and the rest shift to fill the gap
                add: Transition {
                    ParallelAnimation {
                        NumberAnimation {
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: 220
                        }
                        NumberAnimation {
                            property: "x"
                            from: 30
                            to: 0
                            duration: 280
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                remove: Transition {
                    ParallelAnimation {
                        NumberAnimation {
                            property: "opacity"
                            to: 0
                            duration: 180
                        }
                        NumberAnimation {
                            property: "x"
                            to: -30
                            duration: 220
                            easing.type: Easing.InCubic
                        }
                    }
                }

                displaced: Transition {
                    NumberAnimation {
                        properties: "x,y"
                        duration: 280
                        easing.type: Easing.OutCubic
                    }
                }

                move: Transition {
                    NumberAnimation {
                        properties: "x,y"
                        duration: 280
                        easing.type: Easing.OutCubic
                    }
                }

                delegate: Item {
                    id: wrapper
                    width: availableWifiList.width
                    height: model.kind === "header" ? headerBox.height : rowItem.height

                    // Group header: separator line (except for the first group) + label
                    Column {
                        id: headerBox
                        visible: model.kind === "header"
                        width: parent.width
                        spacing: 6
                        topPadding: index === 0 ? 2 : 8
                        bottomPadding: 2

                        Rectangle {
                            height: 1
                            width: parent.width
                            visible: index !== 0
                            color: theme.withAlpha(theme.fg, 0.12)
                        }

                        Text {
                            text: model.label
                            font.weight: 700
                            font.pixelSize: 10
                            font.letterSpacing: 0.5
                            color: theme.withAlpha(theme.fg, 0.55)
                        }
                    }

                    Rectangle {
                        id: rowItem
                        visible: model.kind === "net"

                        readonly property bool isConnecting: model.kind === "net" && root.pendingSsid === model.ssid
                        readonly property bool isFailed: model.kind === "net" && root.failedSsid === model.ssid
                        readonly property bool isSuccess: model.kind === "net" && root.successSsid === model.ssid
                        readonly property bool isKnown: model.known === true || model.connected === true || model.group === "Known Networks"
                        readonly property bool needsPassword: model.secured && !isKnown
                        readonly property bool expanded: model.kind === "net" && root.promptSsid === model.ssid

                        function submitPassword() {
                            if (pwInput.text.length === 0)
                                return;
                            const pw = pwInput.text;
                            root.typedPassword = "";
                            root.connectWifi(model.ssid, pw);
                        }

                        onIsFailedChanged: if (isFailed) {
                            shakeAnim.restart();
                            // Most failures on a new network are a missing/wrong password
                            if (!isKnown || model.secured)
                                root.promptSsid = model.ssid;
                        }
                        onIsSuccessChanged: if (isSuccess)
                            popAnim.restart()
                        onExpandedChanged: if (expanded)
                            pwInput.forceActiveFocus()

                        Component.onCompleted: {
                            if (isSuccess)
                                popAnim.restart();
                            if (expanded)
                                pwInput.forceActiveFocus();
                        }

                        width: availableWifiList.width
                        height: 44 + (expanded ? 42 : 0)
                        radius: 12
                        clip: true
                        opacity: model.inRange === false ? 0.6 : 1
                        scale: rowMouse.pressed ? 0.985 : 1

                        color: model.connected ? theme.withAlpha(theme.accent, rowMouse.containsMouse ? 0.28 : 0.22) : (isConnecting || expanded) ? theme.withAlpha(theme.accent, 0.12) : theme.withAlpha(theme.fg, rowMouse.containsMouse ? 0.09 : 0.05)

                        border.width: expanded || isFailed ? 1 : 0
                        border.color: expanded ? theme.withAlpha(theme.accent, 0.6) : theme.withAlpha(theme.fg, 0.4)

                        transform: Translate {
                            id: shake
                            x: 0
                        }

                        Behavior on color {
                            ColorAnimation {
                                duration: 150
                            }
                        }
                        Behavior on height {
                            NumberAnimation {
                                duration: 200
                                easing.type: Easing.OutCubic
                            }
                        }
                        Behavior on scale {
                            NumberAnimation {
                                duration: 110
                                easing.type: Easing.OutQuad
                            }
                        }

                        // Horizontal shake when a connection fails
                        SequentialAnimation {
                            id: shakeAnim
                            NumberAnimation {
                                target: shake
                                property: "x"
                                to: -6
                                duration: 55
                            }
                            NumberAnimation {
                                target: shake
                                property: "x"
                                to: 6
                                duration: 80
                            }
                            NumberAnimation {
                                target: shake
                                property: "x"
                                to: -4
                                duration: 70
                            }
                            NumberAnimation {
                                target: shake
                                property: "x"
                                to: 3
                                duration: 60
                            }
                            NumberAnimation {
                                target: shake
                                property: "x"
                                to: 0
                                duration: 50
                            }
                        }

                        // ── Main row ────────────────────────────
                        Item {
                            id: topRow
                            anchors {
                                top: parent.top
                                left: parent.left
                                right: parent.right
                            }
                            height: 44

                            RowLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: 12
                                    rightMargin: 12
                                }
                                spacing: 10

                                WifiSignals {
                                    strength: model.strength
                                    color: model.connected ? theme.accent : theme.fg
                                    Layout.alignment: Qt.AlignVCenter
                                }

                                ColumnLayout {
                                    spacing: 1
                                    Layout.fillWidth: true

                                    Text {
                                        color: theme.fg
                                        font.weight: 600
                                        font.pixelSize: 12
                                        text: model.ssid
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        id: subtitle
                                        font.pixelSize: 10
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        color: (model.connected || rowItem.isConnecting) ? theme.accent : theme.withAlpha(theme.fg, rowItem.isFailed ? 0.9 : 0.6)
                                        text: {
                                            if (rowItem.isConnecting)
                                                return "Connecting…";
                                            if (forgetBtn.armed)
                                                return "Remove saved network?";
                                            if (rowItem.isFailed)
                                                return rowItem.needsPassword ? "Couldn't connect · check password" : "Couldn't connect";
                                            if (model.connected)
                                                return rowMouse.containsMouse ? "Click to disconnect" : `Connected · ${model.strength}%`;
                                            if (rowItem.expanded)
                                                return "Enter password";
                                            if (model.inRange === false)
                                                return "Saved · Out of range";
                                            return `${rowItem.isKnown ? "Saved" : "Available"} · ${model.strength}%` + (root.debugRows ? `  [k:${model.known} s:${model.secured} g:${model.group}]` : "");
                                        }

                                        // subtle cross-fade whenever the status text changes
                                        onTextChanged: fadeIn.restart()
                                        NumberAnimation on opacity {
                                            id: fadeIn
                                            from: 0.3
                                            to: 1
                                            duration: 180
                                        }
                                    }
                                }

                                // Status slot: spinner / check / warning / lock
                                Item {
                                    id: statusSlot
                                    width: 16
                                    height: 16
                                    Layout.alignment: Qt.AlignVCenter

                                    Spinner {
                                        anchors.fill: parent
                                        running: rowItem.isConnecting
                                        color: theme.accent
                                    }

                                    Text {
                                        id: statusIcon
                                        anchors.centerIn: parent
                                        visible: !rowItem.isConnecting
                                        font.pixelSize: 12
                                        font.family: "Font Awesome 7 Free Solid"
                                        text: rowItem.isFailed ? "\uf06a" : model.connected ? "\uf00c" : (model.secured ? "\uf023" : "")
                                        color: model.connected ? theme.accent : theme.withAlpha(theme.fg, rowItem.isFailed ? 0.9 : 0.5)
                                    }

                                    // little "pop" when a connection succeeds
                                    SequentialAnimation {
                                        id: popAnim
                                        NumberAnimation {
                                            target: statusSlot
                                            property: "scale"
                                            from: 0.4
                                            to: 1.35
                                            duration: 140
                                            easing.type: Easing.OutQuad
                                        }
                                        NumberAnimation {
                                            target: statusSlot
                                            property: "scale"
                                            to: 1
                                            duration: 180
                                            easing.type: Easing.OutBack
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !rowItem.isConnecting
                                cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: mouse => {
                                    if (mouse.button === Qt.RightButton) {
                                        // always-available way to enter a password
                                        if (!model.connected && model.inRange !== false)
                                            root.promptSsid = rowItem.expanded ? "" : model.ssid;
                                        return;
                                    }
                                    if (model.inRange === false)
                                        return;
                                    if (model.connected) {
                                        root.disconnectWifi();
                                    } else if (rowItem.needsPassword) {
                                        // toggle the inline password field
                                        root.promptSsid = rowItem.expanded ? "" : model.ssid;
                                    } else {
                                        root.connectWifi(model.ssid);
                                    }
                                }
                            }

                            // Forget button: trash icon on hover, tap again to confirm
                            Rectangle {
                                id: forgetBtn
                                readonly property bool armed: model.kind === "net" && root.forgetArmedSsid === model.ssid
                                readonly property bool hot: rowMouse.containsMouse || forgetMouse.containsMouse

                                anchors {
                                    right: parent.right
                                    rightMargin: 36
                                    verticalCenter: parent.verticalCenter
                                }
                                height: 22
                                width: armed ? forgetLabel.implicitWidth + 20 : 22
                                radius: 11
                                visible: opacity > 0.01
                                opacity: !rowItem.isKnown || rowItem.isConnecting ? 0 : (hot || armed) ? 1 : 0.35
                                scale: forgetMouse.pressed ? 0.92 : 1
                                color: armed ? theme.withAlpha(theme.accent, forgetMouse.containsMouse ? 0.5 : 0.35) : theme.withAlpha(theme.fg, forgetMouse.containsMouse ? 0.18 : 0.08)

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: 120
                                    }
                                }
                                Behavior on width {
                                    NumberAnimation {
                                        duration: 160
                                        easing.type: Easing.OutCubic
                                    }
                                }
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
                                    anchors.centerIn: parent
                                    visible: !forgetBtn.armed
                                    text: "\uf2ed"
                                    color: theme.fg
                                    font.pixelSize: 10
                                    font.family: "Font Awesome 7 Free Solid"
                                }

                                Text {
                                    id: forgetLabel
                                    anchors.centerIn: parent
                                    visible: forgetBtn.armed
                                    text: "Forget?"
                                    color: theme.fg
                                    font.pixelSize: 10
                                    font.weight: 600
                                }

                                MouseArea {
                                    id: forgetMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (forgetBtn.armed) {
                                            root.forgetWifi(model.ssid);
                                        } else {
                                            root.forgetArmedSsid = model.ssid;
                                            forgetArmTimer.restart();
                                        }
                                    }
                                }
                            }
                        }

                        // ── Inline password field (new secured networks) ──
                        Rectangle {
                            id: pwBox
                            anchors {
                                top: topRow.bottom
                                left: parent.left
                                right: parent.right
                                leftMargin: 12
                                rightMargin: 12
                            }
                            height: 30
                            radius: 9
                            opacity: rowItem.expanded ? 1 : 0
                            color: theme.withAlpha(theme.fg, 0.08)

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 160
                                }
                            }

                            TextInput {
                                id: pwInput
                                anchors {
                                    left: parent.left
                                    right: sendBtn.left
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                    rightMargin: 6
                                }
                                color: theme.fg
                                font.pixelSize: 12
                                echoMode: TextInput.Password
                                passwordCharacter: "•"
                                selectByMouse: true
                                clip: true
                                selectionColor: theme.accent
                                selectedTextColor: theme.fg

                                Component.onCompleted: text = root.typedPassword
                                onTextChanged: root.typedPassword = text
                                onAccepted: rowItem.submitPassword()
                                Keys.onEscapePressed: root.promptSsid = ""

                                Text {
                                    visible: pwInput.text.length === 0
                                    text: "Password"
                                    color: theme.withAlpha(theme.fg, 0.4)
                                    font.pixelSize: 12
                                }
                            }

                            Rectangle {
                                id: sendBtn
                                width: 22
                                height: 22
                                radius: 11
                                anchors {
                                    right: parent.right
                                    rightMargin: 4
                                    verticalCenter: parent.verticalCenter
                                }
                                opacity: pwInput.text.length > 0 ? 1 : 0.35
                                scale: sendMouse.pressed ? 0.9 : 1
                                color: theme.withAlpha(theme.accent, sendMouse.containsMouse ? 0.45 : 0.3)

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
                                    text: "\uf061"
                                    color: theme.fg
                                    font.pixelSize: 10
                                    font.family: "Font Awesome 7 Free Solid"
                                }

                                MouseArea {
                                    id: sendMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: rowItem.expanded
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: rowItem.submitPassword()
                                }
                            }
                        }
                    }
                }
            }

            // Empty state
            Column {
                anchors.centerIn: parent
                spacing: 10
                visible: availableWifiList.count === 0
                opacity: visible ? 1 : 0

                Spinner {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 22
                    height: 22
                    thickness: 2.5
                    running: parent.visible && root.scanning && root.wifiOn
                    color: theme.accent
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    font.pixelSize: 11
                    color: theme.withAlpha(theme.fg, 0.55)
                    text: !root.wifiOn ? "Wi-Fi is off" : root.scanning ? "Scanning for networks…" : "No networks found"
                }

                Rectangle {
                    visible: !root.wifiOn
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: turnOnLabel.implicitWidth + 24
                    height: 26
                    radius: 13
                    color: theme.withAlpha(theme.accent, turnOnMouse.containsMouse ? 0.45 : 0.3)

                    Text {
                        id: turnOnLabel
                        anchors.centerIn: parent
                        text: "Turn on"
                        color: theme.fg
                        font.pixelSize: 11
                        font.weight: 600
                    }

                    MouseArea {
                        id: turnOnMouse
                        hoverEnabled: true
                        anchors.fill: parent
                        onClicked: root.toggleWifi()
                        cursorShape: Qt.PointingHandCursor
                    }
                }
            }
        }
    }
}
