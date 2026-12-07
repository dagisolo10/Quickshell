import QtQuick
import Quickshell
import Quickshell.Io
import QtQuick.Layouts
import Quickshell.Hyprland

PanelWindow {
    id: shell

    property int themeRevision: 0
    function withAlpha(col, a) {
        if (!col)
            return Qt.rgba(1, 1, 1, a);
        var c = Qt.color(col);
        return Qt.rgba(c.r, c.g, c.b, a);
    }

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

    Poller {
        id: vol
        interval: 100
        command: "wpctl get-volume @DEFAULT_AUDIO_SINK@ | awk '{printf\"%d\", $2*100}'"
    }

    Poller {
        id: bat
        interval: 30000
        command: "sh -c 'cat /sys/class/power_supply/BAT0/status /sys/class/power_supply/BAT0/capacity'"
    }

    Poller {
        id: bt
        interval: 5000
        command: "bluetoothctl show | grep -q 'Powered: yes' || { echo \"off\"; exit 0; }; dev=$(bluetoothctl devices Connected 2>/dev/null | head -n1 | cut -d' ' -f3-); echo \"${dev:-on}\""
    }

    Poller {
        id: net
        interval: 5000
        command: "nmcli -t -f NAME,TYPE connection show --active | awk -F: '$2 != \"bridge\" && $2 != \"loopback\" && $1 !~ /^br-/ && $1 != \"lo\" {print $1; exit}' | { IFS= read -r n; echo \"${n:-Disconnected}\"; }"
    }

    RowLayout {
        spacing: 8
        anchors.leftMargin: 12
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter

        Media {}
    }

    RowLayout {
        id: centerGroup
        spacing: 8
        anchors.centerIn: parent

        Pill {
            id: clockPill
            fontWeight: 600
            fontFamily: "Font Awesome"
            scale: themeSwitcher.open ? 0.9 : 1.0
            opacity: themeSwitcher.open ? 0.0 : 1.0
            label: Qt.formatDateTime(clock.date, "hh:mm AP")

            Behavior on opacity {
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: 180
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

    ThemeSwitcher {
        id: themeSwitcher
        shell: shell
    }

    RowLayout {
        spacing: 8
        anchors.rightMargin: 12
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter

        Pill {
            readonly property int volPct: parseInt(vol.value, 10)
            icon: {
                if (isNaN(volPct) || volPct <= 0)
                    return "volume_mute";
                if (volPct <= 50)
                    return "volume_down";
                return "volume_up";
            }
            iconColor: {
                if (isNaN(volPct) || volPct <= 0) {
                    return shell.colors.theme_fg_muted;
                }
                return shell.colors.theme_accent;
            }
            label: vol.value + "%"
        }
        Pill {
            readonly property var _parts: (bat.value || "").trim().split(/\r?\n/)
            readonly property string _rawStatus: (_parts[0] || "").trim().toLowerCase()
            readonly property int _pct: parseInt((_parts[1] ?? _parts[0] ?? "0").trim(), 10)
            readonly property string _status: (_rawStatus === "full" || _pct >= 100) ? "charged" : (_rawStatus === "charging") ? "charging" : (_pct <= 15) ? "low" : (_rawStatus || "unknown")

            label: _pct + "%"
            maxLabelWidth: 96
            icon: {
                if (isNaN(_pct))
                    return "battery_android_alert";
                if (_rawStatus === "charging")
                    return "battery_charging_full";
                if (_pct <= 0)
                    return "battery_android_0";
                if (_pct <= 15)
                    return "battery_android_1";
                if (_pct <= 30)
                    return "battery_android_2";
                if (_pct <= 45)
                    return "battery_android_3";
                if (_pct <= 60)
                    return "battery_android_4";
                if (_pct <= 80)
                    return "battery_android_5";
                if (_pct < 95)
                    return "battery_android_6";
                return "battery_android_full";
            }
            iconColor: {
                if (isNaN(_pct) || _pct <= 15)
                    return shell.colors.theme_bad;
                if (_rawStatus === "charging" || _rawStatus === "full" || _pct >= 100)
                    return shell.colors.theme_good;
                if (_rawStatus === "discharging")
                    return shell.colors.theme_bg_muted;
                if (_pct <= 30)
                    return shell.colors.theme_warn;
                return shell.colors.theme_fg;
            }
        }
        Pill {
            // label: bt.value
            maxLabelWidth: 48
            icon: "bluetooth"
            textColor: {
                const value = bt.value.trim();
                return value === "on" ? shell.colors.theme_accent : value === "off" ? shell.colors.theme_fg_muted : shell.colors.theme_good;
            }
            iconColor: {
                const value = bt.value.trim();
                return value === "on" ? shell.colors.theme_accent : value === "off" ? shell.colors.theme_fg_muted : shell.colors.theme_good;
            }
        }
        Pill {
            maxLabelWidth: 64
            // label: net.value.trim() === "Disconnected" ? "" : net.value.trim()
            icon: net.value.trim() === "Disconnected" ? "android_wifi_3_bar_off" : "android_wifi_3_bar"
            textColor: net.value.trim() !== "Disconnected" ? shell.colors.theme_good : shell.colors.theme_bad
            iconColor: net.value.trim() !== "Disconnected" ? shell.colors.theme_good : shell.colors.theme_bad
        }
    }
}
