import QtQuick
import Quickshell
import Quickshell.Io
import QtQuick.Layouts

PanelWindow {
    id: shell

    property int themeRevision: 0
    function withAlpha(col, a) {
        if (!col)
            return Qt.rgba(1, 1, 1, a);
        var c = Qt.color(col);
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    readonly property var batParts: (bat.value || "").trim().split(/\r?\n/)
    readonly property string batRaw: (batParts[0] || "").trim().toLowerCase()
    readonly property bool charging: batRaw === "charging"

    readonly property string btState: (bt.value || "").trim()
    readonly property bool btConnected: btState !== "" && btState !== "off" && btState !== "on"

    readonly property string netName: (net.value || "").trim()
    readonly property bool wifiOn: (wifiRadio.value || "").trim() === "enabled"
    readonly property bool wifiConnected: wifiOn && netName !== "" && netName !== "Disconnected"

    FileView {
        id: themeCss
        watchChanges: true
        path: "/home/ayakashi/.local/state/omarchy/current/theme/waybar.css"
        onFileChanged: {
            themeCss.reload();
            shell.themeRevision += 1;
        }
        onLoadFailed: error => console.warn("Failed to load waybar.css:", error)
    }

    readonly property var colors: {
        void (shell.themeRevision);
        const raw = themeCss.text();

        const map = {};
        const regEx = /@define-color\s+([a-zA-Z0-9_-]+)\s+(#[0-9a-fA-F]{3,8})\s*;/g;

        let m;
        while ((m = regEx.exec(raw)) !== null) {
            map[m[1]] = m[2];
        }

        map.theme_good = "#30d158";

        return map;
    }

    anchors {
        top: true
        left: true
        right: true
    }

    margins {
        top: 8
    }

    implicitHeight: 36
    color: "transparent"

    RowLayout {
        id: centerGroup
        spacing: 8
        anchors.centerIn: parent

        Pill {
            id: clockPill
            fontWeight: 600
            fontFamily: "Font Awesome"
            scale: themeSwitcher.open || dashboard.open ? 1.05 : 1.0
            opacity: themeSwitcher.open || dashboard.open ? 0.0 : 1.0
            label: Qt.formatDateTime(clock.date, "hh:mm AP")

            Behavior on opacity {
                NumberAnimation {
                    duration: 130
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: 240
                    easing.type: Easing.OutCubic
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: themeSwitcher.toggle()
            }
        }

        SystemClock {
            id: clock
            precision: SystemClock.Minutes
        }
    }

    Row {
        spacing: 6
        anchors.rightMargin: 18
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: shell.charging || shell.wifiConnected || shell.btConnected || iosFeed.count > 0

        Rectangle {
            width: 6
            height: 6
            radius: 3
            visible: shell.charging
            anchors.verticalCenter: parent.verticalCenter
            color: shell.colors.theme_good || "#30d158"
        }

        Rectangle {
            width: 6
            height: 6
            radius: 3
            visible: shell.wifiConnected
            anchors.verticalCenter: parent.verticalCenter
            color: shell.colors.theme_accent || "#89b4fa"
        }

        Rectangle {
            width: 6
            height: 6
            radius: 3
            visible: shell.btConnected
            anchors.verticalCenter: parent.verticalCenter
            color: shell.colors.theme_warn || "#f9e2af"
        }

        Item {
            width: 12
            height: 12
            visible: iosFeed.count > 0
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
                id: iosDot
                anchors.centerIn: parent
                width: 6
                height: 6
                radius: 3
                color: shell.colors.theme_bad || "#d88d91"
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: iosPanel.toggle()
            }
        }
    }

    // Briefly bloom the unread dot when a notification lands.
    SequentialAnimation {
        id: iosPulse
        NumberAnimation {
            target: iosDot
            property: "scale"
            from: 1
            to: 2.4
            duration: 200
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: iosDot
            property: "scale"
            from: 2.4
            to: 1
            duration: 300
            easing.type: Easing.OutCubic
        }
    }

    Connections {
        target: iosFeed
        function onReceived(item) {
            iosPulse.restart();
        }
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

    IpcHandler {
        target: "theme"

        function toggle(): void {
            themeSwitcher.toggle();
        }

        function show(): void {
            themeSwitcher.show();
        }

        function hide(): void {
            themeSwitcher.hide();
        }
    }

    IpcHandler {
        target: "controlCenter"

        function toggle(): void {
            dashboard.toggle();
        }

        function show(): void {
            dashboard.show();
        }

        function hide(): void {
            dashboard.hide();
        }
    }

    IpcHandler {
        target: "notifications"

        function toggle(): void {
            iosPanel.toggle();
        }

        function show(): void {
            iosPanel.show();
        }

        function hide(): void {
            iosPanel.hide();
        }

        function preview(): void {
            iosFeed.preview();
            iosPanel.show();
        }

        function clear(): void {
            iosFeed.clearAll();
        }
    }

    ThemeSwitcher {
        id: themeSwitcher
        shell: shell
    }

    Dashboard {
        id: dashboard
        shell: shell
    }

    IosNotifications {
        id: iosFeed
    }

    IosNotificationsPanel {
        id: iosPanel
        shell: shell
        feed: iosFeed
    }
}
