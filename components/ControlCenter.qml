import QtQuick
import Quickshell
import Quickshell.Io
import QtQuick.Layouts
import Quickshell.Widgets
import Quickshell.Bluetooth

Item {
    id: root

    width: pill.width
    height: pill.height
    anchors.centerIn: pill

    visible: opacity > 0.01
    opacity: shell.active === "controlCenter" ? 1 : 0

    onDismissed: shell.active = "none"

    Behavior on opacity {
        NumberAnimation {
            duration: shell.active === "controlCenter" ? 320 : 160
            easing.type: shell.active === "controlCenter" ? Easing.OutQuint : Easing.OutCubic
        }
    }

    signal dismissed

    property bool active: shell.active === "controlCenter"

    readonly property int hPad: 18
    readonly property int vPad: 14
    readonly property int gap: 10

    readonly property real preferredWidth: Math.min(shell.width * 0.9, 520)
    readonly property real preferredHeight: root.vPad * 2 + inner.implicitHeight

    // * Wifi-Network
    readonly property string netName: (net.value || "").trim()
    readonly property bool wifiOn: (wifiRadio.value || "").trim() === "enabled"
    readonly property bool netConnected: netName !== "" && netName !== "Disconnected"
    readonly property string netLabel: !wifiOn ? "Off" : (netConnected ? netName : "Not connected")

    // * Reactive system toggle state
    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool btOn: btAdapter !== null && btAdapter.enabled
    property bool dndOn: false
    property bool nightLightOn: false

    function btDeviceLabel(device) {
        const label = String((device && (device.deviceName || device.name)) || "").trim();
        if (label === "" || /^([0-9a-f]{2}[:-]){5}[0-9a-f]{2}$/i.test(label))
            return "";
        return label;
    }

    readonly property var btConnectedNames: {
        const devices = Bluetooth.devices ? Bluetooth.devices.values : [];
        const names = [];
        for (let i = 0; i < devices.length; i++) {
            const device = devices[i];
            if (device && device.connected) {
                const label = root.btDeviceLabel(device);
                if (label !== "")
                    names.push(label);
            }
        }
        names.sort((a, b) => a.localeCompare(b));
        return names;
    }

    readonly property string btLabel: {
        if (!root.btOn) {
            return "Off";
        }
        const names = root.btConnectedNames;
        if (names.length === 0) {
            return "On";
        }
        if (names.length === 1) {
            return names[0];
        }
        return names[0] + " +" + (names.length - 1);
    }

    // * Current wallpaper for the banner blend
    property string wallpaperPath: ""

    // * Volume
    property int queriedVolume: 0
    property int pendingVolume: -1
    property int optimisticVolume: -1
    property bool queriedMuted: false
    property bool applyingVolume: false

    readonly property int volPct: Math.max(0, Math.min(100, queriedVolume))
    readonly property bool volMuted: queriedMuted
    readonly property int shownVolume: optimisticVolume >= 0 ? optimisticVolume : volPct

    // * Brightness
    property int queriedBrightness: 44
    property int pendingBrightness: -1
    property int optimisticBrightness: -1
    property bool applyingBrightness: false

    readonly property int brightPct: Math.max(0, Math.min(100, queriedBrightness))
    readonly property int shownBrightness: optimisticBrightness >= 0 ? optimisticBrightness : brightPct

    onActiveChanged: {
        if (active) {
            refreshVolume();
            refreshBrightness();
            wpPathProc.running = true;
        }
    }

    onVolPctChanged: {
        if (optimisticVolume >= 0 && Math.abs(volPct - optimisticVolume) <= 1)
            optimisticVolume = -1;
    }

    onBrightPctChanged: {
        if (optimisticBrightness >= 0 && Math.abs(brightPct - optimisticBrightness) <= 1)
            optimisticBrightness = -1;
    }

    function refreshVolume() {
        if (!volQueryProc.running) {
            volQueryProc.command = ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"];
            volQueryProc.running = true;
        }
    }

    function toggleMute() {
        muteProc.command = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"];
        muteProc.running = true;
    }

    function setVolume(percent) {
        const value = Math.max(0, Math.min(100, Math.round(percent)));
        optimisticVolume = value;
        pendingVolume = value;
        volSettleTimer.restart();
        flushVolume();
    }

    function flushVolume() {
        if (pendingVolume < 0 || applyingVolume) {
            return;
        }
        const value = pendingVolume;
        pendingVolume = -1;
        applyingVolume = true;

        volSetProc.command = ["sh", "-c", "wpctl set-volume @DEFAULT_AUDIO_SINK@ " + value + "% && wpctl set-mute @DEFAULT_AUDIO_SINK@ 0"];
        volSetProc.running = true;
    }

    function refreshBrightness() {
        if (!brightQueryProc.running) {
            brightQueryProc.command = ["sh", "-c", "printf '%s|%s' \"$(brightnessctl g)\" \"$(brightnessctl m)\""];
            brightQueryProc.running = true;
        }
    }

    function setBrightness(percent) {
        const value = Math.max(1, Math.min(100, Math.round(percent)));
        optimisticBrightness = value;
        pendingBrightness = value;
        brightSettleTimer.restart();
        flushBrightness();
    }

    function flushBrightness() {
        if (pendingBrightness < 0 || applyingBrightness) {
            return;
        }
        const value = pendingBrightness;
        pendingBrightness = -1;
        applyingBrightness = true;
        brightSetProc.command = ["brightnessctl", "s", value + "%"];
        brightSetProc.running = true;
    }

    function toggleWifi() {
        wifiToggleProc.command = ["nmcli", "radio", "wifi", root.wifiOn ? "off" : "on"];
        wifiToggleProc.running = true;
        wifiPollTimer.restart();
    }

    function toggleBt() {
        Quickshell.execDetached(["omarchy-bluetooth-power", root.btOn ? "off" : "on"]);
    }

    function syncDnd() {
        try {
            const data = JSON.parse(quietFile.text());
            root.dndOn = data.dnd === true;
        } catch (e) {
            root.dndOn = false;
        }
    }

    function toggleDnd() {
        root.dndOn = !root.dndOn;
        dndSettleTimer.restart();
        Quickshell.execDetached(["omarchy-toggle-notification-silencing"]);
    }

    function syncNightLight() {
        if (!nightLightStatusProc.running)
            nightLightStatusProc.running = true;
    }

    function toggleNightLight() {
        root.nightLightOn = !root.nightLightOn;
        Quickshell.execDetached(["omarchy-toggle-nightlight"]);
    }

    Process {
        id: audioWatchProc
        running: true
        command: ["pactl", "subscribe"]

        stdout: SplitParser {
            onRead: line => {
                if (/Event 'change' on sink\b/i.test(line) && !root.applyingVolume && root.optimisticVolume < 0) {
                    root.refreshVolume();
                }
            }
        }

        onExited: audioRestartTimer.start()
    }

    Timer {
        id: audioRestartTimer
        repeat: false
        interval: 1500
        onTriggered: audioWatchProc.running = true
    }

    Process {
        id: brightWatchProc
        running: true
        command: ["brightnessctl", "--watch"]

        stdout: SplitParser {
            onRead: () => {
                if (!root.applyingBrightness && root.optimisticBrightness < 0) {
                    root.refreshBrightness();
                }
            }
        }

        onExited: brightRestartTimer.start()
    }

    Timer {
        id: brightRestartTimer
        repeat: false
        interval: 1500
        onTriggered: brightWatchProc.running = true
    }

    Process {
        id: volQueryProc
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                const out = this.text.trim();
                const match = out.match(/Volume:\s*([0-9]*\.?[0-9]+)/i);
                if (match) {
                    const raw = parseFloat(match[1]);
                    const pct = raw <= 1.5 ? Math.round(raw * 100) : Math.round(raw);
                    root.queriedVolume = Math.max(0, Math.min(100, pct));
                }
                root.queriedMuted = /\[MUTED\]/i.test(out);
            }
        }
    }

    Process {
        id: brightQueryProc
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                const parts = this.text.trim().split("|");
                const cur = parseFloat(parts[0]);
                const max = parseFloat(parts[1]);
                if (!isNaN(cur) && !isNaN(max) && max > 0) {
                    root.queriedBrightness = Math.max(0, Math.min(100, Math.round((cur / max) * 100)));
                }
            }
        }
    }

    Process {
        id: wifiToggleProc
        running: false
    }

    // * Notification silencing lives in a small state file that the Omarchy
    //   shell keeps current, so watching it mirrors every toggle (keybinding,
    //   menu, this panel) without polling.
    FileView {
        id: quietFile
        watchChanges: true
        onLoaded: root.syncDnd()
        onTextChanged: root.syncDnd()
        onLoadFailed: root.dndOn = false
        path: Quickshell.env("HOME") + "/.local/state/omarchy/notifications/quiet.json"
        onFileChanged: {
            reload();
            root.syncDnd();
        }
    }

    // * hyprsunset exposes no change notification, so watch the nightlight
    //   toggle being executed and probe the temperature once it has finished.
    //   This keeps the tile in sync with the keybinding and menu as well.
    Process {
        id: nightLightWatchProc
        running: true
        command: ["sh", "-c", "exec inotifywait -q -m -e open --format '%f' \"$(command -v omarchy-toggle-nightlight)\""]
        stdout: SplitParser {
            onRead: {
                nightLightSettleA.restart();
                nightLightSettleB.restart();
            }
        }

        onExited: nightLightRestartTimer.start()
    }

    Timer {
        id: nightLightRestartTimer
        interval: 2000
        onTriggered: nightLightWatchProc.running = true
    }

    Timer {
        id: nightLightSettleA
        interval: 700
        onTriggered: root.syncNightLight()
    }

    Timer {
        id: nightLightSettleB
        interval: 2200
        onTriggered: root.syncNightLight()
    }

    Timer {
        id: dndSettleTimer
        interval: 1200
        onTriggered: root.syncDnd()
    }

    Process {
        id: nightLightStatusProc
        running: false
        command: ["hyprctl", "hyprsunset", "temperature"]
        Component.onCompleted: nightLightStatusProc.running = true
        stdout: StdioCollector {
            onStreamFinished: {
                const temp = parseInt(this.text.trim(), 10);
                root.nightLightOn = !isNaN(temp) && temp < 6000;
            }
        }
    }

    Process {
        id: volSetProc
        running: false
        onExited: {
            root.applyingVolume = false;
            root.refreshVolume();
            root.flushVolume();
        }
    }

    Process {
        id: muteProc
        running: false
        onExited: root.refreshVolume()
    }

    Process {
        id: brightSetProc
        running: false
        onExited: {
            root.applyingBrightness = false;
            root.refreshBrightness();
            root.flushBrightness();
        }
    }

    Process {
        id: wpPathProc
        running: false
        command: ["sh", "-c", "readlink -f ~/.local/state/omarchy/current/background 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: root.wallpaperPath = this.text.trim()
        }
    }

    Timer {
        id: volSettleTimer
        interval: 900
        onTriggered: root.optimisticVolume = -1
    }

    Timer {
        id: brightSettleTimer
        interval: 900
        onTriggered: root.optimisticBrightness = -1
    }

    Timer {
        id: wifiPollTimer
        interval: 100
        repeat: false
        onTriggered: {
            net.refresh();
            wifiList.refresh();
            wifiRadio.refresh();
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.active
        onActivated: root.dismissed()
    }

    ColumnLayout {
        id: inner
        width: root.preferredWidth - root.hPad * 2
        anchors.top: parent.top
        anchors.topMargin: root.vPad
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: root.gap

        // * Header
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 24
            spacing: 10

            IconButton {
                size: 11
                glyph: "\uf060"
                onClicked: root.dismissed()
                fg: theme.withAlpha(theme.fg, 0.8)
            }

            Text {
                color: theme.fg
                font.weight: 700
                font.pixelSize: 14
                text: "Control Center"
                font.letterSpacing: 0.2
                font.family: "Font Awesome"
            }
        }

        // * Wi-Fi hero card with the current wallpaper blending in
        Rectangle {
            id: hero
            radius: 16
            color: theme.bgAlt
            Layout.fillWidth: true
            Layout.preferredHeight: 84

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: shell.active = "network"
            }

            ClippingRectangle {
                radius: hero.radius
                color: "transparent"
                anchors.fill: parent
                visible: root.wallpaperPath !== ""

                Image {
                    id: heroImage
                    cache: true
                    asynchronous: true
                    width: parent.width * 0.9
                    sourceSize.width: 640
                    sourceSize.height: 260
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    fillMode: Image.PreserveAspectCrop
                    source: root.wallpaperPath ? ("file://" + root.wallpaperPath) : ""
                }

                Rectangle {
                    anchors.fill: heroImage
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop {
                            position: 0
                            color: theme.bgAlt
                        }
                        GradientStop {
                            position: 0.45
                            color: theme.withAlpha(theme.bgAlt, 0.82)
                        }
                        GradientStop {
                            position: 0.76
                            color: theme.withAlpha(theme.bgAlt, 0.0)
                        }
                        GradientStop {
                            position: 1.0
                            color: theme.withAlpha(theme.bg, 0.45)
                        }
                    }
                }
            }

            RowLayout {
                spacing: 0
                anchors.margins: 16
                anchors.fill: parent

                IconButton {
                    size: 15
                    padding: 20
                    glyph: "\uf1eb"
                    cornerRadius: 11
                    onClicked: root.toggleWifi()
                    bg: root.wifiOn ? theme.accent : theme.fg
                    fg: root.wifiOn ? theme.bg : theme.withAlpha(theme.fg, 0.75)
                }

                ColumnLayout {
                    spacing: 1
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    Layout.maximumWidth: hero.width * 0.55

                    Text {
                        text: "Wi-Fi"
                        font.pixelSize: 10
                        font.family: "SF Mono"
                        font.letterSpacing: -0.2
                        color: theme.withAlpha(theme.fg, 0.5)
                    }

                    Text {
                        color: theme.fg
                        font.weight: 700
                        font.pixelSize: 15
                        text: root.netLabel
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        font.family: "Font Awesome"
                    }

                    Text {
                        font.pixelSize: 10
                        font.family: "SF Mono"
                        color: root.wifiOn ? theme.accent : theme.withAlpha(theme.fg, 0.45)
                        text: !root.wifiOn ? "Off" : (root.netConnected ? "Connected" : "Not connected")
                    }
                }
            }
        }

        // * Quick toggles
        RowLayout {
            spacing: root.gap
            Layout.fillWidth: true
            // Layout.preferredHeight: 88

            ControlTile {
                on: root.btOn
                icon: "\uf294"
                openable: true
                title: "Bluetooth"
                Layout.fillWidth: true
                subtitle: root.btLabel
                onClicked: root.toggleBt()
                onOpenClicked: shell.active = "bluetooth"
            }

            ControlTile {
                icon: "\uf7b6"
                title: "Peace"
                on: root.dndOn
                Layout.fillWidth: true
                onClicked: root.toggleDnd()
                subtitle: root.dndOn ? "Silenced" : "Off"
            }

            ControlTile {
                icon: "\uf186"
                title: "Night Light"
                on: root.nightLightOn
                Layout.fillWidth: true
                onClicked: root.toggleNightLight()
                subtitle: root.nightLightOn ? "On" : "Off"
            }
        }

        // * Volume
        LevelSlider {
            muted: root.volMuted
            Layout.fillWidth: true
            level: root.shownVolume / 100
            onIconClicked: root.toggleMute()
            onLevelChangedByUser: value => root.setVolume(value * 100)
            icon: root.volMuted ? "\uf6a9" : shownVolume <= 0 ? "\uf026" : shownVolume < 50 ? "\uf027" : "\uf028"
        }

        // * Brightness
        LevelSlider {
            icon: "\uf185"
            Layout.fillWidth: true
            level: root.shownBrightness / 100
            onLevelChangedByUser: value => root.setBrightness(value * 100)
        }

        // * iOS Notifications
        Notifications {}
    }
}
