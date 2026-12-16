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
    opacity: shell.active === "wallpapers" ? 1 : 0

    signal dismissed

    property var wallpapers: []
    property string query: ""
    property int selectedIndex: 0
    property string activeThemeName: ""
    property color surfaceColor: pill.color
    property bool active: shell.active === "wallpapers"

    readonly property var filteredWallpapers: {
        const q = root.query.trim().toLowerCase();

        if (!q) {
            return root.wallpapers;
        }

        return root.wallpapers.filter(w => (w.name || "").toLowerCase().indexOf(q) !== -1);
    }

    // ── Size the pill follows ───────────────────────────────
    readonly property int hPad: 18
    readonly property int vPad: 14
    readonly property int layoutGap: 10
    readonly property int rowHeight: 34
    readonly property int rowSpacing: 4
    readonly property int maxVisibleRows: 6
    readonly property int selectedRowHeight: 80

    readonly property int listViewportHeight: {
        const count = Math.min(root.maxVisibleRows, Math.max(1, root.filteredWallpapers.length));
        if (root.filteredWallpapers.length === 0 || count === 1) {
            return root.selectedRowHeight;
        }
        return root.selectedRowHeight + (count - 1) * root.rowHeight + (count - 1) * root.rowSpacing;
    }

    readonly property real preferredWidth: Math.min(shell.width * 0.9, 520)
    readonly property real preferredHeight: vPad * 2 + searchRow.implicitHeight + layoutGap + listViewportHeight

    Behavior on opacity {
        NumberAnimation {
            duration: shell.active === "wallpapers" ? 320 : 160
            easing.type: shell.active === "wallpapers" ? Easing.OutQuint : Easing.OutCubic
        }
    }

    onActiveChanged: {
        if (active) {
            query = "";
            wallpapers = [];
            selectedIndex = 0;
            activeNameProc.running = true;
            Qt.callLater(() => {
                searchField.forceActiveFocus();
                listView.positionViewAtIndex(root.selectedIndex, ListView.Contain);
            });
        } else {
            query = "";
            wallpapers = [];
        }
    }

    onFilteredWallpapersChanged: {
        clampSelection();
        Qt.callLater(() => listView.positionViewAtIndex(root.selectedIndex, ListView.Contain));
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.active
        onActivated: root.dismissed()
    }

    function loadWallpapers(themeId) {
        const name = themeId || "";
        wpProc.command = ["sh", "-c", `python3 - <<'PY'
import os, json
name = ${JSON.stringify(name)}
dirs = []
if name:
    dirs.extend([
        os.path.expanduser('~/.config/omarchy/backgrounds/' + name),
        os.path.expanduser('~/.local/state/omarchy/theme-backgrounds/' + name),
        os.path.expanduser('~/.config/omarchy/themes/' + name + '/backgrounds'),
        '/usr/share/omarchy/themes/' + name + '/backgrounds',
    ])
dirs.extend([
    os.path.expanduser('~/.config/omarchy/backgrounds'),
    os.path.expanduser('~/.local/state/omarchy/current/theme/backgrounds'),
])
exts = {'.jpg', '.jpeg', '.png', '.gif', '.bmp', '.webp'}
seen_real = set()
seen_names = set()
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
        real = os.path.realpath(p)
        lower_name = f.lower()
        if real in seen_real or lower_name in seen_names:
            continue
        seen_real.add(real)
        seen_names.add(lower_name)
        out.append({'path': p, 'name': f})
print(json.dumps(out))
PY`];
        wpProc.running = true;
    }

    function clampSelection() {
        const list = root.filteredWallpapers;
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
        const list = root.filteredWallpapers;
        if (list.length === 0) {
            return;
        }
        selectedIndex = Math.max(0, Math.min(list.length - 1, selectedIndex + delta));
        listView.positionViewAtIndex(selectedIndex, ListView.Contain);
    }

    function activateCurrent() {
        const list = root.filteredWallpapers;
        if (list.length === 0) {
            return;
        }
        applyWallpaper(list[selectedIndex]);
    }

    function applyWallpaper(item) {
        if (!item || !item.path) {
            return;
        }
        applyWpProc.command = ["omarchy-theme-bg-set", item.path];
        applyWpProc.running = true;
        dismissed();
    }

    Process {
        id: activeNameProc
        running: false
        command: ["sh", "-c", "cat ~/.local/state/omarchy/current/theme.name 2>/dev/null || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.activeThemeName = this.text.trim();
                root.loadWallpapers(root.activeThemeName);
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

        RowLayout {
            id: searchRow
            Layout.fillWidth: true
            spacing: 8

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
                        root.dismissed();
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
                    }
                }

                Text {
                    font.pixelSize: 12
                    anchors.left: parent.left
                    visible: parent.text.length === 0
                    anchors.verticalCenter: parent.verticalCenter
                    color: theme.withAlpha(theme.fg, 0.4)
                    text: "Search wallpapers..."
                }
            }

            Text {
                font.pixelSize: 10
                font.weight: 600
                font.family: "SF Mono"
                color: theme.withAlpha(theme.fg, 0.45)
                text: {
                    const n = root.filteredWallpapers.length;
                    const cur = n === 0 ? 0 : Math.min(n, root.selectedIndex + 1);
                    return root.activeThemeName ? (root.activeThemeName + " · " + cur + "/" + n) : (cur + "/" + n);
                }
            }
        }

        ListView {
            id: listView
            Layout.fillWidth: true
            Layout.preferredHeight: root.listViewportHeight
            clip: true
            spacing: root.rowSpacing
            model: root.filteredWallpapers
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
                readonly property color rowBg: theme.withAlpha(theme.fg, 0.06)
                readonly property color rowFg: theme.fg
                readonly property string previewPath: modelData.path || ""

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

                    ClippingRectangle {
                        anchors.fill: parent
                        color: "transparent"
                        radius: cardBox.radius
                        visible: rowItem.selected && rowItem.previewPath !== ""

                        Image {
                            id: wpThumb
                            cache: true
                            asynchronous: true
                            width: parent.width
                            sourceSize.width: 480
                            sourceSize.height: 220
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            fillMode: Image.PreserveAspectCrop
                            source: rowItem.previewPath ? ("file://" + rowItem.previewPath) : ""
                        }

                        Rectangle {
                            anchors.fill: wpThumb
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop {
                                    position: 0
                                    color: theme.bg
                                }
                                GradientStop {
                                    position: 0.4
                                    color: theme.withAlpha(theme.bg, 0.8)
                                }
                                GradientStop {
                                    position: 0.6
                                    color: theme.withAlpha(theme.bg, 0.0)
                                }
                                GradientStop {
                                    position: 1.0
                                    color: theme.withAlpha(theme.bg, 0.55)
                                }
                            }
                        }
                    }

                    RowLayout {
                        spacing: 12
                        anchors.fill: parent
                        anchors.rightMargin: 14
                        anchors.leftMargin: rowItem.selected ? 16 : 14

                        Text {
                            font.family: "SF Mono"
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                            font.weight: rowItem.selected ? 700 : 500
                            font.pixelSize: rowItem.selected ? 15 : 12
                            color: rowItem.selected ? rowItem.rowFg : theme.withAlpha(theme.fg, 0.85)
                            text: modelData.name || ""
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
            anchors.centerIn: parent
            color: theme.withAlpha(theme.fg, 0.45)
            visible: root.filteredWallpapers.length === 0
            text: "No wallpapers"
        }
    }
}
