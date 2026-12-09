import QtQuick
import QtQuick.Layouts
import Quickshell.Io

FocusScope {
    id: root

    width: pill.width
    height: pill.height
    anchors.centerIn: pill
    onDismissed: shell.active = "none"

    visible: opacity > 0.01
    opacity: shell.active === "themes" ? 1 : 0

    signal dismissed

    property color surfaceColor: pill.color
    property bool active: shell.active === "themes"
    property var themes: []
    property string query: ""
    property var wallpapers: []
    property int selectedIndex: 0
    property string activeThemeName: ""
    property string mode: "themes" // "themes" | "wallpapers"

    readonly property var filteredThemes: {
        const q = root.query.trim().toLowerCase();
        if (!q) {
            return root.themes;
        }
        return root.themes.filter(t => (t.name || "").toLowerCase().indexOf(q) !== -1 || (t.id || "").toLowerCase().indexOf(q) !== -1);
    }

    readonly property int cardGap: 12
    readonly property int cardHeight: 72
    readonly property int cardWidth: root.mode === "themes" ? 158 : 176

    // ── Size the pill follows ───────────────────────────────
    readonly property int hPad: 18
    readonly property int vPad: 14
    readonly property int layoutGap: 10
    readonly property int visibleCards: 4
    // viewport = N theme cards + gaps + 10px breathing room each side
    readonly property int viewportWidth: visibleCards * 158 + (visibleCards - 1) * cardGap + 20
    // card height + room for the 1.05 zoom and some air
    readonly property int carouselHeight: cardHeight + 52

    readonly property real preferredWidth: Math.min(shell.width * 0.9, viewportWidth + hPad * 2)
    readonly property real preferredHeight: vPad * 2 + searchRow.implicitHeight + layoutGap + carouselHeight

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
                flick.ensureVisible(root.selectedIndex);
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
            Qt.callLater(() => flick.ensureVisible(root.selectedIndex));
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
    items.append({'id': name, 'name': pretty(name), 'dir': d, 'bg': bg, 'fg': fg, 'accent': accent, 'swatches': sw[:6]})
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
        flick.ensureVisible(selectedIndex);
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
            flick.ensureVisible(0);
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
            Qt.callLater(() => flick.ensureVisible(selectedIndex));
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
                    Qt.callLater(() => flick.ensureVisible(root.selectedIndex));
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
                    Qt.callLater(() => flick.ensureVisible(idx));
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
                    Qt.callLater(() => flick.ensureVisible(0));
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

            // * Back arrow
            Item {
                visible: root.mode === "wallpapers"
                Layout.preferredWidth: visible ? 16 : 0
                Layout.preferredHeight: 16
                Text {
                    text: "\uf060"
                    font.pixelSize: 11
                    anchors.centerIn: parent
                    font.family: "Font Awesome 7 Free Solid"
                    color: theme.withAlpha(theme.fg, backMouse.containsMouse ? 1.0 : 0.6)
                }
                MouseArea {
                    id: backMouse
                    hoverEnabled: true
                    anchors.fill: parent
                    onClicked: root.back()
                    cursorShape: Qt.PointingHandCursor
                }
            }

            // * Search icon
            Text {
                text: "\uf002"
                font.pixelSize: 12
                font.family: "Font Awesome 7 Free Solid"
                color: theme.withAlpha(theme.fg, 0.45)
            }

            // * Search input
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
                    Qt.callLater(() => flick.ensureVisible(0));
                }

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        root.back();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Left) {
                        root.moveSelection(-1);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Right) {
                        root.moveSelection(1);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        root.activateCurrent();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Backspace && text.length === 0 && root.mode === "wallpapers") {
                        root.back();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
                        event.accepted = true;
                    }
                }

                // * Placeholder
                Text {
                    font.pixelSize: 12
                    anchors.left: parent.left
                    visible: parent.text.length === 0
                    anchors.verticalCenter: parent.verticalCenter
                    color: theme.withAlpha(theme.fg, 0.35)
                    text: root.mode === "themes" ? "Search themes" : "Search wallpapers"
                }
            }

            // * Count
            Text {
                font.pixelSize: 9
                font.weight: 600
                elide: Text.ElideRight
                Layout.maximumWidth: 140
                color: theme.withAlpha(theme.fg, 0.35)
                text: root.mode === "themes" ? root.filteredThemes.length + " themes" : root.activeThemeName
            }
        }

        Item {
            id: carousel
            Layout.fillWidth: true
            Layout.preferredHeight: root.carouselHeight

            Flickable {
                id: flick
                clip: true
                anchors.fill: parent
                contentHeight: height
                interactive: true
                boundsBehavior: Flickable.StopAtBounds
                contentWidth: row.implicitWidth + sidePad * 2
                flickableDirection: Flickable.HorizontalFlick

                readonly property real cardW: root.cardWidth
                readonly property real gap: root.cardGap
                readonly property real sidePad: Math.max(10, (width - cardW * 5 - gap * 4) / 2)
                readonly property real cardH: root.cardHeight

                Behavior on contentX {
                    NumberAnimation {
                        duration: 260
                        easing.type: Easing.OutCubic
                    }
                }

                function ensureVisible(index) {
                    const list = root.currentList();
                    if (index < 0 || index >= list.length) {
                        return;
                    }
                    const targetX = sidePad + index * (cardW + gap) - (width - cardW) / 2;
                    const maxX = Math.max(0, contentWidth - width);
                    contentX = Math.max(0, Math.min(maxX, targetX));
                }

                onMovementEnded: snapToNearest()
                onFlickEnded: snapToNearest()
                onWidthChanged: {
                    if (root.active) {
                        Qt.callLater(() => ensureVisible(root.selectedIndex));
                    }
                }

                function snapToNearest() {
                    const list = root.currentList();
                    if (list.length === 0) {
                        return;
                    }
                    const centerX = contentX + width / 2 - sidePad;
                    const idx = Math.round((centerX - cardW / 2) / (cardW + gap));
                    const clamped = Math.max(0, Math.min(list.length - 1, idx));
                    if (root.selectedIndex !== clamped) {
                        root.selectedIndex = clamped;
                    }
                    ensureVisible(clamped);
                }

                WheelHandler {
                    onWheel: event => {
                        const step = (event.angleDelta.y > 0 || event.angleDelta.x > 0) ? -1 : 1;
                        root.moveSelection(step);
                    }
                }

                Row {
                    id: row
                    spacing: flick.gap
                    x: flick.sidePad
                    y: Math.round((flick.height - flick.cardH) / 2)

                    Repeater {
                        model: root.currentList()

                        delegate: Item {
                            id: card
                            required property var modelData
                            required property int index

                            readonly property bool selected: index === root.selectedIndex
                            readonly property bool isActiveTheme: root.mode === "themes" && modelData.id === root.activeThemeName
                            readonly property real dist: Math.abs(index - root.selectedIndex)
                            readonly property real sideFade: selected ? 1.0 : (dist === 1 ? 0.46 : (dist === 2 ? 0.2 : 0.08))

                            width: flick.cardW
                            height: flick.cardH

                            scale: selected ? 1.05 : (cardMouse.containsMouse ? 0.99 : 0.94)
                            z: selected ? 2 : 1
                            opacity: cardMouse.containsMouse ? Math.max(sideFade, 0.82) : sideFade

                            Behavior on scale {
                                NumberAnimation {
                                    duration: 200
                                    easing.type: Easing.OutCubic
                                }
                            }
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 200
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Rectangle {
                                radius: 14
                                anchors.fill: parent
                                border.width: card.selected ? 2 : 0
                                color: root.mode === "themes" ? (modelData.bg || root.surfaceColor) : root.surfaceColor
                                border.color: card.selected ? (root.mode === "themes" ? (modelData.accent || theme.accent) : theme.accent) : theme.withAlpha(theme.fg, cardMouse.containsMouse ? 0.28 : 0.12)

                                Column {
                                    spacing: 10
                                    anchors.centerIn: parent
                                    width: parent.width - 20
                                    visible: root.mode === "themes"

                                    Row {
                                        spacing: 5
                                        anchors.horizontalCenter: parent.horizontalCenter

                                        Repeater {
                                            model: {
                                                const base = (modelData.swatches && modelData.swatches.length > 0) ? modelData.swatches : [modelData.accent, modelData.fg, modelData.bg];
                                                return base.slice(0, 6);
                                            }
                                            delegate: Rectangle {
                                                required property var modelData
                                                width: 9
                                                height: 9
                                                radius: 5
                                                border.width: 1
                                                color: modelData || "#888"
                                                border.color: theme.withAlpha("#000000", 0.18)
                                            }
                                        }
                                    }

                                    Item {
                                        width: parent.width
                                        height: nameText.implicitHeight

                                        Text {
                                            id: nameText
                                            font.pixelSize: 10
                                            anchors.leftMargin: 4
                                            anchors.rightMargin: 4
                                            elide: Text.ElideRight
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            text: modelData.name || modelData.id
                                            color: modelData.fg || theme.fg
                                            font.weight: card.selected ? 700 : 500
                                            horizontalAlignment: Text.AlignHCenter
                                        }

                                        Rectangle {
                                            width: 5
                                            height: 5
                                            radius: 3
                                            visible: card.isActiveTheme
                                            anchors.right: parent.right
                                            color: modelData.accent || theme.accent
                                            anchors.verticalCenter: nameText.verticalCenter
                                        }
                                    }
                                }

                                Item {
                                    clip: true
                                    anchors.margins: 6
                                    anchors.fill: parent
                                    visible: root.mode === "wallpapers"

                                    Rectangle {
                                        radius: 9
                                        clip: true
                                        anchors.fill: parent
                                        color: root.surfaceColor

                                        Image {
                                            cache: true
                                            asynchronous: true
                                            anchors.fill: parent
                                            sourceSize.width: 360
                                            sourceSize.height: 220
                                            fillMode: Image.PreserveAspectCrop
                                            source: modelData.path ? ("file://" + modelData.path) : ""
                                        }

                                        Rectangle {
                                            height: 24
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            color: theme.withAlpha("#000000", 0.45)
                                        }

                                        Text {
                                            color: "#f5f5f5"
                                            font.pixelSize: 9
                                            anchors.margins: 6
                                            elide: Text.ElideMiddle
                                            anchors.left: parent.left
                                            text: modelData.name || ""
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                id: cardMouse
                                hoverEnabled: true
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
            }

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 52
                visible: root.mode === "themes" ? root.filteredThemes.length > 3 : root.wallpapers.length > 3
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0.0
                        color: root.surfaceColor
                    }
                    GradientStop {
                        position: 1.0
                        color: "transparent"
                    }
                }
            }

            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 52
                visible: root.mode === "themes" ? root.filteredThemes.length > 3 : root.wallpapers.length > 3
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0.0
                        color: "transparent"
                    }
                    GradientStop {
                        position: 1.0
                        color: root.surfaceColor
                    }
                }
            }

            Text {
                font.pixelSize: 11
                anchors.centerIn: parent
                color: theme.withAlpha(theme.fg, 0.45)
                text: root.mode === "themes" ? "No matching themes" : "No wallpapers"
                visible: (root.mode === "themes" ? root.filteredThemes.length : root.wallpapers.length) === 0
            }
        }
    }
}
