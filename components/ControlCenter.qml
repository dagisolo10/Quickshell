import QtQuick
import Quickshell.Io

Item {
    id: root

    width: pill.width
    height: pill.height
    anchors.centerIn: pill

    visible: opacity > 0.01
    onDismissed: shell.active = "none"
    opacity: shell.active === "controlCenter" ? 1 : 0

    Behavior on opacity {
        NumberAnimation {
            duration: shell.active === "controlCenter" ? 320 : 160
            easing.type: shell.active === "controlCenter" ? Easing.OutQuint : Easing.OutCubic
        }
    }

    signal dismissed

    readonly property real preferredWidth: Math.min(480, shell.width * 0.4)
    readonly property real preferredHeight: 12 + brightness.y + brightness.height + 12

    property bool active: shell.active === "controlCenter"
    readonly property int gap: 10
    readonly property int padH: 12
    readonly property real unitWidth: (availWidth - gap * 2) / 3
    readonly property real availWidth: Math.max(0, width - padH * 2)

    // * Wifi-Network
    readonly property string netName: (net.value || "").trim()
    readonly property bool wifiOn: (wifiRadio.value || "").trim() === "enabled"
    readonly property bool netConnected: netName !== "" && netName !== "Disconnected"
    readonly property string netLabel: !wifiOn ? "Off" : (netConnected ? netName : "Not connected")

    // * Volume
    property int queriedVolume: 0
    property int pendingVolume: -1
    property int optimisticVolume: -1
    property bool queriedMuted: false
    property bool applyingVolume: false

    readonly property int volPct: Math.max(0, Math.min(100, queriedVolume))
    readonly property bool volMuted: queriedMuted
    readonly property int shownVolume: optimisticVolume >= 0 ? optimisticVolume : volPct

    onActiveChanged: {
        if (active) {
            refreshVolume();
        }
    }

    onVolPctChanged: {
        if (optimisticVolume >= 0 && Math.abs(volPct - optimisticVolume) <= 1)
            optimisticVolume = -1;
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
        // Dragging the slider is also an explicit "make sound" gesture.
        volSetProc.command = ["sh", "-c", "wpctl set-volume @DEFAULT_AUDIO_SINK@ " + value + "% && wpctl set-mute @DEFAULT_AUDIO_SINK@ 0"];
        volSetProc.running = true;
    }

    function spanWidth(span) {
        return span <= 0 ? 0 : (unitWidth * span) + (gap * (span - 1));
    }

    function toggleWifi() {
        wifiToggleProc.command = ["nmcli", "radio", "wifi", root.wifiOn ? "off" : "on"];
        wifiToggleProc.running = true;
        wifiPollTimer.restart();
    }

    // Event-driven PipeWire/Pulse audio watcher (zero polling)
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

        onExited: restartTimer.start()
    }

    Timer {
        id: restartTimer
        repeat: false
        interval: 1500
        onTriggered: audioWatchProc.running = true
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

    Timer {
        id: volSettleTimer
        interval: 900
        onTriggered: root.optimisticVolume = -1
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

    Item {
        anchors.fill: parent
        anchors.topMargin: 14
        anchors.leftMargin: root.padH
        anchors.rightMargin: root.padH

        // * Header
        Item {
            id: header
            height: 24
            width: parent.width

            IconButton {
                fg: theme.fg
                glyph: "\uf060"
                onClicked: root.dismissed()
            }

            Text {
                color: theme.fg
                font.weight: 600
                font.pixelSize: 15
                anchors.leftMargin: 40
                text: "Control Center"
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        // * Wi-Fi / Audio (3-col grid: 1 span + 2 span)
        Row {
            id: rowA
            height: 46
            spacing: root.gap
            width: parent.width
            anchors.topMargin: 12
            anchors.top: header.bottom

            ControlTile {
                on: wifiOn
                icon: "\uf1eb"
                title: "Wi-Fi"
                subtitle: netLabel
                height: parent.height
                width: root.spanWidth(1)
                iconToggle: toggleWifi
                openAction: () => {
                    if (!wifiOn) {
                        toggleWifi();
                    }

                    shell.active = "network";
                }
            }

            ControlTile {
                id: audio
                on: true
                icon: "\uf028"
                title: "Audio"
                height: parent.height
                width: root.spanWidth(2)
                subtitle: "Raptor Lake-P/U/H cAVS HDMI / DisplayPort 1"

                iconToggle: () => audio.on = !audio.on
            }
        }

        // * Bluetooth / Peace / Night light (3-col grid: 1 + 1 + 1)
        Row {
            id: rowB
            height: 44
            spacing: root.gap
            width: parent.width
            anchors.topMargin: 12
            anchors.top: rowA.bottom

            ControlTile {
                id: bt
                on: false
                icon: "\uf294"
                subtitle: "Off"
                title: "Bluetooth"
                height: parent.height
                width: root.spanWidth(1)

                iconToggle: () => bt.on = !bt.on
            }

            ControlTile {
                id: peace
                on: true
                icon: "\uf7b6"
                title: "Peace"
                subtitle: "On"
                height: parent.height
                width: root.spanWidth(1)

                iconToggle: () => peace.on = !peace.on
            }

            ControlTile {
                id: nightLight
                on: true
                icon: "\uf186"
                subtitle: "On"
                title: "Night Light"
                height: parent.height
                width: root.spanWidth(1)

                iconToggle: () => nightLight.on = !nightLight.on
            }
        }

        // * Volume
        LevelSlider {
            id: volume
            width: parent.width
            anchors.topMargin: 12
            anchors.top: rowB.bottom
            level: root.shownVolume / 100
            onLevelChangedByUser: value => root.setVolume(value * 100)
            icon: root.volMuted ? "\uf6a9" : (root.shownVolume < 50 ? "\uf027" : "\uf028")
        }

        // * Brightness
        LevelSlider {
            id: brightness
            level: 0.44
            icon: "\uf185"
            width: parent.width
            anchors.topMargin: 12
            anchors.top: volume.bottom
        }
    }
}
