import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: root

    required property var shell

    property bool open: false

    // 0 = clock pill, 1 = fully expanded panel. Animating this morphs the
    // clock into the switcher instead of fading a panel down from above.
    property real expansion: open ? 1 : 0

    Behavior on expansion {
        NumberAnimation {
            duration: root.open ? 380 : 240
            easing.type: root.open ? Easing.OutQuint : Easing.OutCubic
        }
    }

    property string mode: "themes" // "themes" | "wallpapers"
    property string query: ""
    property int selectedIndex: 0
    property var themes: []
    property var wallpapers: []
    property string activeThemeName: ""
    property string pendingThemeId: ""
    property string pendingThemeName: ""

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    color: "transparent"
    visible: open || expansion > 0.001
    exclusiveZone: 0

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "omarchy-theme-switcher"

    mask: Region {
        item: open ? fullMask : null
    }

    Item {
        id: fullMask
        anchors.fill: parent
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.open
        onClicked: root.hide()
    }

    function currentList() {
        return mode === "themes" ? filteredThemes : wallpapers;
    }

    readonly property var filteredThemes: {
        const q = query.trim().toLowerCase();
        if (!q)
            return themes;
        return themes.filter(t => (t.name || "").toLowerCase().indexOf(q) !== -1 || (t.id || "").toLowerCase().indexOf(q) !== -1);
    }

    onFilteredThemesChanged: {
        if (mode === "themes")
            clampSelection();
    }

    function show() {
        dashboard.hide();
        iosPanel.hide();
        mode = "themes";
        query = "";
        selectedIndex = 0;
        refreshThemes();
        open = true;
        searchField.forceActiveFocus();
        Qt.callLater(() => searchField.forceActiveFocus());
    }

    function hide() {
        open = false;
        query = "";
        wallpapers = [];
        mode = "themes";
    }

    function toggle() {
        if (open)
            hide();
        else
            show();
    }

    function refreshThemes() {
        themeProc.command = ["sh", "-c", String.raw`python3 - <<'PY'
import os, json, re
def parse_colors(path):
    colors = {}
    try:
        for line in open(path):
            m = re.match(r'^([a-zA-Z_]+)\s*=\s*"(#[0-9a-fA-F]{3,8})"', line.strip())
            if m: colors[m.group(1)] = m.group(2)
    except: pass
    return colors
def parse_css(path):
    colors={}
    try:
        for line in open(path):
            m=re.match(r'@define-color\s+([a-zA-Z0-9_-]+)\s+(#[0-9a-fA-F]{3,8})', line.strip())
            if m: colors[m.group(1)]=m.group(2)
    except: pass
    return colors
def theme_colors(d):
    c=parse_colors(os.path.join(d,'colors.toml'))
    if not c: c=parse_css(os.path.join(d,'waybar.css'))
    return c
def pretty(name):
    return re.sub(r'(^|-)([a-z])', lambda m: m.group(1)+m.group(2).upper(), name).replace('-', ' ')
themes={}
for base in [os.path.expanduser('~/.config/omarchy/themes'), os.environ.get('OMARCHY_PATH','/usr/share/omarchy') + '/themes']:
    if not os.path.isdir(base): continue
    for name in os.listdir(base):
        p=os.path.join(base,name)
        if os.path.isdir(p): themes[name]=p
items=[]
for name in sorted(themes):
    d=themes[name]
    c=theme_colors(d)
    def g(*keys):
        for k in keys:
            v=c.get(k)
            if v: return v
        return None
    bg=g('background','theme_bg') or '#1e1e2e'
    fg=g('foreground','theme_fg') or '#cdd6f4'
    accent=g('accent','theme_accent','blue') or '#89b4fa'
    sw=[g('red','color1'),g('green','color2'),g('yellow','color3'),g('blue','color4'),g('magenta','color5'),g('cyan','color6')]
    sw=[x for x in sw if x]
    items.append({'id':name,'name':pretty(name),'dir':d,'bg':bg,'fg':fg,'accent':accent,'swatches':sw[:6]})
print(json.dumps(items))
PY`];
        themeProc.running = true;
        activeNameProc.running = true;
    }

    function loadWallpapers(themeId, themeDir) {
        pendingThemeId = themeId;
        pendingThemeName = themeDir;
        wpProc.command = ["sh", "-c", `python3 - <<'PY'
import os, json, glob
name = ${JSON.stringify(themeId)}
dirs = [
    os.path.expanduser('~/.config/omarchy/backgrounds/' + name),
    os.path.expanduser('~/.local/state/omarchy/theme-backgrounds/' + name),
]
# also check theme dir backgrounds
theme_dirs = [
    os.path.expanduser('~/.config/omarchy/themes/' + name),
    '/usr/share/omarchy/themes/' + name,
]
for d in theme_dirs:
    dirs.append(os.path.join(d, 'backgrounds'))
exts = {'.jpg','.jpeg','.png','.gif','.bmp','.webp'}
seen=set(); out=[]
for d in dirs:
    if not os.path.isdir(d): continue
    for f in sorted(os.listdir(d)):
        p=os.path.join(d,f)
        if not os.path.isfile(p): continue
        if os.path.splitext(f)[1].lower() not in exts: continue
        if p in seen: continue
        seen.add(p); out.append({'path':p,'name':f})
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
        if (selectedIndex < 0)
            selectedIndex = 0;
        if (selectedIndex >= list.length)
            selectedIndex = list.length - 1;
    }

    function moveSelection(delta) {
        const list = currentList();
        if (list.length === 0)
            return;
        selectedIndex = Math.max(0, Math.min(list.length - 1, selectedIndex + delta));
        flick.ensureVisible(selectedIndex);
    }

    function activateCurrent() {
        const list = currentList();
        if (list.length === 0) {
            if (mode === "wallpapers")
                back();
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
        if (!item || !item.name)
            return;
        applyProc.command = ["omarchy-theme-set", item.name];
        applyProc.running = true;
        activeThemeName = item.id;
        // switch to wallpaper mode for this theme
        mode = "wallpapers";
        query = "";
        selectedIndex = 0;
        loadWallpapers(item.id, item.dir);
    }

    function applyWallpaper(item) {
        if (!item || !item.path)
            return;
        applyWpProc.command = ["omarchy-theme-bg-set", item.path];
        applyWpProc.running = true;
        hide();
    }

    function back() {
        if (mode === "wallpapers") {
            mode = "themes";
            query = "";
            wallpapers = [];
            const idx = themes.findIndex(t => t.id === activeThemeName);
            selectedIndex = idx >= 0 ? idx : 0;
            searchField.forceActiveFocus();
            Qt.callLater(() => flick.ensureVisible(selectedIndex));
        } else {
            hide();
        }
    }

    Process {
        id: themeProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse(this.text.trim());
                    root.themes = parsed;
                    // preselect active theme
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
                if (idx >= 0)
                    root.selectedIndex = idx;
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

    // Close when focus lost? keep simple: Esc closes.

    Rectangle {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        y: 11
        opacity: Math.min(1, root.expansion * 4.0)
        clip: true

        // Clock pill geometry -> expanded panel geometry.
        readonly property real clockW: 82
        readonly property real clockH: 30
        readonly property real targetWidth: Math.min(640, Math.max(460, root.width - 160))
        readonly property real targetHeight: Math.max(150, contentCol.implicitHeight + 18)

        width: Math.round(clockW + (targetWidth - clockW) * root.expansion)
        height: Math.round(clockH + (targetHeight - clockH) * root.expansion)
        radius: 15 + 5 * root.expansion
        color: shell.withAlpha(shell.colors.theme_bg || "#1e1e2e", 0.96)
        border.width: 1
        border.color: shell.withAlpha(shell.colors.theme_border || "#45475a", 0.45)

        MouseArea {
            anchors.fill: parent
            onClicked: mouse => {
                mouse.accepted = true;
                searchField.forceActiveFocus();
            }
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            color: "transparent"
            border.width: 1
            border.color: shell.withAlpha(shell.colors.theme_fg || "#ffffff", 0.04)
        }

        ColumnLayout {
            id: contentCol
            anchors.fill: parent
            anchors.margins: 10
            spacing: 10
            opacity: Math.max(0, Math.min(1, (root.expansion - 0.18) / 0.6))

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 6
                Layout.rightMargin: 6
                spacing: 8

                Text {
                    text: "search"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 14
                    color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.8)
                }

                TextInput {
                    id: searchField
                    Layout.preferredWidth: 160
                    Layout.fillWidth: false
                    clip: true
                    color: shell.colors.theme_fg || "#cdd6f4"
                    selectionColor: shell.colors.theme_accent || "#89b4fa"
                    selectedTextColor: shell.colors.theme_bg || "#1e1e2e"
                    font.pixelSize: 12
                    text: root.query
                    onTextChanged: {
                        if (root.query !== text)
                            root.query = text;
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

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        visible: parent.text.length === 0
                        text: root.mode === "themes" ? "Search themes" : "Search wallpapers"
                        color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.7)
                        font.pixelSize: 12
                    }
                }

                Item {
                    Layout.fillWidth: true
                }
            }

            Item {
                id: carousel
                Layout.fillWidth: true
                implicitHeight: root.mode === "themes" ? 150 : 166

                Flickable {
                    id: flick
                    anchors.fill: parent
                    clip: true
                    contentWidth: row.implicitWidth + sidePad * 2
                    contentHeight: height
                    flickableDirection: Flickable.HorizontalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    interactive: true

                    readonly property real cardW: root.mode === "themes" ? 150 : 200
                    readonly property real gap: 12
                    readonly property real sidePad: Math.max(10, (width - cardW * 5 - gap * 4) / 2)
                    readonly property real cardH: root.mode === "themes" ? 84 : 106

                    Behavior on contentX {
                        NumberAnimation {
                            duration: 260
                            easing.type: Easing.OutCubic
                        }
                    }

                    function ensureVisible(index) {
                        const list = root.currentList();
                        if (index < 0 || index >= list.length)
                            return;
                        const targetX = sidePad + index * (cardW + gap) - (width - cardW) / 2;
                        const maxX = Math.max(0, contentWidth - width);
                        contentX = Math.max(0, Math.min(maxX, targetX));
                    }

                    onMovementEnded: snapToNearest()
                    onFlickEnded: snapToNearest()

                    function snapToNearest() {
                        const list = root.currentList();
                        if (list.length === 0)
                            return;
                        const centerX = contentX + width / 2 - sidePad;
                        const idx = Math.round((centerX - cardW / 2) / (cardW + gap));
                        const clamped = Math.max(0, Math.min(list.length - 1, idx));
                        if (root.selectedIndex !== clamped)
                            root.selectedIndex = clamped;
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
                        y: Math.round((flick.height - flick.cardH) / 2 + 4)

                        Repeater {
                            model: root.mode === "themes" ? root.filteredThemes : root.wallpapers

                            delegate: Item {
                                id: card
                                required property var modelData
                                required property int index

                                readonly property bool selected: index === root.selectedIndex
                                readonly property bool isActive: root.mode === "themes" && (modelData.id === root.activeThemeName)
                                readonly property real dist: Math.abs(index - root.selectedIndex)
                                readonly property real sideFade: selected ? 1.0 : (dist === 1 ? 0.42 : (dist === 2 ? 0.18 : 0.08))

                                width: flick.cardW
                                height: root.mode === "themes" ? 64 : 106

                                scale: selected ? 1.05 : 0.96
                                z: selected ? 2 : 1
                                opacity: sideFade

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
                                    anchors.fill: parent
                                    radius: 16
                                    color: root.mode === "themes" ? (modelData.bg || shell.colors.theme_bg_alt) : shell.withAlpha(shell.colors.theme_bg_alt || "#353543", 0.9)
                                    border.width: selected ? 2 : 1
                                    border.color: selected ? (root.mode === "themes" ? (modelData.accent || shell.colors.theme_accent) : (shell.colors.theme_accent || "#89b4fa")) : shell.withAlpha(shell.colors.theme_border || "#45475a", 0.45)

                                    Column {
                                        anchors.centerIn: parent
                                        width: parent.width - 20
                                        spacing: 10
                                        visible: root.mode === "themes"

                                        Row {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            spacing: 6

                                            Repeater {
                                                model: {
                                                    const base = (modelData.swatches && modelData.swatches.length > 0) ? modelData.swatches : [modelData.accent, modelData.fg, modelData.bg];
                                                    return base.slice(0, 6);
                                                }
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    width: 10
                                                    height: 10
                                                    radius: 5
                                                    color: modelData || "#888"
                                                    border.width: 1
                                                    border.color: shell.withAlpha("#000000", 0.18)
                                                }
                                            }
                                        }

                                        Item {
                                            width: parent.width
                                            height: nameText.implicitHeight

                                            Text {
                                                id: nameText
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.leftMargin: 4
                                                anchors.rightMargin: 4
                                                horizontalAlignment: Text.AlignHCenter
                                                text: modelData.name || modelData.id
                                                color: modelData.fg || shell.colors.theme_fg
                                                font.pixelSize: 10
                                                font.weight: selected ? 700 : 500
                                                elide: Text.ElideRight
                                            }

                                            Rectangle {
                                                visible: card.isActive
                                                anchors.right: parent.right
                                                anchors.verticalCenter: nameText.verticalCenter
                                                width: 5
                                                height: 5
                                                radius: 3
                                                color: modelData.accent || shell.colors.theme_accent
                                            }
                                        }
                                    }

                                    // Wallpaper card
                                    Item {
                                        anchors.fill: parent
                                        visible: root.mode === "wallpapers"

                                        Rectangle {
                                            anchors.fill: parent
                                            anchors.margins: 6
                                            radius: 10
                                            color: shell.colors.theme_bg || "#111"
                                            clip: true

                                            Image {
                                                anchors.fill: parent
                                                source: modelData.path ? ("file://" + modelData.path) : ""
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                                sourceSize.width: 360
                                                sourceSize.height: 220
                                                cache: true
                                            }

                                            Rectangle {
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.bottom: parent.bottom
                                                height: 24
                                                color: shell.withAlpha("#000000", 0.45)
                                            }

                                            Text {
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.bottom: parent.bottom
                                                anchors.margins: 6
                                                text: modelData.name || ""
                                                color: "#f5f5f5"
                                                font.pixelSize: 9
                                                elide: Text.ElideMiddle
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        root.selectedIndex = index;
                                        root.activateCurrent();
                                    }
                                }
                            }
                        }
                    }
                }

                // edge fades
                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 48
                    visible: root.currentList().length > 2
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop {
                            position: 0.0
                            color: shell.withAlpha(shell.colors.theme_bg || "#1e1e2e", 0.96)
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
                    width: 48
                    visible: root.currentList().length > 2
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop {
                            position: 0.0
                            color: "transparent"
                        }
                        GradientStop {
                            position: 1.0
                            color: shell.withAlpha(shell.colors.theme_bg || "#1e1e2e", 0.96)
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: (root.mode === "themes" ? root.filteredThemes.length : root.wallpapers.length) === 0
                    text: root.mode === "themes" ? "No match" : "No wallpapers"
                    color: shell.colors.theme_fg_muted || "#9aa1b7"
                    font.pixelSize: 11
                }
            }
        }
    }
}
