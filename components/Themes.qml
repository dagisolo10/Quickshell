import QtQuick
import Quickshell
import Quickshell.Io

FileView {
    id: theme

    watchChanges: true
    path: "/home/ayakashi/.local/state/omarchy/current/theme/waybar.css"

    property int revision: 0

    onFileChanged: {
        reload();
        theme.revision += 1;
    }
    onLoadFailed: error => console.warn("Failed to load waybar.css:", error)

    // Map of theme colors: "theme_bg" -> "bg", "theme_bg_alt" -> "bg-alt", ...
    readonly property var colors: {
        void (theme.revision);
        const raw = theme.text();

        const map = {};
        const regEx = /@define-color\s+([a-zA-Z0-9_-]+)\s+(#[0-9a-fA-F]{3,8})\s*;/g;

        let m;
        while ((m = regEx.exec(raw)) !== null) {
            let name = m[1];
            if (name.startsWith("theme_")) {
                name = name.slice(6).replace(/_/g, "-");
            }
            map[name] = m[2];
        }

        map.good = "#30d158";

        return map;
    }

    readonly property color bg: colors.bg || "#1e1e2e"
    readonly property color bgAlt: colors["bg-alt"] || "#353543"
    readonly property color fg: colors.fg || "#f5e2c5"
    readonly property color fgMuted: colors["fg-muted"] || "#9aa1b7"
    readonly property color accent: colors.accent || "#89b4fa"
    readonly property color border: colors.border || "#45475a"
    readonly property color good: colors.good || "#a6e3a1"
    readonly property color warn: colors.warn || "#f9e2af"
    readonly property color bad: colors.bad || "#f38ba8"

    function withAlpha(col, a) {
        if (!col) {
            return Qt.rgba(1, 1, 1, a);
        }
        var c = Qt.color(col);
        return Qt.rgba(c.r, c.g, c.b, a);
    }
}
