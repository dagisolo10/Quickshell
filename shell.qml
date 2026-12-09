import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "components"

PanelWindow {
    id: shell

    property int shellHeight: 36
    property int maxExpandedHeight: 640

    property int animSpeed: 500
    property string active: "none" // "none" | "themes" | "controlCenter" | "network"
    property bool dismissAreaEnabled: shell.active !== "none"

    // Splits one line of `nmcli -t` output on unescaped ":" and
    // unescapes "\:" and "\\" (so SSIDs containing colons survive).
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

    // `nmcli -t -f NAME,TYPE connection show` -> { profileName: true } for Wi-Fi profiles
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
            // IN-USE:SSID:SIGNAL:SECURITY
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

            // same SSID can show up on several access points: keep the connected / strongest one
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

        // saved networks that aren't in range right now (so they can still be forgotten)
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

        // groups: Known (saved + in range) -> Other (never connected) -> Out of Range (saved, not nearby)
        // Signal is bucketed to 10% steps and ties go alphabetical, so rows don't shuffle on tiny signal jitter.
        const rank = g => g === "Known Networks" ? 0 : g === "Other Networks" ? 1 : 2;
        out.sort((a, b) => (rank(a.group) - rank(b.group)) || (b.connected - a.connected) || (Math.round(b.signal / 10) - Math.round(a.signal / 10)) || a.ssid.localeCompare(b.ssid));

        return out.slice(0, 20);
    }

    IpcHandler {
        target: "theme"
        function toggle(): void {
            shell.active = shell.active === "themes" ? "none" : "themes";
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

    Themes {
        id: theme
    }

    anchors {
        top: true
        left: true
        right: true
    }

    margins {
        top: 6
    }

    WlrLayershell.keyboardFocus: shell.dismissAreaEnabled ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: Region {
        item: shell.dismissAreaEnabled ? dismissRegion : pill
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

    Rectangle {
        id: pill

        clip: true
        color: "#040e0d"

        function targetRadius() {
            switch (shell.active) {
            case "themes":
                return 24;
            case "controlCenter":
                return 20;
            case "network":
                return 20;
            default:
                return 16;
            }
        }

        function targetWidth() {
            switch (shell.active) {
            case "themes":
                return themeSwitcher.preferredWidth;
            case "controlCenter":
                return controlCenter.preferredWidth;
            case "network":
                return wifiNetworkView.preferredWidth;
            default:
                return clockItem.implicitWidth;
            }
        }

        function targetHeight() {
            switch (shell.active) {
            case "themes":
                return themeSwitcher.preferredHeight;
            case "controlCenter":
                return controlCenter.preferredHeight;
            case "network":
                return wifiNetworkView.preferredHeight;
            default:
                return clockItem.implicitHeight;
            }
        }

        radius: targetRadius()
        implicitWidth: targetWidth()
        implicitHeight: targetHeight()

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter

        Clock {
            id: clockItem
        }

        ThemeSwitcher {
            id: themeSwitcher
        }

        ControlCenter {
            id: controlCenter
        }

        Network {
            id: wifiNetworkView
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
}
