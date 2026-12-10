import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Quickshell.Widgets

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

    // * Local toggle state (same behaviour as before, not yet wired to system)
    property bool btOn: false
    property bool peaceOn: true
    property bool nightLightOn: true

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

    // * Battery status shown in the header
    readonly property string batteryLabel: {
        const lines = (bat.value || "").trim().split("\n");
        const status = (lines[0] || "").trim();
        const capacity = (lines[1] || "").trim();
        if (!capacity)
            return "";
        return capacity + "%" + (status === "Charging" ? " ↑" : "");
    }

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

            Rectangle {
                width: 24
                height: 24
                radius: 12
                color: backHover.hovered ? theme.withAlpha(theme.fg, 0.1) : theme.withAlpha(theme.fg, 0.05)

                Behavior on color {
                    ColorAnimation {
                        duration: 140
                    }
                }

                Text {
                    text: "\uf060"
                    font.family: "Font Awesome 7 Free Solid"
                    font.pixelSize: 11
                    anchors.centerIn: parent
                    color: theme.withAlpha(theme.fg, 0.8)
                }

                HoverHandler {
                    id: backHover
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.dismissed()
                }
            }

            Text {
                text: "Control Center"
                font.family: "SF Mono"
                font.pixelSize: 15
                font.weight: 700
                color: theme.fg
            }

            Item {
                Layout.fillWidth: true
            }

            Text {
                text: root.batteryLabel
                font.family: "SF Mono"
                font.pixelSize: 10
                font.weight: 600
                color: theme.withAlpha(theme.fg, 0.4)
            }
        }

        // * Wi-Fi hero card with the current wallpaper blending in
        Rectangle {
            id: hero
            Layout.fillWidth: true
            Layout.preferredHeight: 84
            radius: 16
            color: theme.bg

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: shell.active = "network"
            }

            ClippingRectangle {
                anchors.fill: parent
                radius: hero.radius
                color: "transparent"
                visible: root.wallpaperPath !== ""

                Image {
                    id: heroImage
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    width: parent.width * 0.64
                    source: root.wallpaperPath ? ("file://" + root.wallpaperPath) : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    sourceSize.width: 640
                    sourceSize.height: 260
                }

                Rectangle {
                    anchors.fill: heroImage
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop {
                            position: 0.0
                            color: theme.bg
                        }
                        GradientStop {
                            position: 0.18
                            color: theme.withAlpha(theme.bg, 0.65)
                        }
                        GradientStop {
                            position: 0.55
                            color: theme.withAlpha(theme.bg, 0.0)
                        }
                        GradientStop {
                            position: 0.82
                            color: theme.withAlpha(theme.bg, 0.0)
                        }
                        GradientStop {
                            position: 1.0
                            color: theme.withAlpha(theme.bg, 0.55)
                        }
                    }
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 14

                Rectangle {
                    width: 34
                    height: 34
                    radius: 17
                    color: root.wifiOn ? theme.withAlpha(theme.accent, 0.18) : theme.withAlpha(theme.fg, 0.06)

                    Behavior on color {
                        ColorAnimation {
                            duration: 200
                        }
                    }

                    Text {
                        text: "\uf1eb"
                        font.family: "Font Awesome 7 Free Solid"
                        font.pixelSize: 14
                        anchors.centerIn: parent
                        color: root.wifiOn ? theme.accent : theme.withAlpha(theme.fg, 0.7)
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleWifi()
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.maximumWidth: hero.width * 0.55
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 1

                    Text {
                        text: "Wi-Fi"
                        font.family: "SF Mono"
                        font.pixelSize: 10
                        font.letterSpacing: -0.2
                        color: theme.withAlpha(theme.fg, 0.5)
                    }

                    Text {
                        text: root.netLabel
                        font.family: "SF Mono"
                        font.pixelSize: 15
                        font.weight: 700
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        color: theme.fg
                    }

                    Text {
                        text: !root.wifiOn ? "Off" : (root.netConnected ? "Connected" : "Not connected")
                        font.family: "SF Mono"
                        font.pixelSize: 10
                        color: root.wifiOn ? theme.withAlpha(theme.accent, 0.9) : theme.withAlpha(theme.fg, 0.45)
                    }
                }

                Item {
                    Layout.fillWidth: true
                }

                Text {
                    text: "\uf054"
                    font.family: "Font Awesome 7 Free Solid"
                    font.pixelSize: 11
                    color: theme.withAlpha(theme.fg, 0.5)
                }
            }
        }

        // * Quick toggles
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 68
            spacing: root.gap

            ControlTile {
                Layout.fillWidth: true
                Layout.preferredHeight: 68
                icon: "\uf294"
                title: "Bluetooth"
                subtitle: root.btOn ? "On" : "Off"
                on: root.btOn
                onClicked: root.btOn = !root.btOn
            }

            ControlTile {
                Layout.fillWidth: true
                Layout.preferredHeight: 68
                icon: "\uf7b6"
                title: "Peace"
                subtitle: root.peaceOn ? "On" : "Off"
                on: root.peaceOn
                onClicked: root.peaceOn = !root.peaceOn
            }

            ControlTile {
                Layout.fillWidth: true
                Layout.preferredHeight: 68
                icon: "\uf186"
                title: "Night Light"
                subtitle: root.nightLightOn ? "On" : "Off"
                on: root.nightLightOn
                onClicked: root.nightLightOn = !root.nightLightOn
            }
        }

        // * Volume
        LevelSlider {
            Layout.fillWidth: true
            Layout.preferredHeight: 52
            label: "Volume"
            icon: root.volMuted ? "\uf6a9" : (root.shownVolume < 50 ? "\uf027" : "\uf028")
            level: root.shownVolume / 100
            onLevelChangedByUser: value => root.setVolume(value * 100)
        }

        // * Brightness
        LevelSlider {
            Layout.fillWidth: true
            Layout.preferredHeight: 52
            label: "Brightness"
            icon: "\uf185"
            level: root.shownBrightness / 100
            onLevelChangedByUser: value => root.setBrightness(value * 100)
        }
    }
}
