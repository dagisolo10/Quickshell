import QtQuick
import Quickshell
import "components"
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris

PanelWindow {
    id: shell

    property int shellHeight: 36
    property int maxExpandedHeight: 640

    property int animSpeed: 600
    property string active: "none"
    // "none"
    // "network" | "bluetooth" | "expanded"
    // "themes" | "wallpapers" | "controlCenter"
    // "power" | "powerButtons" | "appLauncher"
    property bool dismissAreaEnabled: shell.active !== "none" // ! comment
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null

    function splitTerse(line) {
        const out = [];
        let cur = "";
        for (let i = 0; i < line.length; i++) {
            const c = line[i];
            if (c === "\\" && i + 1 < line.length) {
                cur += line[i + 1];
                i++;
            } else if (c === ":") {
                out.push(cur);
                cur = "";
            } else {
                cur += c;
            }
        }
        out.push(cur);
        return out;
    }

    function parseKnown(text) {
        const names = {};
        const lines = (text || "").split(/\n/);
        for (const line of lines) {
            if (line.trim() === "") {
                continue;
            }
            const p = splitTerse(line);
            const type = p[p.length - 1];
            if (type === "802-11-wireless" || type === "wifi") {
                names[p.slice(0, -1).join(":")] = true;
            }
        }
        return names;
    }

    function parseWifi(text, knownText) {
        const known = parseKnown(knownText);
        const lines = (text || "").trim().split(/\n/).filter(l => l.trim() !== "");
        const best = {};

        for (const line of lines) {
            const p = splitTerse(line);
            if (p.length < 4) {
                continue;
            }
            const inUse = p[0] === "*";
            const security = p[p.length - 1];
            const signal = parseInt(p[p.length - 2], 10) || 0;
            const ssid = p.slice(1, p.length - 2).join(":").trim();
            if (!ssid) {
                continue;
            }

            const prev = best[ssid];
            if (prev && (prev.connected || (!inUse && prev.signal >= signal))) {
                continue;
            }

            const isKnown = !!known[ssid] || inUse;
            best[ssid] = {
                ssid: ssid,
                inRange: true,
                signal: signal,
                known: isKnown,
                connected: inUse,
                security: security || "Open",
                secured: security !== "" && security !== "--",
                group: isKnown ? "Known Networks" : "Other Networks"
            };
        }

        const out = Object.keys(best).map(k => best[k]);

        for (const name in known) {
            if (!best[name]) {
                out.push({
                    ssid: name,
                    signal: 0,
                    known: true,
                    security: "",
                    inRange: false,
                    secured: false,
                    connected: false,
                    group: "Out of Range"
                });
            }
        }

        const rank = g => g === "Known Networks" ? 0 : g === "Other Networks" ? 1 : 2;
        out.sort((a, b) => (rank(a.group) - rank(b.group)) || (b.connected - a.connected) || (Math.round(b.signal / 10) - Math.round(a.signal / 10)) || a.ssid.localeCompare(b.ssid));

        return out.slice(0, 20);
    }

    function toggle(active: string): void {
        shell.active = shell.active === active ? "none" : active;
    }

    IpcHandler {
        target: "theme"
        function toggle(): void {
            shell.active = shell.active === "themes" ? "none" : "themes";
        }
    }

    IpcHandler {
        target: "wallpaper"
        function toggle(): void {
            shell.active = shell.active === "wallpapers" ? "none" : "wallpapers";
        }
    }

    IpcHandler {
        target: "controlCenter"
        function toggle(): void {
            shell.active = shell.active === "controlCenter" ? "none" : "controlCenter";
        }
    }

    IpcHandler {
        target: "network"
        function toggle(): void {
            shell.active = shell.active === "network" ? "none" : "network";
        }
    }

    IpcHandler {
        target: "bluetooth"
        function toggle(): void {
            shell.active = shell.active === "bluetooth" ? "none" : "bluetooth";
        }
    }

    IpcHandler {
        target: "powerButtons"
        function toggle(): void {
            shell.active = shell.active === "powerButtons" ? "none" : "powerButtons";
        }
    }

    IpcHandler {
        target: "appLauncher"
        function toggle(): void {
            shell.active = shell.active === "appLauncher" ? "none" : "appLauncher";
        }
    }

    Themes {
        id: theme
    }

    IosNotifications {
        id: iosFeed
    }

    anchors {
        top: true
        left: true
        right: true
    }

    margins {
        top: 6
        left: 18
        right: 18
    }

    WlrLayershell.keyboardFocus: shell.dismissAreaEnabled ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: Region {
        item: shell.dismissAreaEnabled ? dismissRegion : pill
        regions: [
            Region {
                item: wsPill
            },
            Region {
                item: statusRow
            }
        ]
    }

    Item {
        id: dismissRegion
        z: -1
        anchors.fill: parent

        MouseArea {
            anchors.fill: parent
            onClicked: shell.active = "none"
            enabled: shell.dismissAreaEnabled
        }
    }

    color: "transparent"
    exclusiveZone: shell.shellHeight
    implicitHeight: shell.maxExpandedHeight

    Item {
        id: topBar
        anchors.top: parent.top
        height: shell.shellHeight
        anchors.left: parent.left
        anchors.right: parent.right
    }

    Rectangle {
        id: wsPill
        height: 24
        parent: topBar
        radius: width / 2
        color: theme.bgAlt
        anchors.left: parent.left
        width: ws.implicitWidth + 24
        anchors.verticalCenter: parent.verticalCenter

        Workspaces {
            id: ws
            anchors.centerIn: parent
        }
    }

    Rectangle {
        id: pill

        clip: true
        color: "#040e0d"
        anchors.horizontalCenter: parent.horizontalCenter

        function targetWidth() {
            switch (shell.active) {
            case "themes":
                return themeSwitcher.preferredWidth;
            case "wallpapers":
                return wallpapersView.preferredWidth;
            case "controlCenter":
                return controlCenter.preferredWidth;
            case "network":
                return wifiNetworkView.preferredWidth;
            case "bluetooth":
                return bluetoothView.preferredWidth;
            case "expanded":
                return expanded.preferredWidth;
            case "power":
                return powerSettings.preferredWidth;
            case "powerButtons":
                return powerButtons.preferredWidth;
            case "appLauncher":
                return appLauncher.preferredWidth;
            default:
                return clockItem.implicitWidth;
            }
        }

        function targetHeight() {
            switch (shell.active) {
            case "themes":
                return themeSwitcher.preferredHeight;
            case "wallpapers":
                return wallpapersView.preferredHeight;
            case "controlCenter":
                return controlCenter.preferredHeight;
            case "network":
                return wifiNetworkView.preferredHeight;
            case "bluetooth":
                return bluetoothView.preferredHeight;
            case "expanded":
                return expanded.preferredHeight;
            case "power":
                return powerSettings.preferredHeight;
            case "powerButtons":
                return powerButtons.preferredHeight;
            case "appLauncher":
                return appLauncher.preferredHeight;
            default:
                return clockItem.implicitHeight;
            }
        }

        radius: 24
        implicitWidth: targetWidth()
        implicitHeight: targetHeight()

        Clock {
            id: clockItem
        }

        ThemeSwitcher {
            id: themeSwitcher
        }

        WallpaperSwitcher {
            id: wallpapersView
        }

        ControlCenter {
            id: controlCenter
        }

        Network {
            id: wifiNetworkView
        }

        BluetoothPanel {
            id: bluetoothView
        }

        Expanded {
            id: expanded
        }

        PowerSettings {
            id: powerSettings
        }

        PowerButtons {
            id: powerButtons
        }

        AppLauncher {
            id: appLauncher
        }

        Poller {
            id: mediaPoller
            interval: 2000
            command: "playerctl metadata --format '{{status}}\x1f{{title}}\x1f{{artist}}\x1f{{mpris:artUrl}}' 2>/dev/null || true"
        }

        Poller {
            id: net
            interval: 5000
            command: "nmcli -t -f NAME,TYPE connection show --active 2>/dev/null | awk -F: '$2 != \"bridge\" && $2 != \"loopback\" && $1 !~ /^br-/ && $1 != \"lo\" {print $1; exit}' | { IFS= read -r n; echo \"${n:-Disconnected}\"; }"
        }

        Poller {
            id: wifiList
            interval: 12000
            command: "nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY device wifi list --rescan no 2>/dev/null | head -n 30"
        }

        Poller {
            id: knownWifi
            interval: 12000
            command: "nmcli -t -f NAME,TYPE connection show 2>/dev/null"
        }

        Poller {
            id: wifiRadio
            interval: 5000
            command: "nmcli radio wifi 2>/dev/null || echo disabled"
        }

        Poller {
            id: bat
            interval: 5000
            command: "sh -c 'cat /sys/class/power_supply/BAT0/status /sys/class/power_supply/BAT0/capacity 2>/dev/null'"
        }

        Poller {
            id: powerPoller
            interval: 10000
            command: "powerprofilesctl get 2>/dev/null || echo balanced"
        }

        Behavior on implicitWidth {
            NumberAnimation {
                duration: shell.animSpeed
                easing.type: Easing.OutQuint
            }
        }

        Behavior on implicitHeight {
            NumberAnimation {
                duration: shell.animSpeed
                easing.type: Easing.OutQuint
            }
        }

        Behavior on radius {
            NumberAnimation {
                duration: shell.animSpeed
                easing.type: Easing.OutQuint
            }
        }
    }

    Row {
        id: statusRow
        spacing: 6
        parent: topBar
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter

        property int size: 6

        Rectangle {
            color: theme.accent
            width: statusRow.size
            height: statusRow.size
            radius: statusRow.size / 2
            visible: wifiNetworkView.wifiOn

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: shell.toggle("network")
            }
        }

        Rectangle {
            color: theme.warn
            width: statusRow.size
            height: statusRow.size
            radius: statusRow.size / 2
            visible: bluetoothView.devices.some(device => device.connected)

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: shell.toggle("bluetooth")
            }
        }

        Item {
            id: batteryDot
            property bool lowBattery: !expanded.charging && expanded.percent < 30

            width: statusRow.size * 2
            height: statusRow.size * 2
            visible: expanded.charging || batteryDot.lowBattery

            Rectangle {
                id: batteryStatus
                width: statusRow.size
                height: statusRow.size
                radius: statusRow.size / 2
                color: batteryDot.lowBattery ? theme.bad : theme.good

                MouseArea {
                    anchors.fill: parent
                    onClicked: shell.toggle("power")
                    cursorShape: Qt.PointingHandCursor
                }
            }

            SequentialAnimation {
                id: lowBatteryPulse
                loops: Animation.Infinite
                running: batteryDot.lowBattery

                property int shrinkScale: 1
                property int scaleUpSpeed: 300
                property int scaleDownSpeed: 600
                property int growScale: batteryDot.lowBattery ? 2 : 1

                // * Pause immediate scaling
                PauseAnimation {
                    duration: 100
                }

                // * Scale up
                NumberAnimation {
                    property: "scale"
                    target: batteryStatus
                    easing.type: Easing.OutCubic
                    to: lowBatteryPulse.growScale
                    from: lowBatteryPulse.shrinkScale
                    duration: lowBatteryPulse.scaleUpSpeed
                }

                // * Scale down
                NumberAnimation {
                    property: "scale"
                    target: batteryStatus
                    easing.type: Easing.OutCubic
                    from: lowBatteryPulse.growScale
                    to: lowBatteryPulse.shrinkScale
                    duration: lowBatteryPulse.scaleDownSpeed
                }
            }
        }

        Item {
            width: statusRow.size * 2
            height: statusRow.size * 2
            visible: iosFeed.count > 0

            Rectangle {
                id: iosDot
                color: theme.bad
                width: statusRow.size
                height: statusRow.size
                radius: statusRow.size / 2

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: shell.toggle("controlCenter")
                }
            }

            SequentialAnimation {
                id: iosPulse

                property int growScale: 2
                property int shrinkScale: 1
                property int scaleUpSpeed: 300
                property int scaleDownSpeed: 600

                // * Scale up
                NumberAnimation {
                    target: iosDot
                    property: "scale"
                    to: iosPulse.growScale
                    from: iosPulse.shrinkScale
                    easing.type: Easing.OutCubic
                    duration: iosPulse.scaleUpSpeed
                }

                // * Scale down
                NumberAnimation {
                    target: iosDot
                    property: "scale"
                    from: iosPulse.growScale
                    to: iosPulse.shrinkScale
                    easing.type: Easing.OutCubic
                    duration: iosPulse.scaleDownSpeed
                }
            }
        }
    }

    Connections {
        target: iosFeed
        function onReceived(item) {
            iosPulse.restart();
        }
    }
}
