import QtQuick
import QtQuick.Layouts
import Quickshell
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

    // * Search
    property string query: ""
    property int selectedIndex: 0

    // Maps desktop entry key -> live DesktopEntry instance for execution
    property var entriesByKey: ({})

    function resolveIconSource(iconName) {
        if (!iconName)
            return "";
        if (iconName.startsWith("/") || iconName.startsWith("file://") || iconName.startsWith("image://"))
            return iconName;
        return Quickshell.iconPath(iconName, true) || "";
    }

    readonly property var apps: {
        const raw = DesktopEntries.applications && DesktopEntries.applications.values ? Array.from(DesktopEntries.applications.values) : [];
        const map = {};
        const list = [];

        for (let i = 0; i < raw.length; i++) {
            const entry = raw[i];
            if (!entry || !entry.name)
                continue;

            const key = String(entry.id || ("entry-" + i));
            map[key] = entry;
            list.push({
                key: key,
                appId: i,
                label: entry.name,
                description: entry.comment || entry.genericName || "",
                iconSource: resolveIconSource(entry.icon || ""),
                fallbackGlyph: "\uf009"
            });
        }

        list.sort((a, b) => a.label.localeCompare(b.label, undefined, {
                sensitivity: "base"
            }));
        entriesByKey = map;
        return list;
    }

    function computeFilteredApps() {
        const q = root.query.trim().toLowerCase();
        if (!q)
            return root.apps;

        return root.apps.filter(a => {
            const labelMatch = a.label.toLowerCase().includes(q);
            const descMatch = (a.description || "").toLowerCase().includes(q);
            return labelMatch || descMatch;
        });
    }

    function refreshList() {
        const matches = computeFilteredApps();
        if (matches.length === 0) {
            selectedIndex = 0;
        } else if (selectedIndex >= matches.length) {
            selectedIndex = matches.length - 1;
        }
        appList.sync(matches);
    }

    onQueryChanged: refreshList()
    onAppsChanged: refreshList()

    // * Dimensions
    property int rowGap: 6
    property int rowHeight: 50
    property int maxVisibleRows: 5
    readonly property int visibleCount: visibleAppsModel.count

    signal appLaunched(var app)

    function move(delta) {
        if (visibleCount === 0)
            return;
        selectedIndex = (selectedIndex + delta + visibleCount) % visibleCount;
        appList.positionViewAtIndex(selectedIndex, ListView.Contain);
    }

    function launchEntry(chosen) {
        if (!chosen)
            return;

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
            description: chosen.description,
            icon: chosen.iconSource
        });
        root.query = "";
        shell.active = "none";
    }

    function activateSelected() {
        if (visibleCount === 0)
            return;
        launchEntry(visibleAppsModel.get(selectedIndex));
    }

    Component.onCompleted: refreshList()

    onVisibleChanged: {
        if (visible) {
            selectedIndex = 0;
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
                readonly property bool hasIcon: appItem.iconSource.length > 0 && appIcon.status === Image.Ready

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
