import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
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
        // Keep the expanded panel fully on screen: tall settings drawers nudge
        // the panel up instead of running past the bottom edge.
        y: Math.max(4, Math.min(11, root.height - height - 4))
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

                MediaTile {
                    Layout.columnSpan: 2
                    Layout.fillWidth: true
                    Layout.minimumHeight: 132
                    shell: root.shell
                    player: root.player
                }

                WorkspacesTile {
                    Layout.columnSpan: 2
                    Layout.fillWidth: true
                    Layout.minimumHeight: 132
                    shell: root.shell
                }

                SoundTile {
                    Layout.fillWidth: true
                    shell: root.shell
                    volume: root.shownVolume
                    muted: root.volMuted
                    onClicked: root.openSettings("sound")
                    onVolumeRequested: percent => root.setVolume(percent)
                }

                BatteryTile {
                    Layout.fillWidth: true
                    shell: root.shell
                    percent: root.batPct
                    charging: root.batRaw === "charging"
                    status: root.batStatus
                    onClicked: root.openSettings("battery")
                }

                BluetoothTile {
                    Layout.fillWidth: true
                    shell: root.shell
                    adapterOn: root.btOn
                    value: root.btLabel
                    onClicked: root.openSettings("bluetooth")
                }

                NetworkTile {
                    Layout.fillWidth: true
                    shell: root.shell
                    wifiOn: root.wifiOn
                    connected: root.netConnected
                    value: root.netLabel
                    onClicked: root.openSettings("network")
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
                    SoundDrawer {
                        Layout.fillWidth: true
                        visible: root.settingsKind === "sound"
                        shell: root.shell
                        muted: root.volMuted
                        sinksText: sinks.value + ""
                        defaultSinkText: defaultSink.value + ""
                        onToggleMuteRequested: root.toggleMute()
                        onSinkSelected: name => root.setDefaultSink(name)
                    }

                    // NETWORK
                    NetworkDrawer {
                        Layout.fillWidth: true
                        visible: root.settingsKind === "network"
                        shell: root.shell
                        wifiOn: root.wifiOn
                        listText: wifiList.value + ""
                        onToggleRequested: root.toggleWifi()
                        onConnectRequested: ssid => root.connectWifi(ssid)
                        onDisconnectRequested: root.disconnectWifi()
                    }

                    // BLUETOOTH
                    BluetoothDrawer {
                        Layout.fillWidth: true
                        visible: root.settingsKind === "bluetooth"
                        shell: root.shell
                        adapterOn: root.btOn
                        devicesText: btDevices.value + ""
                        onToggleRequested: root.toggleBt()
                        onDeviceToggled: (mac, connected) => root.connectBt(mac, connected)
                    }

                    // BATTERY / POWER
                    PowerDrawer {
                        Layout.fillWidth: true
                        visible: root.settingsKind === "battery"
                        shell: root.shell
                        profile: powerProfile.value + ""
                        onProfileRequested: profile => root.setPowerProfile(profile)
                    }
                }
            }
        }
    }
}
