import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth

Item {
    id: root

    anchors.fill: parent
    anchors.margins: 14
    visible: opacity > 0.01
    opacity: shell.active === "bluetooth" ? 1 : 0

    // ── State ───────────────────────────────────────────────
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool btOn: adapter !== null && adapter.enabled
    readonly property var devices: Bluetooth.devices ? Bluetooth.devices.values : []
    readonly property bool discovering: adapter !== null && adapter.discovering
    readonly property int deviceCount: {
        let count = 0;
        for (const device of root.devices) {
            if (root.deviceLabel(device) !== "")
                count++;
        }
        return count;
    }

    property string pendingAddress: "" // device currently being changed
    property string pendingAction: ""  // "connecting" | "disconnecting" | "forgetting"
    property string forgetArmedAddress: ""
    property bool owesDiscoveryStop: false // this panel started the scan
    property bool debugRows: false

    readonly property real minListHeight: 72
    readonly property real maxListHeight: 400
    readonly property real preferredWidth: Math.min(440, shell.width * 0.3)
    readonly property real preferredHeight: {
        const list = Math.max(minListHeight, Math.min(maxListHeight, deviceList.contentHeight));
        return 28 + headerRow.implicitHeight + content.spacing + list;
    }

    // Flat list the ListView shows: group headers and devices, in display order.
    ListModel {
        id: btModel
    }

    Component.onCompleted: syncModel()

    // ── Helpers ─────────────────────────────────────────────
    function deviceLabel(device) {
        const label = String((device && (device.deviceName || device.name)) || "").trim();
        if (label === "" || /^([0-9a-f]{2}[:-]){5}[0-9a-f]{2}$/i.test(label))
            return "";
        return label;
    }

    function deviceGlyph(icon) {
        const name = String(icon || "");
        if (name.indexOf("headset") !== -1 || name.indexOf("headphone") !== -1)
            return "\uf025";
        if (name.indexOf("audio") !== -1 || name.indexOf("speaker") !== -1)
            return "\uf028";
        if (name.indexOf("keyboard") !== -1)
            return "\uf11c";
        if (name.indexOf("phone") !== -1 || name.indexOf("mobile") !== -1)
            return "\uf3cd";
        if (name.indexOf("computer") !== -1)
            return "\uf108";
        if (name.indexOf("game") !== -1)
            return "\uf11b";
        return "\uf293";
    }

    function deviceFor(address) {
        const list = root.devices || [];
        for (let i = 0; i < list.length; i++) {
            if ((list[i].address || "") === address)
                return list[i];
        }
        return null;
    }

    function buildRows(devices) {
        const groups = [
            {
                "key": "connected",
                "label": "Connected"
            },
            {
                "key": "paired",
                "label": "Paired"
            },
            {
                "key": "available",
                "label": "Available"
            }
        ];
        const buckets = {
            "connected": [],
            "paired": [],
            "available": []
        };

        for (const device of devices || []) {
            if (!device || root.deviceLabel(device) === "")
                continue;
            const paired = !!(device.paired || device.bonded || device.trusted);
            if (device.connected)
                buckets.connected.push(device);
            else if (paired)
                buckets.paired.push(device);
            else
                buckets.available.push(device);
        }

        const rows = [];
        for (const group of groups) {
            const list = buckets[group.key];
            if (list.length === 0)
                continue;
            list.sort((a, b) => root.deviceLabel(a).localeCompare(root.deviceLabel(b)));
            rows.push({
                "key": "hdr:" + group.key,
                "kind": "header",
                "label": group.label,
                "address": "",
                "name": "",
                "icon": "",
                "connected": false,
                "paired": false,
                "pairing": false,
                "state": 0,
                "batteryAvailable": false,
                "battery": 0
            });
            for (const device of list) {
                rows.push({
                    "key": "dev:" + device.address,
                    "kind": "dev",
                    "label": "",
                    "address": device.address || "",
                    "name": root.deviceLabel(device),
                    "icon": device.icon || "",
                    "connected": !!device.connected,
                    "paired": !!(device.paired || device.bonded || device.trusted),
                    "pairing": !!device.pairing,
                    "state": device.state !== undefined ? device.state : 0,
                    "batteryAvailable": !!device.batteryAvailable,
                    "battery": device.battery !== undefined ? Math.round(device.battery * 100) : 0
                });
            }
        }
        return rows;
    }

    // Reconcile in place so AnimatedList can slide rows around.
    function syncModel() {
        deviceList.sync(buildRows(root.devices));
    }

    function syncPending() {
        if (root.pendingAddress === "")
            return;
        const device = root.deviceFor(root.pendingAddress);
        if (root.pendingAction === "connecting" && device && device.connected)
            root.clearPending();
        else if (root.pendingAction === "disconnecting" && device && !device.connected)
            root.clearPending();
        else if (root.pendingAction === "forgetting" && (!device || !(device.paired || device.bonded || device.trusted)))
            root.clearPending();
    }

    function clearPending() {
        root.pendingAddress = "";
        root.pendingAction = "";
        pendingTimeout.stop();
        root.syncModel();
    }

    // ── Actions ─────────────────────────────────────────────
    function runDeviceAction(address, action) {
        if (!address)
            return;
        root.pendingAddress = address;
        root.pendingAction = action === "pair" ? "connecting" : action === "connect" ? "connecting" : action;
        Quickshell.execDetached(["omarchy-bluetooth-device", action, address]);
        pendingTimeout.restart();
        settleTimer.restart();
    }

    function connectDevice(address) {
        const device = root.deviceFor(address);
        if (!device || device.connected)
            return;
        const paired = !!(device.paired || device.bonded || device.trusted);
        root.runDeviceAction(address, paired ? "connect" : "pair");
    }

    function disconnectDevice(address) {
        const device = root.deviceFor(address);
        if (!device || !device.connected)
            return;
        if (typeof device.disconnect === "function")
            device.disconnect();
        root.runDeviceAction(address, "disconnect");
    }

    function forgetDevice(address) {
        root.forgetArmedAddress = "";
        root.runDeviceAction(address, "forget");
    }

    function reScan() {
        if (!root.btOn || root.adapter === null)
            return;
        root.owesDiscoveryStop = true;
        root.adapter.discovering = true;
    }

    function toggleAdapter() {
        Quickshell.execDetached(["omarchy-bluetooth-power", root.btOn ? "off" : "on"]);
        powerSyncTimer.restart();
    }

    // ── Processes / timers ──────────────────────────────────
    // Live BlueZ updates arrive on device objects, not the list. Poll the
    // primitives while the panel is open and reconcile the model, which keeps
    // the list animating as devices connect, pair, or drop in from a scan.
    Timer {
        id: refreshTimer
        interval: 800
        repeat: true
        running: shell.active === "bluetooth"
        onTriggered: {
            root.syncModel();
            root.syncPending();
        }
    }

    Timer {
        id: settleTimer
        interval: 350
        onTriggered: {
            root.syncModel();
            root.syncPending();
        }
    }

    Timer {
        id: powerSyncTimer
        interval: 400
        onTriggered: root.syncModel()
    }

    Timer {
        id: pendingTimeout
        interval: 20000
        onTriggered: root.clearPending()
    }

    Timer {
        id: forgetArmTimer
        interval: 3000
        onTriggered: root.forgetArmedAddress = ""
    }

    // Keep an enabled adapter scanning while the panel is open.
    Timer {
        id: discoveryTick
        interval: 1200
        repeat: true
        running: shell.active === "bluetooth" && root.btOn
        triggeredOnStart: true
        onTriggered: {
            if (root.adapter !== null && root.btOn && !root.adapter.discovering) {
                root.owesDiscoveryStop = true;
                root.adapter.discovering = true;
            }
        }
    }

    // End our discovery session when the panel closes, with a few retries in
    // case BlueZ is still confirming a start.
    Timer {
        id: discoveryStop
        interval: 700
        repeat: true
        running: shell.active !== "bluetooth" && root.owesDiscoveryStop && root.adapter !== null && root.adapter.discovering
        property int attempts: 0
        onRunningChanged: if (running)
            attempts = 0
        onTriggered: {
            attempts += 1;
            if (attempts > 3) {
                root.owesDiscoveryStop = false;
                return;
            }
            root.adapter.discovering = false;
        }
    }

    Connections {
        target: shell
        function onActiveChanged() {
            if (shell.active === "bluetooth") {
                root.forgetArmedAddress = "";
                root.pendingAddress = "";
                root.pendingAction = "";
                root.syncModel();
                root.reScan();
            }
        }
    }

    Connections {
        target: root.adapter
        function onEnabledChanged() {
            root.syncModel();
        }
        function onDiscoveringChanged() {
            if (!root.adapter.discovering)
                root.owesDiscoveryStop = false;
            root.syncModel();
        }
    }

    // Esc goes back to the Control Center.
    Shortcut {
        sequence: "Escape"
        enabled: shell.active === "bluetooth"
        onActivated: shell.active = "controlCenter"
    }

    // ── Layout ──────────────────────────────────────────────
    ColumnLayout {
        id: content

        anchors.fill: parent
        spacing: 10

        // * Header row
        RowLayout {
            id: headerRow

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
                text: "Bluetooth Devices"
                Layout.fillWidth: true
            }

            Text {
                visible: root.btOn
                font.pixelSize: 11
                color: theme.withAlpha(theme.fg, 0.55)
                text: root.deviceCount === 0 && root.discovering ? "Scanning…" : root.deviceCount + (root.deviceCount === 1 ? " device" : " devices")
            }

            IconButton {
                visible: root.btOn
                glyph: "\uf021"
                fg: theme.fg
                spinning: root.discovering
                onClicked: root.reScan()
            }

            // Bluetooth on/off switch
            Rectangle {
                width: 34
                height: 18
                radius: 9
                color: root.btOn ? theme.accent : theme.withAlpha(theme.fg, 0.15)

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
                    x: root.btOn ? parent.width - width - 3 : 3
                    color: root.btOn ? theme.bg : theme.withAlpha(theme.fg, 0.7)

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
                    onClicked: root.toggleAdapter()
                }
            }
        }

        // * Device list split into Connected / Paired / Available
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            AnimatedList {
                id: deviceList
                anchors.fill: parent
                model: btModel

                delegate: Item {
                    id: wrapper
                    width: deviceList.width
                    height: model.kind === "header" ? headerBox.height : rowItem.height

                    // Group header: separator line (except for the first group) + label
                    Column {
                        id: headerBox
                        spacing: 6
                        bottomPadding: 2
                        width: parent.width
                        topPadding: index === 0 ? 2 : 8
                        visible: model.kind === "header"

                        Rectangle {
                            height: 1
                            width: parent.width
                            visible: index !== 0
                            color: theme.withAlpha(theme.fg, 0.12)
                        }

                        Text {
                            text: model.label
                            font.weight: 500
                            font.pixelSize: 10
                            color: theme.withAlpha(theme.fg, 0.55)
                        }
                    }

                    Rectangle {
                        id: rowItem
                        visible: model.kind === "dev"

                        readonly property bool isConnected: model.kind === "dev" && model.connected === true
                        readonly property bool isPaired: model.kind === "dev" && model.paired === true
                        readonly property string action: root.pendingAddress === model.address ? root.pendingAction : ""
                        readonly property bool isConnecting: action === "connecting" || model.pairing === true || model.state === 3
                        readonly property bool isDisconnecting: action === "disconnecting" || model.state === 2
                        readonly property bool isForgetting: action === "forgetting"
                        readonly property bool isPending: isConnecting || isDisconnecting || isForgetting
                        readonly property bool isBusy: isConnecting || isDisconnecting

                        width: deviceList.width
                        height: 46
                        radius: 12
                        clip: true
                        scale: rowMouse.pressed ? 0.985 : 1

                        color: isConnected ? theme.withAlpha(theme.accent, rowMouse.containsMouse ? 0.28 : 0.22) : theme.withAlpha(theme.fg, rowMouse.containsMouse ? 0.09 : 0.05)

                        transform: Translate {
                            id: shake
                            x: 0
                        }

                        Behavior on color {
                            ColorAnimation {
                                duration: 150
                            }
                        }
                        Behavior on scale {
                            NumberAnimation {
                                duration: 110
                                easing.type: Easing.OutQuad
                            }
                        }

                        onIsConnectedChanged: if (isConnected)
                            popAnim.restart()

                        // Horizontal shake when pairing fails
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

                        Item {
                            id: topRow
                            anchors.fill: parent

                            RowLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: 12
                                    rightMargin: 12
                                }
                                spacing: 10

                                // Device icon chip
                                Rectangle {
                                    width: 28
                                    height: 28
                                    radius: 9
                                    Layout.alignment: Qt.AlignVCenter
                                    color: rowItem.isConnected ? theme.withAlpha(theme.accent, 0.22) : theme.withAlpha(theme.fg, 0.07)

                                    Behavior on color {
                                        ColorAnimation {
                                            duration: 180
                                        }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: root.deviceGlyph(model.icon)
                                        font.family: "Font Awesome 7 Free Solid"
                                        font.pixelSize: 12
                                        color: rowItem.isConnected ? theme.accent : theme.withAlpha(theme.fg, 0.8)

                                        Behavior on color {
                                            ColorAnimation {
                                                duration: 180
                                            }
                                        }
                                    }
                                }

                                ColumnLayout {
                                    spacing: 1
                                    Layout.fillWidth: true

                                    Text {
                                        color: theme.fg
                                        font.weight: 600
                                        font.pixelSize: 12
                                        text: model.name
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        id: subtitle
                                        font.pixelSize: 10
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        color: (rowItem.isConnected || rowItem.isConnecting) ? theme.accent : theme.withAlpha(theme.fg, 0.6)
                                        text: {
                                            if (rowItem.isForgetting)
                                                return "Removing…";
                                            if (rowItem.isConnecting)
                                                return model.pairing ? "Pairing…" : "Connecting…";
                                            if (rowItem.isDisconnecting)
                                                return "Disconnecting…";
                                            if (rowItem.isConnected)
                                                return model.batteryAvailable ? model.battery + "%" : "Connected";
                                            if (rowItem.isPaired)
                                                return "Paired";
                                            return "Available" + (root.debugRows ? `  [s:${model.state} p:${model.paired}]` : "");
                                        }

                                        onTextChanged: fadeIn.restart()
                                        NumberAnimation on opacity {
                                            id: fadeIn
                                            from: 0.3
                                            to: 1
                                            duration: 180
                                        }
                                    }
                                }

                                // Status slot: spinner while changing, check when connected
                                Item {
                                    id: statusSlot
                                    width: 16
                                    height: 16
                                    Layout.alignment: Qt.AlignVCenter

                                    Spinner {
                                        anchors.fill: parent
                                        running: rowItem.isBusy || rowItem.isForgetting
                                        color: theme.accent
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: !rowItem.isBusy && !rowItem.isForgetting
                                        font.pixelSize: 12
                                        font.family: "Font Awesome 7 Free Solid"
                                        text: rowItem.isConnected ? "\uf00c" : ""
                                        color: theme.accent
                                    }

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

                            // Row-wide click target, declared under the forget button
                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !rowItem.isPending
                                cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: mouse => {
                                    if (mouse.button === Qt.RightButton) {
                                        if (rowItem.isConnected)
                                            root.disconnectDevice(model.address);
                                        else if (rowItem.isPaired)
                                            root.forgetDevice(model.address);
                                        return;
                                    }
                                    if (rowItem.isConnected)
                                        root.disconnectDevice(model.address);
                                    else
                                        root.connectDevice(model.address);
                                }
                            }

                            // Forget button: trash icon on hover, tap again to confirm
                            Rectangle {
                                id: forgetBtn
                                readonly property bool hot: rowMouse.containsMouse || forgetMouse.containsMouse
                                readonly property bool armed: model.kind === "dev" && root.forgetArmedAddress === model.address

                                anchors {
                                    right: parent.right
                                    rightMargin: 34
                                    verticalCenter: parent.verticalCenter
                                }
                                height: 22
                                width: armed ? forgetLabel.implicitWidth + 20 : 22
                                radius: 11
                                visible: opacity > 0.01
                                opacity: !(rowItem.isConnected || rowItem.isPaired) || rowItem.isPending ? 0 : (hot || armed) ? 1 : 0.35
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
                                            root.forgetDevice(model.address);
                                        } else {
                                            root.forgetArmedAddress = model.address;
                                            forgetArmTimer.restart();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 10
                visible: deviceList.count === 0

                Spinner {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 22
                    height: 22
                    thickness: 2.5
                    running: parent.visible && root.btOn && root.discovering
                    color: theme.accent
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    font.pixelSize: 11
                    color: theme.withAlpha(theme.fg, 0.55)
                    text: root.adapter === null ? "No Bluetooth adapter" : !root.btOn ? "Bluetooth is off" : root.discovering ? "Searching for devices…" : "No devices found"
                }

                Rectangle {
                    visible: !root.btOn && root.adapter !== null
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
                        onClicked: root.toggleAdapter()
                        cursorShape: Qt.PointingHandCursor
                    }
                }
            }
        }
    }
}
