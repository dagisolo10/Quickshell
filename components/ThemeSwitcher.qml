import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Quickshell.Widgets

FocusScope {
    id: root

    width: pill.width
    height: pill.height
    anchors.centerIn: pill
    onDismissed: shell.active = "none"

    visible: opacity > 0.01
    opacity: shell.active === "themes" ? 1 : 0

    signal dismissed

    property var themes: []
    property string query: ""
    property var wallpapers: []
    property int selectedIndex: 0
    property string activeThemeName: ""
    property color surfaceColor: pill.color
    property bool active: shell.active === "themes"
    property string mode: "themes" // "themes" | "wallpapers"

    readonly property var filteredThemes: {
        const q = root.query.trim().toLowerCase();
        if (!q) {
            return root.themes;
        }
        return root.themes.filter(t => (t.name || "").toLowerCase().indexOf(q) !== -1 || (t.id || "").toLowerCase().indexOf(q) !== -1);
    }

    readonly property var activeItems: root.mode === "themes" ? root.filteredThemes : root.wallpapers

    // ── Size the pill follows ───────────────────────────────
    readonly property int hPad: 18
    readonly property int vPad: 14
    readonly property int layoutGap: 10
    readonly property int rowHeight: 34
    readonly property int rowSpacing: 4
    readonly property int maxVisibleRows: 6
    readonly property int selectedRowHeight: 80

    readonly property int listViewportHeight: {
        const count = Math.min(root.maxVisibleRows, Math.max(1, root.activeItems.length));
        if (root.activeItems.length === 0) {
            return root.selectedRowHeight;
        }
        if (count === 1) {
            return root.selectedRowHeight;
        }
        return root.selectedRowHeight + (count - 1) * root.rowHeight + (count - 1) * root.rowSpacing;
    }

    readonly property real preferredWidth: Math.min(shell.width * 0.9, 520)
    readonly property real preferredHeight: vPad * 2 + searchRow.implicitHeight + layoutGap + listViewportHeight

    Behavior on opacity {
        NumberAnimation {
            duration: shell.active === "themes" ? 320 : 160
            easing.type: shell.active === "themes" ? Easing.OutQuint : Easing.OutCubic
        }
    }

    onActiveChanged: {
        if (active) {
            mode = "themes";
            query = "";
            wallpapers = [];
            selectedIndex = 0;
            refreshThemes();
            Qt.callLater(() => {
                searchField.forceActiveFocus();
                listView.positionViewAtIndex(root.selectedIndex, ListView.Contain);
            });
        } else {
            mode = "themes";
            query = "";
            wallpapers = [];
        }
    }

    onFilteredThemesChanged: {
        if (mode === "themes") {
            clampSelection();
            Qt.callLater(() => listView.positionViewAtIndex(root.selectedIndex, ListView.Contain));
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.active
        onActivated: root.back()
    }

    function currentList() {
        return mode === "themes" ? filteredThemes : wallpapers;
    }

    function focusSearch() {
        searchField.forceActiveFocus();
    }

    function refreshThemes() {
        themeProc.command = ["sh", "-c", String.raw`python3 - <<'PY'
import os, json, re

def parse_colors(path):
    colors = {}
    try:
        for line in open(path):
            m = re.match(r'^([a-zA-Z_]+)\s*=\s*"(#[0-9a-fA-F]{3,8})"', line.strip())
            if m:
                colors[m.group(1)] = m.group(2)
    except Exception:
        pass
    return colors

def parse_css(path):
    colors = {}
    try:
        for line in open(path):
            m = re.match(r'@define-color\s+([a-zA-Z0-9_-]+)\s+(#[0-9a-fA-F]{3,8})', line.strip())
            if m:
                colors[m.group(1)] = m.group(2)
    except Exception:
        pass
    return colors

def theme_colors(directory):
    c = parse_colors(os.path.join(directory, 'colors.toml'))
    if not c:
        c = parse_css(os.path.join(directory, 'waybar.css'))
    return c

def find_wallpapers(theme_id, directory):
    dirs = [
        os.path.expanduser('~/.config/omarchy/backgrounds/' + theme_id),
        os.path.expanduser('~/.local/state/omarchy/theme-backgrounds/' + theme_id),
        os.path.join(directory, 'backgrounds'),
    ]
    exts = {'.jpg', '.jpeg', '.png', '.gif', '.bmp', '.webp'}
    seen = set()
    out = []
    for d in dirs:
        if not os.path.isdir(d):
            continue
        for f in sorted(os.listdir(d)):
            p = os.path.join(d, f)
            if os.path.isfile(p) and os.path.splitext(f)[1].lower() in exts and p not in seen:
                seen.add(p)
                out.append(p)
    return out

def pretty(name):
    return re.sub(r'(^|-)([a-z])', lambda m: m.group(1) + m.group(2).upper(), name).replace('-', ' ')

themes = {}
for base in [os.path.expanduser('~/.config/omarchy/themes'), os.environ.get('OMARCHY_PATH', '/usr/share/omarchy') + '/themes']:
    if not os.path.isdir(base):
        continue
    for name in os.listdir(base):
        p = os.path.join(base, name)
        if os.path.isdir(p):
            themes[name] = p

items = []
for name in sorted(themes):
    d = themes[name]
    c = theme_colors(d)
    def g(*keys):
        for k in keys:
            v = c.get(k)
            if v:
                return v
        return None
    bg = g('background', 'theme_bg') or '#1e1e2e'
    fg = g('foreground', 'theme_fg') or '#cdd6f4'
    accent = g('accent', 'theme_accent', 'blue') or '#89b4fa'
    sw = [g('red', 'color1'), g('green', 'color2'), g('yellow', 'color3'), g('blue', 'color4'), g('magenta', 'color5'), g('cyan', 'color6')]
    sw = [x for x in sw if x]
    wps = find_wallpapers(name, d)
    items.append({
        'id': name,
        'name': name,
        'label': pretty(name),
        'dir': d,
        'bg': bg,
        'fg': fg,
        'accent': accent,
        'swatches': sw[:6],
        'preview': wps[0] if wps else ''
    })
print(json.dumps(items))
PY`];
        themeProc.running = true;
        activeNameProc.running = true;
    }

    function loadWallpapers(themeId) {
        wpProc.command = ["sh", "-c", `python3 - <<'PY'
import os, json
name = ${JSON.stringify(themeId)}
dirs = [
    os.path.expanduser('~/.config/omarchy/backgrounds/' + name),
    os.path.expanduser('~/.local/state/omarchy/theme-backgrounds/' + name),
]
for d in [os.path.expanduser('~/.config/omarchy/themes/' + name), '/usr/share/omarchy/themes/' + name]:
    dirs.append(os.path.join(d, 'backgrounds'))
exts = {'.jpg', '.jpeg', '.png', '.gif', '.bmp', '.webp'}
seen = set()
out = []
for d in dirs:
    if not os.path.isdir(d):
        continue
    for f in sorted(os.listdir(d)):
        p = os.path.join(d, f)
        if not os.path.isfile(p):
            continue
        if os.path.splitext(f)[1].lower() not in exts:
            continue
        if p in seen:
            continue
        seen.add(p)
        out.append({'path': p, 'name': f})
print(json.dumps(out))
PY`];
        wpProc.running = true;
    }

    function clampSelection() {
        const list = currentList();
        if (list.length === 0) {
            selectedIndex = 0;
            return;
        }
        if (selectedIndex < 0) {
            selectedIndex = 0;
        }
        if (selectedIndex >= list.length) {
            selectedIndex = list.length - 1;
        }
    }

    function moveSelection(delta) {
        const list = currentList();
        if (list.length === 0) {
            return;
        }
        selectedIndex = Math.max(0, Math.min(list.length - 1, selectedIndex + delta));
        listView.positionViewAtIndex(selectedIndex, ListView.Contain);
    }

    function activateCurrent() {
        const list = currentList();
        if (list.length === 0) {
            if (mode === "wallpapers") {
                back();
            }
            return;
        }
        const item = list[selectedIndex];
        if (mode === "themes") {
            applyTheme(item);
        } else {
            applyWallpaper(item);
        }
    }

    function applyTheme(item) {
        if (!item || !item.id) {
            return;
        }
        applyProc.command = ["omarchy-theme-set", item.id];
        applyProc.running = true;
        activeThemeName = item.id;
        mode = "wallpapers";
        query = "";
        selectedIndex = 0;
        loadWallpapers(item.id);
        Qt.callLater(() => {
            searchField.forceActiveFocus();
            listView.positionViewAtIndex(0, ListView.Beginning);
        });
    }

    function applyWallpaper(item) {
        if (!item || !item.path) {
            return;
        }
        applyWpProc.command = ["omarchy-theme-bg-set", item.path];
        applyWpProc.running = true;
        dismissed();
    }

    function back() {
        if (mode === "wallpapers") {
            mode = "themes";
            query = "";
            wallpapers = [];
            const idx = themes.findIndex(t => t.id === activeThemeName);
            selectedIndex = idx >= 0 ? idx : 0;
            focusSearch();
            Qt.callLater(() => listView.positionViewAtIndex(selectedIndex, ListView.Contain));
        } else {
            dismissed();
        }
    }

    Process {
        id: themeProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.themes = JSON.parse(this.text.trim());
                    const idx = root.themes.findIndex(t => t.id === root.activeThemeName);
                    root.selectedIndex = idx >= 0 ? idx : 0;
                    Qt.callLater(() => listView.positionViewAtIndex(root.selectedIndex, ListView.Contain));
                } catch (e) {
                    console.warn("theme parse failed:", e, this.text);
                    root.themes = [];
                }
            }
        }
    }

    Process {
        id: activeNameProc
        running: false
        command: ["sh", "-c", "cat ~/.local/state/omarchy/current/theme.name 2>/dev/null || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.activeThemeName = this.text.trim();
                const idx = root.themes.findIndex(t => t.id === root.activeThemeName);
                if (idx >= 0) {
                    root.selectedIndex = idx;
                    Qt.callLater(() => listView.positionViewAtIndex(idx, ListView.Contain));
                }
            }
        }
    }

    Process {
        id: wpProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.wallpapers = JSON.parse(this.text.trim());
                    root.selectedIndex = 0;
                    Qt.callLater(() => listView.positionViewAtIndex(0, ListView.Beginning));
                } catch (e) {
                    console.warn("wallpaper parse failed:", e);
                    root.wallpapers = [];
                }
            }
        }
    }

    Process {
        id: applyProc
        running: false
    }

    Process {
        id: applyWpProc
        running: false
    }

    ColumnLayout {
        id: content
        spacing: root.layoutGap
        width: root.preferredWidth - root.hPad * 2
        height: root.preferredHeight - root.vPad * 2
        anchors.top: parent.top
        anchors.topMargin: root.vPad
        anchors.horizontalCenter: parent.horizontalCenter

        // * Search input section
        RowLayout {
            id: searchRow
            Layout.fillWidth: true
            spacing: 8

            Item {
                visible: root.mode === "wallpapers"
                Layout.preferredWidth: visible ? 16 : 0
                Layout.preferredHeight: 16
                Text {
                    text: "\uf060"
                    font.pixelSize: 11
                    anchors.centerIn: parent
                    font.family: "Font Awesome 7 Free Solid"
                    color: theme.withAlpha(theme.fg, backMouse.containsMouse ? 1.0 : 0.65)
                }
                MouseArea {
                    id: backMouse
                    hoverEnabled: true
                    anchors.fill: parent
                    onClicked: root.back()
                    cursorShape: Qt.PointingHandCursor
                }
            }

            Text {
                text: "\uf002"
                font.pixelSize: 12
                font.family: "Font Awesome 7 Free Solid"
                color: theme.withAlpha(theme.fg, 0.5)
            }

            TextInput {
                id: searchField
                clip: true
                font.weight: 500
                text: root.query
                font.pixelSize: 12
                color: theme.fg
                Layout.fillWidth: true
                Layout.preferredHeight: 18
                selectionColor: theme.accent
                selectedTextColor: theme.bg

                onTextChanged: {
                    if (root.query !== text) {
                        root.query = text;
                    }
                    root.selectedIndex = 0;
                    Qt.callLater(() => listView.positionViewAtIndex(0, ListView.Beginning));
                }

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        root.back();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Down) {
                        root.moveSelection(1);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Up) {
                        root.moveSelection(-1);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        root.activateCurrent();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Backspace && text.length === 0 && root.mode === "wallpapers") {
                        root.back();
                        event.accepted = true;
                    }
                }

                Text {
                    font.pixelSize: 12
                    anchors.left: parent.left
                    visible: parent.text.length === 0
                    anchors.verticalCenter: parent.verticalCenter
                    color: theme.withAlpha(theme.fg, 0.4)
                    text: root.mode === "themes" ? "Search themes..." : "Search wallpapers..."
                }
            }

            // Counter matching screenshot style (e.g., 12/16)
            Text {
                font.pixelSize: 10
                font.weight: 600
                font.family: "SF Mono"
                color: theme.withAlpha(theme.fg, 0.45)
                text: {
                    const n = root.activeItems.length;
                    const cur = n === 0 ? 0 : Math.min(n, root.selectedIndex + 1);
                    return root.mode === "themes" ? (cur + "/" + n) : (root.activeThemeName ? (root.activeThemeName + " · " + cur + "/" + n) : (cur + "/" + n));
                }
            }
        }

        ListView {
            id: listView
            Layout.fillWidth: true
            Layout.preferredHeight: root.listViewportHeight
            clip: true
            spacing: root.rowSpacing
            model: root.activeItems
            currentIndex: root.selectedIndex
            boundsBehavior: Flickable.StopAtBounds

            WheelHandler {
                onWheel: event => {
                    const step = (event.angleDelta.y > 0 || event.angleDelta.x > 0) ? -1 : 1;
                    root.moveSelection(step);
                }
            }

            delegate: Item {
                id: rowItem
                required property var modelData
                required property int index

                readonly property bool selected: index === root.selectedIndex
                readonly property bool isCurrentTheme: root.mode === "themes" && modelData.id === root.activeThemeName
                readonly property color rowBg: root.mode === "themes" ? (modelData.bg || "#181a20") : theme.withAlpha(theme.fg, 0.06)
                readonly property color rowFg: root.mode === "themes" ? (modelData.fg || theme.fg) : theme.fg
                readonly property color rowAccent: root.mode === "themes" ? (modelData.accent || theme.accent) : theme.accent
                readonly property string previewPath: root.mode === "themes" ? (modelData.preview || "") : (modelData.path || "")

                width: listView.width
                height: selected ? root.selectedRowHeight : root.rowHeight

                Behavior on height {
                    NumberAnimation {
                        duration: 300
                        easing.type: Easing.OutQuint
                    }
                }

                Rectangle {
                    id: cardBox
                    clip: true
                    anchors.fill: parent
                    radius: rowItem.selected ? 16 : 10
                    color: rowItem.selected ? rowItem.rowBg : (rowHover.hovered ? theme.withAlpha(theme.fg, 0.06) : "transparent")

                    Behavior on radius {
                        NumberAnimation {
                            duration: 180
                            easing.type: Easing.OutCubic
                        }
                    }

                    // Right-side wallpaper preview on selected row fading into the card
                    ClippingRectangle {
                        anchors.fill: parent
                        color: "transparent"
                        radius: cardBox.radius
                        visible: rowItem.selected && rowItem.previewPath !== ""

                        Image {
                            id: wpThumb
                            cache: true
                            asynchronous: true
                            sourceSize.width: 480
                            sourceSize.height: 220
                            anchors.top: parent.top
                            width: parent.width * 0.62
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            fillMode: Image.PreserveAspectCrop
                            source: rowItem.previewPath ? ("file://" + rowItem.previewPath) : ""
                        }

                        // Fade the picture into the card on the left and out again
                        // on the right so it never ends on a hard edge. The clear
                        // stops use the row colour at zero alpha so the gradient
                        // blends hue instead of fading through black.
                        Rectangle {
                            anchors.fill: wpThumb
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop {
                                    position: 0.0
                                    color: rowItem.rowBg
                                }
                                GradientStop {
                                    position: 0.20
                                    color: theme.withAlpha(rowItem.rowBg, 0.65)
                                }
                                GradientStop {
                                    position: 0.60
                                    color: theme.withAlpha(rowItem.rowBg, 0.0)
                                }
                                GradientStop {
                                    position: 0.82
                                    color: theme.withAlpha(rowItem.rowBg, 0.0)
                                }
                                GradientStop {
                                    position: 1.0
                                    color: theme.withAlpha(rowItem.rowBg, 0.55)
                                }
                            }
                        }
                    }

                    // Row contents
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: rowItem.selected ? 16 : 14
                        anchors.rightMargin: 14
                        spacing: 12

                        // Name & (when selected) color swatches underneath
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: rowItem.selected ? 8 : 0

                            RowLayout {
                                spacing: 6
                                Layout.fillWidth: true

                                Rectangle {
                                    width: 5
                                    height: 5
                                    radius: 3
                                    visible: rowItem.isCurrentTheme
                                    color: rowItem.rowAccent
                                }

                                Text {
                                    text: root.mode === "themes" ? (modelData.name || modelData.id) : (modelData.name || "")
                                    color: rowItem.selected ? rowItem.rowFg : theme.withAlpha(theme.fg, 0.85)
                                    font.family: "SF Mono"
                                    font.pixelSize: rowItem.selected ? 15 : 12
                                    font.weight: rowItem.selected ? 700 : 500
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            // Swatches shown on the expanded selected row
                            Row {
                                visible: rowItem.selected && root.mode === "themes"
                                spacing: 7

                                Repeater {
                                    model: {
                                        const base = (modelData.swatches && modelData.swatches.length > 0) ? modelData.swatches : [rowItem.rowAccent, rowItem.rowFg, rowItem.rowBg];
                                        return base.slice(0, 6);
                                    }

                                    delegate: Rectangle {
                                        required property var modelData
                                        width: 8
                                        height: 8
                                        radius: 4
                                        color: modelData || "#888"
                                    }
                                }
                            }
                        }

                        // Right-side dots on unselected theme rows
                        Row {
                            visible: !rowItem.selected && root.mode === "themes"
                            spacing: 4

                            Repeater {
                                model: {
                                    const base = (modelData.swatches && modelData.swatches.length > 0) ? modelData.swatches : [rowItem.rowAccent, rowItem.rowFg];
                                    return base.slice(0, 6);
                                }

                                delegate: Rectangle {
                                    required property var modelData
                                    width: 5
                                    height: 5
                                    radius: 3
                                    color: modelData || "#888"
                                }
                            }
                        }
                    }

                    HoverHandler {
                        id: rowHover
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.selectedIndex = index;
                            root.activateCurrent();
                        }
                    }
                }
            }
        }

        Text {
            font.pixelSize: 11
            Layout.alignment: Qt.AlignHCenter
            color: theme.withAlpha(theme.fg, 0.45)
            text: root.mode === "themes" ? "No matching themes" : "No wallpapers"
            visible: root.activeItems.length === 0
        }
    }
}
