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
            scale: themeSwitcher.open || dashboard.open ? 0.9 : 1.0
            opacity: themeSwitcher.open || dashboard.open ? 0.0 : 1.0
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

    IpcHandler {
        target: "dashboard"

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

    ThemeSwitcher {
        id: themeSwitcher
        shell: shell
    }

    Dashboard {
        id: dashboard
        shell: shell
    }
}
