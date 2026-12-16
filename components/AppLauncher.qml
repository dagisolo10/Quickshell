import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets

Item {
    id: root

    width: pill.width
    height: pill.height
    anchors.centerIn: pill
    visible: opacity > 0.01
    opacity: shell.active === "appLauncher" ? 1 : 0

    property int padding: 18
    property real preferredWidth: 440
    property real preferredHeight: content.implicitHeight + padding * 2

    // * Search & List State
    property string query: ""
    property int selectedIndex: 0
    property var apps: []
    property var entriesByKey: ({})
    property var localIconIndex: ({})

    // * Dimensions
    property int rowGap: 6
    property int rowHeight: 50
    property int maxVisibleRows: 5
    readonly property int visibleCount: visibleAppsModel.count

    signal appLaunched(var app)

    function resolveIconSource(iconName, iconMap) {
        if (!iconName)
            return "";

        const clean = String(iconName).trim();
        if (!clean)
            return "";

        if (clean.startsWith("file://") || clean.startsWith("image://"))
            return clean;

        if (clean.startsWith("/"))
            return "file://" + clean;

        // 1. Try Quickshell theme lookup (non-strict first, then strict)
        const loose = Quickshell.iconPath(clean, false);
        if (loose && loose.length > 0)
            return loose.startsWith("/") ? ("file://" + loose) : loose;

        const strict = Quickshell.iconPath(clean, true);
        if (strict && strict.length > 0)
            return strict.startsWith("/") ? ("file://" + strict) : strict;

        // 2. Match against indexed local icons/pixmaps (exact name or basename without extension)
        if (iconMap) {
            if (iconMap[clean])
                return "file://" + iconMap[clean];

            const lower = clean.toLowerCase();
            if (iconMap[lower])
                return "file://" + iconMap[lower];

            const baseNoExt = lower.replace(/\.(png|svg|xpm|jpg|jpeg|webp)$/i, "");
            if (iconMap[baseNoExt])
                return "file://" + iconMap[baseNoExt];
        }

        return "";
    }

    function rebuildApps() {
        const raw = DesktopEntries.applications && DesktopEntries.applications.values ? Array.from(DesktopEntries.applications.values) : [];
        const map = {};
        const list = [];

        for (let i = 0; i < raw.length; i++) {
            const entry = raw[i];
            if (!entry || !entry.name)
                continue;

            const baseKey = String(entry.id || ("entry-" + i));
            let key = baseKey;
            let suffix = 1;
            while (Object.prototype.hasOwnProperty.call(map, key)) {
                key = baseKey + "#" + suffix;
                suffix++;
            }

            map[key] = entry;
            list.push({
                key: key,
                appId: i,
                label: entry.name,
                fallbackGlyph: "\uf009",
                iconSource: resolveIconSource(entry.icon || "", root.localIconIndex),
                description: entry.comment || entry.genericName || ""
            });
        }

        list.sort((a, b) => a.label.localeCompare(b.label, undefined, {
                sensitivity: "base"
            }));

        root.entriesByKey = map;
        root.apps = list;
    }

    function computeFilteredApps() {
        const q = root.query.trim().toLowerCase();
        if (!q)
            return root.apps;

        const scored = [];
        for (let i = 0; i < root.apps.length; i++) {
            const app = root.apps[i];
            const label = app.label.toLowerCase();
            const desc = (app.description || "").toLowerCase();

            let score = 0;
            if (label === q) {
                score = 100;
            } else if (label.startsWith(q)) {
                score = 80;
            } else if (label.split(/[\s\-_]+/).some(part => part.startsWith(q))) {
                score = 65;
            } else if (label.includes(q)) {
                score = 50;
            } else if (desc.includes(q)) {
                score = 20;
            }

            if (score > 0) {
                scored.push({
                    idx: i,
                    app: app,
                    score: score
                });
            }
        }

        scored.sort((a, b) => b.score !== a.score ? b.score - a.score : a.idx - b.idx);
        return scored.map(item => item.app);
    }

    function refreshList(resetSelection) {
        const matches = computeFilteredApps();
        if (resetSelection || matches.length === 0) {
            selectedIndex = 0;
        } else if (selectedIndex >= matches.length) {
            selectedIndex = matches.length - 1;
        }
        appList.sync(matches);
        if (resetSelection && matches.length > 0) {
            Qt.callLater(() => appList.positionViewAtIndex(0, ListView.Beginning));
        }
    }

    function move(delta) {
        if (visibleCount === 0) {
            return;
        }
        // selectedIndex = (selectedIndex + delta + visibleCount) % visibleCount; // * wrap around
        selectedIndex = Math.max(0, Math.min(visibleCount - 1, selectedIndex + delta)); // * no wrapping around
        appList.positionViewAtIndex(selectedIndex, ListView.Contain);
    }

    function launchEntry(chosen) {
        if (!chosen) {
            return;
        }

        const entry = entriesByKey[chosen.key] || DesktopEntries.byId(chosen.key);
        if (entry && typeof entry.execute === "function") {
            entry.execute();
        } else if (entry && entry.command && entry.command.length > 0) {
            Quickshell.execDetached({
                command: entry.command,
                workingDirectory: entry.workingDirectory || ""
            });
        }

        appLaunched({
            id: chosen.key,
            key: chosen.key,
            label: chosen.label,
            icon: chosen.iconSource,
            description: chosen.description
        });
        root.query = "";
        shell.active = "none";
    }

    function activateSelected() {
        if (visibleCount === 0) {
            return;
        }
        launchEntry(visibleAppsModel.get(selectedIndex));
    }

    Process {
        id: iconScanProc
        running: false
        command: ["sh", "-c", String.raw`python3 - <<'PY'
import os, json

roots = [
    os.path.expanduser("~/.local/share/icons"),
    os.path.expanduser("~/.local/share/pixmaps"),
    "/usr/share/icons/hicolor",
    "/usr/share/pixmaps",
]
exts = {".png", ".svg", ".xpm", ".jpg", ".jpeg", ".webp"}
mapping = {}

for root_dir in roots:
    if not os.path.isdir(root_dir):
        continue
    for dirpath, _, filenames in os.walk(root_dir):
        for fname in sorted(filenames):
            base, ext = os.path.splitext(fname)
            if ext.lower() not in exts:
                continue
            full = os.path.join(dirpath, fname)
            mapping.setdefault(fname, full)
            mapping.setdefault(fname.lower(), full)
            mapping.setdefault(base, full)
            mapping.setdefault(base.lower(), full)

print(json.dumps(mapping))
PY`]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.localIconIndex = JSON.parse(this.text.trim());
                } catch (e) {
                    root.localIconIndex = {};
                }
                root.rebuildApps();
            }
        }
    }

    Connections {
        target: DesktopEntries.applications || null
        ignoreUnknownSignals: true
        function onValuesChanged() {
            root.rebuildApps();
        }
    }

    onQueryChanged: refreshList(true)
    onAppsChanged: refreshList(false)
    onLocalIconIndexChanged: rebuildApps()

    Component.onCompleted: {
        rebuildApps();
        iconScanProc.running = true;
        refreshList(true);
    }

    onVisibleChanged: {
        if (visible) {
            selectedIndex = 0;
            iconScanProc.running = true;
            Qt.callLater(() => {
                searchField.forceActiveFocus();
                appList.positionViewAtIndex(0, ListView.Beginning);
            });
        }
    }

    Behavior on opacity {
        NumberAnimation {
            duration: shell.active === "appLauncher" ? 320 : 160
            easing.type: shell.active === "appLauncher" ? Easing.OutQuint : Easing.OutCubic
        }
    }

    ListModel {
        id: visibleAppsModel
    }

    ColumnLayout {
        id: content
        spacing: 14
        anchors.centerIn: parent
        width: root.preferredWidth - root.padding * 2

        RowLayout {
            id: searchRow
            spacing: 10
            Layout.fillWidth: true

            Text {
                text: "\uf002"
                font.pixelSize: 13
                color: theme.withAlpha(theme.fg, 0.55)
                font.family: "Font Awesome 7 Free Solid"
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 20

                TextInput {
                    id: searchField
                    anchors.fill: parent
                    clip: true
                    color: theme.fg
                    text: root.query
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    verticalAlignment: TextInput.AlignVCenter
                    selectedTextColor: theme.bg
                    selectionColor: theme.accent

                    onTextEdited: root.query = text

                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Down) {
                            root.move(1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Up) {
                            root.move(-1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            root.activateSelected();
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Escape) {
                            shell.active = "none";
                            event.accepted = true;
                        }
                    }
                }

                Text {
                    text: "Search..."
                    font.pixelSize: 13
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    visible: searchField.text.length === 0
                    color: theme.withAlpha(theme.fg, 0.45)
                }
            }
        }

        AnimatedList {
            id: appList

            spacing: root.rowGap
            Layout.fillWidth: true
            model: visibleAppsModel
            currentIndex: root.selectedIndex
            Layout.preferredHeight: root.maxVisibleRows * root.rowHeight + (root.maxVisibleRows - 1) * root.rowGap

            delegate: Rectangle {
                id: appItem
                required property int index
                required property string key
                required property int appId
                required property string label
                required property string description
                required property string iconSource
                required property string fallbackGlyph

                readonly property bool selected: index === root.selectedIndex
                readonly property bool hasDescription: appItem.description.length > 0
                readonly property bool hasIcon: appItem.iconSource.length > 0 && appIcon.status !== Image.Error

                width: appList.width
                height: root.rowHeight
                radius: 8
                color: selected ? theme.withAlpha(theme.fg, 0.09) : "transparent"

                Behavior on color {
                    ColorAnimation {
                        duration: 140
                    }
                }

                Rectangle {
                    width: 3
                    height: parent.height - 20
                    radius: 1.5
                    visible: appItem.selected
                    color: theme.accent
                    anchors.left: parent.left
                    anchors.leftMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 12
                    spacing: 12

                    Rectangle {
                        width: 32
                        height: 32
                        radius: 7
                        color: appItem.selected ? theme.withAlpha(theme.fg, 0.1) : theme.withAlpha(theme.fg, 0.05)

                        IconImage {
                            id: appIcon
                            anchors.centerIn: parent
                            width: 20
                            height: 20
                            mipmap: true
                            visible: appItem.hasIcon
                            source: appItem.iconSource
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !appItem.hasIcon
                            text: appItem.fallbackGlyph
                            font.pixelSize: 14
                            font.family: "Font Awesome 7 Free Solid"
                            color: appItem.selected ? theme.fg : theme.withAlpha(theme.fg, 0.72)
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            text: appItem.label
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: appItem.selected ? theme.fg : theme.withAlpha(theme.fg, 0.88)
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            visible: appItem.hasDescription
                            text: appItem.description
                            font.pixelSize: 10
                            color: appItem.selected ? theme.withAlpha(theme.fg, 0.68) : theme.withAlpha(theme.fg, 0.45)
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.selectedIndex = appItem.index
                    onClicked: {
                        root.selectedIndex = appItem.index;
                        root.activateSelected();
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: root.visibleCount === 0
                text: "No matching apps"
                font.pixelSize: 12
                color: theme.withAlpha(theme.fg, 0.45)
            }
        }
    }
}
