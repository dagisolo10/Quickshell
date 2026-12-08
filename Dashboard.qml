import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Wayland

PanelWindow {
    id: root

    required property var shell

    property bool open: false

    // 0 = clock pill, 1 = fully expanded panel. Animating this morphs the
    // clock into the dashboard instead of fading a panel down from above.
    property real expansion: open ? 1 : 0

    Behavior on expansion {
        NumberAnimation {
            duration: root.open ? 400 : 250
            easing.type: root.open ? Easing.OutQuint : Easing.OutCubic
        }
    }

    property int pendingVolume: -1
    property bool applyingVolume: false
    property int optimisticVolume: -1

    property string settingsKind: "" // "", "sound", "network", "bluetooth", "battery"
    readonly property bool showingSettings: settingsKind !== ""

    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null

    readonly property var volParts: (vol.value || "0|0").split("|")
    readonly property int volPct: Math.max(0, Math.min(100, parseInt(volParts[0], 10) || 0))
    readonly property bool volMuted: ((volParts[1] || "0") + "").trim() === "1"
    readonly property int shownVolume: optimisticVolume >= 0 ? optimisticVolume : volPct

    onVolPctChanged: {
        if (optimisticVolume >= 0 && Math.abs(volPct - optimisticVolume) <= 1)
            optimisticVolume = -1;
    }

    readonly property var batParts: (bat.value || "").trim().split(/\r?\n/)
    readonly property string batRaw: (batParts[0] || "").trim().toLowerCase()
    readonly property int batPct: Math.max(0, Math.min(100, parseInt((batParts[1] ?? batParts[0] ?? "0").trim(), 10) || 0))
    readonly property string batStatus: (batRaw === "full" || batPct >= 100) ? "Fully charged" : (batRaw === "charging") ? "Charging" : (batPct <= 15) ? "Low battery" : (batRaw === "discharging") ? "On battery" : (batRaw || "Unknown")

    readonly property string btState: (bt.value || "").trim()
    readonly property bool btOn: btState !== "" && btState !== "off"
    readonly property string btLabel: !btOn ? "Off" : (btState === "on" ? "On" : btState)

    readonly property string netName: (net.value || "").trim()
    readonly property bool wifiOn: (wifiRadio.value || "").trim() === "enabled"
    readonly property bool netConnected: netName !== "" && netName !== "Disconnected"
    readonly property string netLabel: !wifiOn ? "Off" : (netConnected ? netName : "Not connected")

    readonly property var activeWs: {
        const list = Hyprland.workspaces.values || [];
        return list.find(w => w.active) || null;
    }

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    color: "transparent"
    visible: open || expansion > 0.001
    exclusiveZone: 0

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-dashboard"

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
        iosPanel.hide();
        open = true;
    }

    function hide() {
        open = false;
        settingsKind = "";
    }

    function toggle() {
        if (open)
            hide();
        else
            show();
    }

    function batteryIcon() {
        if (batRaw === "charging")
            return "battery_charging_full";
        if (batPct <= 10)
            return "battery_android_0";
        if (batPct <= 25)
            return "battery_android_1";
        if (batPct <= 40)
            return "battery_android_2";
        if (batPct <= 55)
            return "battery_android_3";
        if (batPct <= 70)
            return "battery_android_4";
        if (batPct <= 85)
            return "battery_android_5";
        if (batPct < 100)
            return "battery_android_6";
        return "battery_android_full";
    }

    function batteryAccent() {
        if (batPct <= 15)
            return shell.colors.theme_bad || "#f38ba8";
        if (batRaw === "charging" || batPct >= 100)
            return shell.colors.theme_good || "#30d158";
        if (batPct <= 30)
            return shell.colors.theme_warn || "#f9e2af";
        return shell.colors.theme_accent || "#89b4fa";
    }

    function toggleMute() {
        muteProc.command = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"];
        muteProc.running = true;
        Qt.callLater(() => vol.refresh());
    }

    function setVolume(percent) {
        const value = Math.max(0, Math.min(100, Math.round(percent)));
        optimisticVolume = value;
        pendingVolume = value;
        volSettleTimer.restart();
        flushVolume();
    }

    function flushVolume() {
        if (pendingVolume < 0 || applyingVolume)
            return;
        const value = pendingVolume;
        pendingVolume = -1;
        applyingVolume = true;
        // Dragging the slider is also an explicit "make sound" gesture.
        volSetProc.command = ["sh", "-c", "wpctl set-volume @DEFAULT_AUDIO_SINK@ " + value + "% && wpctl set-mute @DEFAULT_AUDIO_SINK@ 0"];
        volSetProc.running = true;
    }

    function toggleBt() {
        btToggleProc.command = ["bluetoothctl", "power", root.btOn ? "off" : "on"];
        btToggleProc.running = true;
        btPollTimer.restart();
    }

    function toggleWifi() {
        wifiToggleProc.command = ["nmcli", "radio", "wifi", root.wifiOn ? "off" : "on"];
        wifiToggleProc.running = true;
        wifiPollTimer.restart();
    }

    function openSettings(kind) {
        if (settingsKind === kind) {
            settingsKind = "";
            return;
        }
        settingsKind = kind;
        if (kind === "sound") {
            sinks.refresh();
            defaultSink.refresh();
        } else if (kind === "network") {
            wifiList.refresh();
            wifiRadio.refresh();
            net.refresh();
        } else if (kind === "bluetooth") {
            btDevices.refresh();
            bt.refresh();
        } else if (kind === "battery") {
            powerProfile.refresh();
        }
    }

    function closeSettings() {
        settingsKind = "";
    }

    function settingsTitle() {
        if (settingsKind === "sound")
            return "Sound output";
        if (settingsKind === "network")
            return "Wi-Fi networks";
        if (settingsKind === "bluetooth")
            return "Bluetooth devices";
        if (settingsKind === "battery")
            return "Power";
        return "";
    }

    function settingsIcon() {
        if (settingsKind === "sound")
            return "volume_up";
        if (settingsKind === "network")
            return "wifi";
        if (settingsKind === "bluetooth")
            return "bluetooth";
        if (settingsKind === "battery")
            return "bolt";
        return "tune";
    }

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

    function setDefaultSink(name) {
        sinkSetProc.command = ["pactl", "set-default-sink", name];
        sinkSetProc.running = true;
        Qt.callLater(() => {
            defaultSink.refresh();
            sinks.refresh();
        });
    }

    function connectWifi(ssid) {
        wifiConnectProc.command = ["nmcli", "device", "wifi", "connect", ssid];
        wifiConnectProc.running = true;
        wifiActionTimer.restart();
    }

    function disconnectWifi() {
        wifiDisconnectProc.command = ["nmcli", "device", "disconnect", "wlan0"];
        wifiDisconnectProc.running = true;
        wifiActionTimer.restart();
    }

    function connectBt(mac, connected) {
        btActionProc.command = ["bluetoothctl", connected ? "disconnect" : "connect", mac];
        btActionProc.running = true;
        btActionTimer.restart();
    }

    function setPowerProfile(profile) {
        powerSetProc.command = ["powerprofilesctl", "set", profile];
        powerSetProc.running = true;
        Qt.callLater(() => powerProfile.refresh());
    }

    Poller {
        id: vol
        interval: 250
        command: "wpctl get-volume @DEFAULT_AUDIO_SINK@ | awk '{printf \"%d|%s\", $2*100, ($3==\"[MUTED]\" ? \"1\" : \"0\")}'"
    }

    Poller {
        id: bat
        interval: 30000
        command: "sh -c 'cat /sys/class/power_supply/BAT0/status /sys/class/power_supply/BAT0/capacity 2>/dev/null'"
    }

    Poller {
        id: bt
        interval: 5000
        command: "bluetoothctl show 2>/dev/null | grep -q 'Powered: yes' || { echo \"off\"; exit 0; }; dev=$(bluetoothctl devices Connected 2>/dev/null | head -n1 | cut -d' ' -f3-); echo \"${dev:-on}\""
    }

    Poller {
        id: net
        interval: 5000
        command: "nmcli -t -f NAME,TYPE connection show --active 2>/dev/null | awk -F: '$2 != \"bridge\" && $2 != \"loopback\" && $1 !~ /^br-/ && $1 != \"lo\" {print $1; exit}' | { IFS= read -r n; echo \"${n:-Disconnected}\"; }"
    }

    Poller {
        id: wifiRadio
        interval: 5000
        command: "nmcli radio wifi 2>/dev/null || echo disabled"
    }

    Poller {
        id: sinks
        interval: 10000
        command: "pactl -f json list sinks 2>/dev/null || echo '[]'"
    }

    Poller {
        id: defaultSink
        interval: 4000
        command: "pactl get-default-sink 2>/dev/null || echo ''"
    }

    Poller {
        id: wifiList
        interval: 12000
        command: "nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY device wifi list --rescan no 2>/dev/null | head -n 12"
    }

    Poller {
        id: btDevices
        interval: 8000
        command: "bluetoothctl devices 2>/dev/null | while read -r _ mac name; do [ -n \"$mac\" ] || continue; conn=no; bluetoothctl info \"$mac\" 2>/dev/null | grep -q 'Connected: yes' && conn=yes; printf '%s\t%s\t%s\n' \"$mac\" \"$name\" \"$conn\"; done | head -n 10"
    }

    Poller {
        id: powerProfile
        interval: 10000
        command: "powerprofilesctl get 2>/dev/null || echo balanced"
    }

    Timer {
        id: volSettleTimer
        interval: 900
        onTriggered: root.optimisticVolume = -1
    }

    Timer {
        id: btPollTimer
        interval: 600
        onTriggered: bt.refresh()
    }

    Timer {
        id: wifiPollTimer
        interval: 900
        onTriggered: {
            wifiRadio.refresh();
            net.refresh();
        }
    }

    Process {
        id: sinkSetProc
        running: false
    }
    Process {
        id: wifiConnectProc
        running: false
    }
    Process {
        id: wifiDisconnectProc
        running: false
    }
    Process {
        id: btActionProc
        running: false
    }
    Process {
        id: powerSetProc
        running: false
    }

    Timer {
        id: wifiActionTimer
        interval: 1800
        onTriggered: {
            wifiRadio.refresh();
            net.refresh();
            wifiList.refresh();
        }
    }
    Timer {
        id: btActionTimer
        interval: 1500
        onTriggered: {
            bt.refresh();
            btDevices.refresh();
        }
    }

    Process {
        id: muteProc
        running: false
    }
    Process {
        id: volSetProc
        running: false

        onExited: {
            root.applyingVolume = false;
            vol.refresh();
            root.flushVolume();
        }
    }
    Process {
        id: btToggleProc
        running: false
    }
    Process {
        id: wifiToggleProc
        running: false
    }

    SystemClock {
        id: dashClock
        precision: SystemClock.Minutes
    }

    Rectangle {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        y: 11
        opacity: Math.min(1, root.expansion * 4.0)
        clip: true

        // Clock pill geometry -> expanded panel geometry.
        readonly property real clockW: 82
        readonly property real clockH: 30
        readonly property real targetWidth: Math.min(840, Math.max(600, root.width - 240))
        readonly property real targetHeight: Math.max(220, content.implicitHeight + 32)

        width: Math.round(clockW + (targetWidth - clockW) * root.expansion)
        height: Math.round(clockH + (targetHeight - clockH) * root.expansion)
        radius: 15 + 7 * root.expansion
        color: shell.withAlpha(shell.colors.theme_bg || "#1e1e2e", 0.97)
        border.width: 1
        border.color: shell.withAlpha(shell.colors.theme_border || "#45475a", 0.4)

        focus: root.open
        Keys.onEscapePressed: {
            if (root.showingSettings)
                root.closeSettings();
            else
                root.hide();
        }

        MouseArea {
            anchors.fill: parent
            onClicked: mouse => mouse.accepted = true
        }

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 9
            anchors.leftMargin: 26
            anchors.rightMargin: 26
            height: 2
            radius: 1
            opacity: 0.9
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0.0
                    color: "transparent"
                }
                GradientStop {
                    position: 0.5
                    color: shell.colors.theme_accent || "#89b4fa"
                }
                GradientStop {
                    position: 1.0
                    color: "transparent"
                }
            }
        }

        ColumnLayout {
            id: content
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12
            opacity: Math.max(0, Math.min(1, (root.expansion - 0.18) / 0.6))

            RowLayout {
                Layout.fillWidth: true
                spacing: 9

                Rectangle {
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    radius: 9
                    color: shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.16)
                    border.width: 1
                    border.color: shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.4)

                    Text {
                        anchors.centerIn: parent
                        text: "tune"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 16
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
                        text: "Control Center"
                        font.pixelSize: 13
                        font.weight: 700
                        color: shell.colors.theme_fg || "#cdd6f4"
                    }
                    Text {
                        text: Qt.formatDateTime(dashClock.date, "ddd dd MMM")
                        font.pixelSize: 9
                        color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.8)
                    }
                }

                Item {
                    Layout.fillWidth: true
                }

                Text {
                    text: "esc"
                    font.pixelSize: 9
                    color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.7)
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 4
                columnSpacing: 10
                rowSpacing: 10

                Rectangle {
                    Layout.columnSpan: 2
                    Layout.fillWidth: true
                    Layout.minimumHeight: 132
                    implicitHeight: 132
                    radius: 18
                    color: shell.withAlpha(shell.colors.theme_bg_alt || "#353543", 0.5)
                    border.width: 1
                    border.color: shell.withAlpha(shell.colors.theme_border || "#45475a", 0.3)

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 14

                        CoverImage {
                            imageSize: 62
                            artUrl: root.player ? (root.player.trackArtUrl || "") : ""
                        }

                        Rectangle {
                            visible: !root.player || !root.player.trackArtUrl
                            Layout.preferredWidth: 62
                            Layout.preferredHeight: 62
                            radius: 14
                            color: shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.14)
                            border.width: 1
                            border.color: shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.3)

                            Text {
                                anchors.centerIn: parent
                                text: "music_note"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 24
                                color: shell.colors.theme_accent || "#89b4fa"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    Layout.fillWidth: true
                                    text: root.player ? (root.player.trackTitle || "Unknown track") : "Nothing playing"
                                    font.pixelSize: 15
                                    font.weight: 700
                                    color: shell.colors.theme_fg || "#cdd6f4"
                                    elide: Text.ElideRight
                                }

                                EqualizerBars {
                                    visible: root.player && root.player.isPlaying
                                    playing: root.player ? root.player.isPlaying : false
                                    barMaxHeight: 15
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.player ? (root.player.trackArtist || "Unknown artist") : "Play something and it will show up here"
                                font.pixelSize: 10
                                color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.9)
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: root.player && root.player.trackAlbum
                                text: root.player ? (root.player.trackAlbum || "") : ""
                                font.pixelSize: 9
                                color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.65)
                                elide: Text.ElideRight
                            }
                        }

                        RowLayout {
                            spacing: 8

                            CircleButton {
                                icon: "skip_previous"
                                iconSize: 18
                                filled: true
                                active: root.player && root.player.canGoPrevious
                                onClicked: {
                                    if (root.player)
                                        root.player.previous();
                                }
                            }

                            CircleButton {
                                icon: root.player && root.player.isPlaying ? "pause" : "play_arrow"
                                size: 46
                                iconSize: 24
                                accent: true
                                filled: true
                                active: root.player && root.player.canTogglePlaying
                                onClicked: {
                                    if (root.player)
                                        root.player.togglePlaying();
                                }
                            }

                            CircleButton {
                                icon: "skip_next"
                                iconSize: 18
                                filled: true
                                active: root.player && root.player.canGoNext
                                onClicked: {
                                    if (root.player)
                                        root.player.next();
                                }
                            }
                        }
                    }
                }

                DashTile {
                    Layout.columnSpan: 2
                    Layout.fillWidth: true
                    Layout.minimumHeight: 132
                    icon: "view_week"
                    label: "Workspaces"
                    value: root.activeWs ? String(root.activeWs.id) : "—"
                    hint: root.activeWs ? (root.activeWs.toplevels.values.length + " window" + (root.activeWs.toplevels.values.length === 1 ? "" : "s")) : "No workspace"
                    onClicked: {
                        if (root.activeWs)
                            root.activeWs.activate();
                    }

                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        width: wsRow.width + 14
                        height: 30

                        Rectangle {
                            anchors.fill: parent
                            radius: 999
                            color: shell.withAlpha(shell.colors.theme_bg || "#1e1e2e", 0.5)
                            border.width: 1
                            border.color: shell.withAlpha(shell.colors.theme_border || "#45475a", 0.35)
                        }

                        Row {
                            id: wsRow
                            anchors.centerIn: parent
                            spacing: 4

                            Repeater {
                                model: Hyprland.workspaces

                                delegate: Rectangle {
                                    id: wsPill
                                    required property var modelData

                                    property bool current: modelData.active

                                    width: current ? 60 : 30
                                    height: 22
                                    radius: 7
                                    color: current ? (shell.colors.theme_accent || "#89b4fa") : modelData.urgent ? shell.withAlpha(shell.colors.theme_bad || "#f38ba8", 0.85) : wsHover.hovered ? shell.withAlpha(shell.colors.theme_fg || "#cdd6f4", 0.12) : "transparent"

                                    Behavior on width {
                                        NumberAnimation {
                                            duration: 220
                                            easing.type: Easing.OutCubic
                                        }
                                    }
                                    Behavior on color {
                                        ColorAnimation {
                                            duration: 160
                                        }
                                    }

                                    HoverHandler {
                                        id: wsHover
                                        enabled: !wsPill.current
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: wsPill.modelData.id
                                        font.pixelSize: 10
                                        font.weight: 700
                                        color: wsPill.current ? (shell.colors.theme_bg || "#1e1e2e") : shell.withAlpha(shell.colors.theme_fg || "#cdd6f4", 0.8)
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: wsPill.modelData.activate()
                                    }
                                }
                            }
                        }
                    }
                }

                DashTile {
                    Layout.fillWidth: true
                    icon: root.volMuted ? "volume_off" : (root.shownVolume <= 0 ? "volume_mute" : (root.shownVolume < 50 ? "volume_down" : "volume_up"))
                    label: "Sound"
                    value: root.shownVolume + "%"
                    hint: root.volMuted ? "Muted · click for settings" : "Click for settings"
                    accent: root.volMuted ? (shell.colors.theme_fg_muted || "#9aa1b7") : (shell.colors.theme_accent || "#89b4fa")
                    onClicked: root.openSettings("sound")

                    Item {
                        id: volumeSlider
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 18

                        property bool dragging: false
                        readonly property bool hot: dragging || hover.hovered
                        readonly property real fraction: Math.max(0, Math.min(1, root.shownVolume / 100))

                        function valueAt(x) {
                            return Math.max(0, Math.min(100, Math.round((x / width) * 100)));
                        }

                        HoverHandler {
                            id: hover
                        }

                        Rectangle {
                            id: volTrack
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            height: volumeSlider.hot ? 6 : 4
                            radius: height / 2
                            color: shell.withAlpha(shell.colors.theme_border || "#45475a", 0.55)

                            Behavior on height {
                                NumberAnimation {
                                    duration: 120
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Rectangle {
                                width: volTrack.width * volumeSlider.fraction
                                height: parent.height
                                radius: parent.radius
                                color: root.volMuted ? shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.6) : (shell.colors.theme_accent || "#89b4fa")
                            }
                        }

                        Rectangle {
                            id: volKnob
                            width: volumeSlider.hot ? 11 : 8
                            height: width
                            radius: width / 2
                            x: Math.max(0, Math.min(volTrack.width - width, volTrack.width * volumeSlider.fraction - width / 2))
                            anchors.verticalCenter: volTrack.verticalCenter
                            color: shell.colors.theme_fg || "#cdd6f4"
                            border.width: 2
                            border.color: root.volMuted ? shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.7) : (shell.colors.theme_accent || "#89b4fa")
                            opacity: volumeSlider.hot ? 1 : 0.85

                            Behavior on width {
                                NumberAnimation {
                                    duration: 120
                                    easing.type: Easing.OutCubic
                                }
                            }
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 120
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            anchors.topMargin: -6
                            anchors.bottomMargin: -6
                            cursorShape: Qt.PointingHandCursor
                            preventStealing: true

                            onPressed: mouse => {
                                volumeSlider.dragging = true;
                                root.setVolume(volumeSlider.valueAt(mouse.x));
                            }
                            onPositionChanged: mouse => {
                                if (volumeSlider.dragging)
                                    root.setVolume(volumeSlider.valueAt(mouse.x));
                            }
                            onReleased: mouse => {
                                if (!volumeSlider.dragging)
                                    return;
                                root.setVolume(volumeSlider.valueAt(mouse.x));
                                volumeSlider.dragging = false;
                            }
                            onCanceled: volumeSlider.dragging = false
                        }
                    }
                }

                DashTile {
                    Layout.fillWidth: true
                    icon: root.batteryIcon()
                    label: "Battery"
                    value: root.batPct + "%"
                    hint: root.batStatus
                    accent: root.batteryAccent()
                    onClicked: root.openSettings("battery")

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 4
                        radius: 2
                        color: shell.withAlpha(shell.colors.theme_border || "#45475a", 0.5)

                        Rectangle {
                            width: parent.width * root.batPct / 100
                            height: parent.height
                            radius: 2
                            color: root.batteryAccent()

                            Behavior on width {
                                NumberAnimation {
                                    duration: 300
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
                    }
                }

                DashTile {
                    Layout.fillWidth: true
                    icon: "bluetooth"
                    label: "Bluetooth"
                    value: root.btLabel
                    // hint: "Click for settings"
                    accent: root.btOn ? (shell.colors.theme_accent || "#89b4fa") : (shell.colors.theme_fg_muted || "#9aa1b7")
                    on: root.btOn
                    showDot: true
                    onClicked: root.openSettings("bluetooth")

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.btOn ? "devices connected" : "adapter off"
                        font.pixelSize: 9
                        color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.6)
                    }
                }

                DashTile {
                    Layout.fillWidth: true
                    icon: root.wifiOn ? (root.netConnected ? "wifi" : "wifi_find") : "wifi_off"
                    label: "Network"
                    value: root.netLabel
                    // hint: "Click for settings"
                    accent: root.netConnected ? (shell.colors.theme_good || "#30d158") : (shell.colors.theme_fg_muted || "#9aa1b7")
                    on: root.wifiOn && root.netConnected
                    showDot: true
                    onClicked: root.openSettings("network")

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.wifiOn ? "Wi-Fi enabled" : "Wi-Fi disabled"
                        font.pixelSize: 9
                        color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.6)
                    }
                }
            }

            Rectangle {
                id: settingsDrawer
                Layout.fillWidth: true
                visible: opacity > 0.01
                opacity: root.showingSettings ? 1 : 0
                implicitHeight: root.showingSettings ? settingsCol.implicitHeight + 24 : 0
                radius: 18
                clip: true
                color: shell.withAlpha(shell.colors.theme_bg_alt || "#353543", 0.45)
                border.width: 1
                border.color: shell.withAlpha(shell.colors.theme_border || "#45475a", 0.3)

                Behavior on opacity {
                    NumberAnimation {
                        duration: 180
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on implicitHeight {
                    NumberAnimation {
                        duration: 220
                        easing.type: Easing.OutCubic
                    }
                }

                ColumnLayout {
                    id: settingsCol
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: root.settingsIcon()
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 16
                            font.variableAxes: ({
                                    "FILL": 1,
                                    "wght": 500
                                })
                            color: shell.colors.theme_accent || "#89b4fa"
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.settingsTitle()
                            font.pixelSize: 12
                            font.weight: 700
                            color: shell.colors.theme_fg || "#cdd6f4"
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
                                font.pixelSize: 14
                                color: shell.colors.theme_fg_muted || "#9aa1b7"
                            }
                            HoverHandler {
                                id: closeHover
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.closeSettings()
                            }
                        }
                    }

                    // SOUND
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        visible: root.settingsKind === "sound"

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Text {
                                Layout.fillWidth: true
                                text: root.volMuted ? "Sound is muted" : "Sound is on"
                                font.pixelSize: 10
                                color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.9)
                            }
                            Rectangle {
                                Layout.preferredWidth: 58
                                Layout.preferredHeight: 24
                                radius: 12
                                color: !root.volMuted ? (shell.colors.theme_accent || "#89b4fa") : shell.withAlpha(shell.colors.theme_border || "#45475a", 0.6)
                                Text {
                                    anchors.centerIn: parent
                                    text: root.volMuted ? "Off" : "On"
                                    font.pixelSize: 9
                                    font.weight: 700
                                    color: !root.volMuted ? (shell.colors.theme_bg || "#1e1e2e") : (shell.colors.theme_fg || "#cdd6f4")
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.toggleMute()
                                }
                            }
                        }

                        Text {
                            text: "Output device"
                            font.pixelSize: 10
                            color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.9)
                        }

                        Repeater {
                            model: root.parseSinks(sinks.value + "")
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 36
                                radius: 10
                                color: (modelData.name === (defaultSink.value || "").trim() || sinkHover.hovered) ? shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.14) : "transparent"
                                border.width: modelData.name === (defaultSink.value || "").trim() ? 1 : 0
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
                                        text: modelData.name === (defaultSink.value || "").trim() ? "radio_button_checked" : "radio_button_unchecked"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 15
                                        color: modelData.name === (defaultSink.value || "").trim() ? (shell.colors.theme_accent || "#89b4fa") : (shell.colors.theme_fg_muted || "#9aa1b7")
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
                                    onClicked: root.setDefaultSink(modelData.name)
                                }
                            }
                        }

                        Text {
                            visible: root.parseSinks(sinks.value + "").length === 0
                            text: "No outputs found"
                            font.pixelSize: 10
                            color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.7)
                        }
                    }

                    // NETWORK
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        visible: root.settingsKind === "network"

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
                                    onClicked: root.toggleWifi()
                                }
                            }
                        }

                        Repeater {
                            model: root.parseWifi(wifiList.value + "")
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
                                            root.disconnectWifi();
                                        else
                                            root.connectWifi(modelData.ssid);
                                    }
                                }
                            }
                        }

                        Text {
                            visible: root.wifiOn && root.parseWifi(wifiList.value + "").length === 0
                            text: "No networks found"
                            font.pixelSize: 10
                            color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.7)
                        }
                    }

                    // BLUETOOTH
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        visible: root.settingsKind === "bluetooth"

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Text {
                                Layout.fillWidth: true
                                text: root.btOn ? "Bluetooth is on" : "Bluetooth is off"
                                font.pixelSize: 10
                                color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.9)
                            }
                            Rectangle {
                                Layout.preferredWidth: 58
                                Layout.preferredHeight: 24
                                radius: 12
                                color: root.btOn ? (shell.colors.theme_accent || "#89b4fa") : shell.withAlpha(shell.colors.theme_border || "#45475a", 0.6)
                                Text {
                                    anchors.centerIn: parent
                                    text: root.btOn ? "On" : "Off"
                                    font.pixelSize: 9
                                    font.weight: 700
                                    color: root.btOn ? (shell.colors.theme_bg || "#1e1e2e") : (shell.colors.theme_fg || "#cdd6f4")
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.toggleBt()
                                }
                            }
                        }

                        Repeater {
                            model: root.parseBtDevices(btDevices.value + "")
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
                                    onClicked: root.connectBt(modelData.mac, modelData.connected)
                                }
                            }
                        }

                        Text {
                            visible: root.parseBtDevices(btDevices.value + "").length === 0
                            text: root.btOn ? "No paired devices" : "Bluetooth is off"
                            font.pixelSize: 10
                            color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.7)
                        }
                    }

                    // BATTERY / POWER
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        visible: root.settingsKind === "battery"

                        Text {
                            text: "Power profile"
                            font.pixelSize: 10
                            color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.9)
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Repeater {
                                model: [
                                    {
                                        id: "power-saver",
                                        label: "Saver",
                                        icon: "energy_savings_leaf"
                                    },
                                    {
                                        id: "balanced",
                                        label: "Balanced",
                                        icon: "balance"
                                    },
                                    {
                                        id: "performance",
                                        label: "Performance",
                                        icon: "bolt"
                                    }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: 38
                                    radius: 10
                                    property bool active: (powerProfile.value || "").trim() === modelData.id
                                    color: active ? shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.16) : (ppHover.hovered ? shell.withAlpha(shell.colors.theme_fg || "#cdd6f4", 0.06) : "transparent")
                                    border.width: 1
                                    border.color: active ? shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.4) : shell.withAlpha(shell.colors.theme_border || "#45475a", 0.25)
                                    HoverHandler {
                                        id: ppHover
                                    }
                                    RowLayout {
                                        anchors.centerIn: parent
                                        spacing: 6
                                        Text {
                                            text: modelData.icon
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 14
                                            color: active ? (shell.colors.theme_accent || "#89b4fa") : (shell.colors.theme_fg_muted || "#9aa1b7")
                                        }
                                        Text {
                                            text: modelData.label
                                            font.pixelSize: 10
                                            font.weight: active ? 700 : 500
                                            color: active ? (shell.colors.theme_fg || "#cdd6f4") : shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.9)
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.setPowerProfile(modelData.id)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
