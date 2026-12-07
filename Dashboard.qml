import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Wayland

PanelWindow {
    id: root

    required property var shell

    property bool open: false

    property int pendingVolume: -1
    property bool applyingVolume: false
    property int optimisticVolume: -1

    property string pendingPanel: ""
    property bool panelSeenOpen: false
    property bool panelWatchActive: false
    property double panelWatchStart: 0
    property bool restoreBarOff: false

    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null

    readonly property var volParts: (vol.value || "0|0").split("|")
    readonly property int volPct: Math.max(0, Math.min(100, parseInt(volParts[0], 10) || 0))
    readonly property bool volMuted: ((volParts[1] || "0") + "").trim() === "1"
    readonly property int shownVolume: optimisticVolume >= 0 ? optimisticVolume : volPct

    onVolPctChanged: {
        if (optimisticVolume >= 0 && Math.abs(volPct - optimisticVolume) <= 1)
            optimisticVolume = -1;
    }

    readonly property var batParts: (bat.value || "").trim().split(/\r?\n/)
    readonly property string batRaw: (batParts[0] || "").trim().toLowerCase()
    readonly property int batPct: Math.max(0, Math.min(100, parseInt((batParts[1] ?? batParts[0] ?? "0").trim(), 10) || 0))
    readonly property string batStatus: (batRaw === "full" || batPct >= 100) ? "Fully charged" : (batRaw === "charging") ? "Charging" : (batPct <= 15) ? "Low battery" : (batRaw === "discharging") ? "On battery" : (batRaw || "Unknown")

    readonly property string btState: (bt.value || "").trim()
    readonly property bool btOn: btState !== "" && btState !== "off"
    readonly property string btLabel: !btOn ? "Off" : (btState === "on" ? "On" : btState)

    readonly property string netName: (net.value || "").trim()
    readonly property bool wifiOn: (wifiRadio.value || "").trim() === "enabled"
    readonly property bool netConnected: netName !== "" && netName !== "Disconnected"
    readonly property string netLabel: !wifiOn ? "Off" : (netConnected ? netName : "Not connected")

    readonly property var activeWs: {
        const list = Hyprland.workspaces.values || [];
        return list.find(w => w.active) || null;
    }

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    color: "transparent"
    visible: open || panel.opacity > 0.01
    exclusiveZone: 0

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-dashboard"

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

    function show() {
        themeSwitcher.hide();
        open = true;
    }

    function hide() {
        open = false;
    }

    function toggle() {
        if (open)
            hide();
        else
            show();
    }

    function batteryIcon() {
        if (batRaw === "charging")
            return "battery_charging_full";
        if (batPct <= 10)
            return "battery_android_0";
        if (batPct <= 25)
            return "battery_android_1";
        if (batPct <= 40)
            return "battery_android_2";
        if (batPct <= 55)
            return "battery_android_3";
        if (batPct <= 70)
            return "battery_android_4";
        if (batPct <= 85)
            return "battery_android_5";
        if (batPct < 100)
            return "battery_android_6";
        return "battery_android_full";
    }

    function batteryAccent() {
        if (batPct <= 15)
            return shell.colors.theme_bad || "#f38ba8";
        if (batRaw === "charging" || batPct >= 100)
            return shell.colors.theme_good || "#30d158";
        if (batPct <= 30)
            return shell.colors.theme_warn || "#f9e2af";
        return shell.colors.theme_accent || "#89b4fa";
    }

    function toggleMute() {
        muteProc.command = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"];
        muteProc.running = true;
        Qt.callLater(() => vol.refresh());
    }

    function setVolume(percent) {
        const value = Math.max(0, Math.min(100, Math.round(percent)));
        optimisticVolume = value;
        pendingVolume = value;
        volSettleTimer.restart();
        flushVolume();
    }

    function flushVolume() {
        if (pendingVolume < 0 || applyingVolume)
            return;
        const value = pendingVolume;
        pendingVolume = -1;
        applyingVolume = true;
        // Dragging the slider is also an explicit "make sound" gesture.
        volSetProc.command = ["sh", "-c", "wpctl set-volume @DEFAULT_AUDIO_SINK@ " + value + "% && wpctl set-mute @DEFAULT_AUDIO_SINK@ 0"];
        volSetProc.running = true;
    }

    function toggleBt() {
        btToggleProc.command = ["bluetoothctl", "power", root.btOn ? "off" : "on"];
        btToggleProc.running = true;
        btPollTimer.restart();
    }

    function toggleWifi() {
        wifiToggleProc.command = ["nmcli", "radio", "wifi", root.wifiOn ? "off" : "on"];
        wifiToggleProc.running = true;
        wifiPollTimer.restart();
    }

    readonly property var omarchyPanels: ({
            sound: "volume",
            battery: "battery",
            bluetooth: "bluetooth",
            network: "wifi"
        })

    // Omarchy's audio/network/bluetooth/power panels live inside the notch
    // bar. When the bar is hidden, the panel opens off-screen, so reveal the
    // notch for the lifetime of the panel and put it back afterwards.
    function openOmarchyPanel(kind) {
        pendingPanel = omarchyPanels[kind] || kind;
        hide();
        panelSeenOpen = false;
        panelWatchActive = true;
        panelWatchStart = Date.now();
        panelWatchTimer.stop();

        barShowProc.command = ["sh", "-c", "flag=\"$HOME/.local/state/omarchy/toggles/bar-off\"; if [ -f \"$flag\" ]; then rm -f \"$flag\"; echo hidden; else echo shown; fi"];
        barShowProc.running = true;
    }

    function finishOmarchyPanel() {
        panelWatchActive = false;
        panelWatchTimer.stop();
        if (!restoreBarOff)
            return;
        restoreBarOff = false;
        barRestoreProc.command = ["sh", "-c", "touch \"$HOME/.local/state/omarchy/toggles/bar-off\""];
        barRestoreProc.running = true;
    }

    Poller {
        id: vol
        interval: 250
        command: "wpctl get-volume @DEFAULT_AUDIO_SINK@ | awk '{printf \"%d|%s\", $2*100, ($3==\"[MUTED]\" ? \"1\" : \"0\")}'"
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

    Timer {
        id: volSettleTimer
        interval: 900
        onTriggered: root.optimisticVolume = -1
    }

    Timer {
        id: btPollTimer
        interval: 600
        onTriggered: bt.refresh()
    }

    Timer {
        id: wifiPollTimer
        interval: 900
        onTriggered: {
            wifiRadio.refresh();
            net.refresh();
        }
    }

    Timer {
        id: barOpenDelay
        interval: 380
        onTriggered: {
            panelOpenProc.command = ["omarchy-shell", "mike.notch", "cornerPanel", root.pendingPanel];
            panelOpenProc.running = true;
        }
    }

    Process {
        id: barShowProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.restoreBarOff = this.text.trim() === "hidden";
                barOpenDelay.restart();
            }
        }
    }

    Process {
        id: panelOpenProc
        running: false
        onExited: {
            root.panelWatchStart = Date.now();
            panelWatchTimer.restart();
        }
    }

    Timer {
        id: panelWatchTimer
        interval: 450
        repeat: true
        onTriggered: {
            if (!inspectPanelProc.running)
                inspectPanelProc.running = true;
        }
    }

    Process {
        id: inspectPanelProc
        running: false
        command: ["omarchy-shell", "mike.notch", "cornersState"]
        stdout: StdioCollector {
            onStreamFinished: {
                const text = this.text.trim();
                if (!text)
                    return;
                let state = null;
                try {
                    state = JSON.parse(text);
                } catch (e) {
                    return;
                }
                if (!state)
                    return;
                if (state.popout) {
                    root.panelSeenOpen = true;
                } else if (root.panelSeenOpen) {
                    root.finishOmarchyPanel();
                } else if (Date.now() - root.panelWatchStart > 4000) {
                    root.finishOmarchyPanel();
                }
            }
        }
    }

    Process {
        id: barRestoreProc
        running: false
    }

    Process {
        id: muteProc
        running: false
    }
    Process {
        id: volSetProc
        running: false

        onExited: {
            root.applyingVolume = false;
            vol.refresh();
            root.flushVolume();
        }
    }
    Process {
        id: btToggleProc
        running: false
    }
    Process {
        id: wifiToggleProc
        running: false
    }

    SystemClock {
        id: dashClock
        precision: SystemClock.Minutes
    }

    Rectangle {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.open ? 16 : -44
        opacity: root.open ? 1 : 0
        scale: root.open ? 1 : 0.96
        transformOrigin: Item.Top
        implicitWidth: Math.min(840, Math.max(600, root.width - 240))
        implicitHeight: content.implicitHeight + 32
        radius: 22
        color: shell.withAlpha(shell.colors.theme_bg || "#1e1e2e", 0.97)
        border.width: 1
        border.color: shell.withAlpha(shell.colors.theme_border || "#45475a", 0.4)

        focus: root.open
        Keys.onEscapePressed: root.hide()

        Behavior on y {
            NumberAnimation {
                duration: 260
                easing.type: Easing.OutCubic
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: 200
                easing.type: Easing.OutCubic
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: 280
                easing.type: Easing.OutBack
                easing.overshoot: 1.08
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: mouse => mouse.accepted = true
        }

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 9
            anchors.leftMargin: 26
            anchors.rightMargin: 26
            height: 2
            radius: 1
            opacity: 0.9
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0.0
                    color: "transparent"
                }
                GradientStop {
                    position: 0.5
                    color: shell.colors.theme_accent || "#89b4fa"
                }
                GradientStop {
                    position: 1.0
                    color: "transparent"
                }
            }
        }

        ColumnLayout {
            id: content
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 9

                Rectangle {
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    radius: 9
                    color: shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.16)
                    border.width: 1
                    border.color: shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.4)

                    Text {
                        anchors.centerIn: parent
                        text: "tune"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 16
                        font.variableAxes: ({
                                "FILL": 1,
                                "wght": 500
                            })
                        color: shell.colors.theme_accent || "#89b4fa"
                    }
                }

                ColumnLayout {
                    spacing: 0
                    Text {
                        text: "Control Center"
                        font.pixelSize: 13
                        font.weight: 700
                        color: shell.colors.theme_fg || "#cdd6f4"
                    }
                    Text {
                        text: Qt.formatDateTime(dashClock.date, "ddd dd MMM")
                        font.pixelSize: 9
                        color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.8)
                    }
                }

                Item {
                    Layout.fillWidth: true
                }

                Text {
                    text: "esc"
                    font.pixelSize: 9
                    color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.7)
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 4
                columnSpacing: 10
                rowSpacing: 10

                Rectangle {
                    Layout.columnSpan: 2
                    Layout.fillWidth: true
                    Layout.minimumHeight: 132
                    implicitHeight: 132
                    radius: 18
                    color: shell.withAlpha(shell.colors.theme_bg_alt || "#353543", 0.5)
                    border.width: 1
                    border.color: shell.withAlpha(shell.colors.theme_border || "#45475a", 0.3)

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 14

                        CoverImage {
                            imageSize: 62
                            artUrl: root.player ? (root.player.trackArtUrl || "") : ""
                        }

                        Rectangle {
                            visible: !root.player || !root.player.trackArtUrl
                            Layout.preferredWidth: 62
                            Layout.preferredHeight: 62
                            radius: 14
                            color: shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.14)
                            border.width: 1
                            border.color: shell.withAlpha(shell.colors.theme_accent || "#89b4fa", 0.3)

                            Text {
                                anchors.centerIn: parent
                                text: "music_note"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 24
                                color: shell.colors.theme_accent || "#89b4fa"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    Layout.fillWidth: true
                                    text: root.player ? (root.player.trackTitle || "Unknown track") : "Nothing playing"
                                    font.pixelSize: 15
                                    font.weight: 700
                                    color: shell.colors.theme_fg || "#cdd6f4"
                                    elide: Text.ElideRight
                                }

                                EqualizerBars {
                                    visible: root.player && root.player.isPlaying
                                    playing: root.player ? root.player.isPlaying : false
                                    barMaxHeight: 15
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.player ? (root.player.trackArtist || "Unknown artist") : "Play something and it will show up here"
                                font.pixelSize: 10
                                color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.9)
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: root.player && root.player.trackAlbum
                                text: root.player ? (root.player.trackAlbum || "") : ""
                                font.pixelSize: 9
                                color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.65)
                                elide: Text.ElideRight
                            }
                        }

                        RowLayout {
                            spacing: 8

                            CircleButton {
                                icon: "skip_previous"
                                iconSize: 18
                                filled: true
                                active: root.player && root.player.canGoPrevious
                                onClicked: {
                                    if (root.player)
                                        root.player.previous();
                                }
                            }

                            CircleButton {
                                icon: root.player && root.player.isPlaying ? "pause" : "play_arrow"
                                size: 46
                                iconSize: 24
                                accent: true
                                filled: true
                                active: root.player && root.player.canTogglePlaying
                                onClicked: {
                                    if (root.player)
                                        root.player.togglePlaying();
                                }
                            }

                            CircleButton {
                                icon: "skip_next"
                                iconSize: 18
                                filled: true
                                active: root.player && root.player.canGoNext
                                onClicked: {
                                    if (root.player)
                                        root.player.next();
                                }
                            }
                        }
                    }
                }

                DashTile {
                    Layout.columnSpan: 2
                    Layout.fillWidth: true
                    Layout.minimumHeight: 132
                    icon: "view_week"
                    label: "Workspaces"
                    value: root.activeWs ? String(root.activeWs.id) : "—"
                    hint: root.activeWs ? (root.activeWs.toplevels.values.length + " window" + (root.activeWs.toplevels.values.length === 1 ? "" : "s")) : "No workspace"
                    onClicked: {
                        if (root.activeWs)
                            root.activeWs.activate();
                    }

                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        width: wsRow.width + 14
                        height: 30

                        Rectangle {
                            anchors.fill: parent
                            radius: 10
                            color: shell.withAlpha(shell.colors.theme_bg || "#1e1e2e", 0.5)
                            border.width: 1
                            border.color: shell.withAlpha(shell.colors.theme_border || "#45475a", 0.35)
                        }

                        Row {
                            id: wsRow
                            anchors.centerIn: parent
                            spacing: 4

                            Repeater {
                                model: Hyprland.workspaces

                                delegate: Rectangle {
                                    id: wsPill
                                    required property var modelData

                                    property bool current: modelData.active

                                    width: current ? 32 : 26
                                    height: 22
                                    radius: 7
                                    color: current ? (shell.colors.theme_accent || "#89b4fa") : modelData.urgent ? shell.withAlpha(shell.colors.theme_bad || "#f38ba8", 0.85) : wsHover.hovered ? shell.withAlpha(shell.colors.theme_fg || "#cdd6f4", 0.12) : "transparent"

                                    Behavior on width {
                                        NumberAnimation {
                                            duration: 220
                                            easing.type: Easing.OutCubic
                                        }
                                    }
                                    Behavior on color {
                                        ColorAnimation {
                                            duration: 160
                                        }
                                    }

                                    HoverHandler {
                                        id: wsHover
                                        enabled: !wsPill.current
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: wsPill.modelData.id
                                        font.pixelSize: 10
                                        font.weight: 700
                                        color: wsPill.current ? (shell.colors.theme_bg || "#1e1e2e") : shell.withAlpha(shell.colors.theme_fg || "#cdd6f4", 0.8)
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: wsPill.modelData.activate()
                                    }
                                }
                            }
                        }
                    }
                }

                DashTile {
                    Layout.fillWidth: true
                    icon: root.volMuted ? "volume_off" : (root.shownVolume <= 0 ? "volume_mute" : (root.shownVolume < 50 ? "volume_down" : "volume_up"))
                    label: "Sound"
                    value: root.shownVolume + "%"
                    hint: root.volMuted ? "Muted · drag to unmute" : "Drag to set volume"
                    accent: root.volMuted ? (shell.colors.theme_fg_muted || "#9aa1b7") : (shell.colors.theme_accent || "#89b4fa")
                    onClicked: root.toggleMute()
                    onRightClicked: root.openOmarchyPanel("sound")

                    Item {
                        id: volumeSlider
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 18

                        property bool dragging: false
                        readonly property bool hot: dragging || hover.hovered
                        readonly property real fraction: Math.max(0, Math.min(1, root.shownVolume / 100))

                        function valueAt(x) {
                            return Math.max(0, Math.min(100, Math.round((x / width) * 100)));
                        }

                        HoverHandler {
                            id: hover
                        }

                        Rectangle {
                            id: volTrack
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            height: volumeSlider.hot ? 6 : 4
                            radius: height / 2
                            color: shell.withAlpha(shell.colors.theme_border || "#45475a", 0.55)

                            Behavior on height {
                                NumberAnimation {
                                    duration: 120
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Rectangle {
                                width: volTrack.width * volumeSlider.fraction
                                height: parent.height
                                radius: parent.radius
                                color: root.volMuted ? shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.6) : (shell.colors.theme_accent || "#89b4fa")
                            }
                        }

                        Rectangle {
                            id: volKnob
                            width: volumeSlider.hot ? 11 : 8
                            height: width
                            radius: width / 2
                            x: Math.max(0, Math.min(volTrack.width - width, volTrack.width * volumeSlider.fraction - width / 2))
                            anchors.verticalCenter: volTrack.verticalCenter
                            color: shell.colors.theme_fg || "#cdd6f4"
                            border.width: 2
                            border.color: root.volMuted ? shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.7) : (shell.colors.theme_accent || "#89b4fa")
                            opacity: volumeSlider.hot ? 1 : 0.85

                            Behavior on width {
                                NumberAnimation {
                                    duration: 120
                                    easing.type: Easing.OutCubic
                                }
                            }
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 120
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            anchors.topMargin: -6
                            anchors.bottomMargin: -6
                            cursorShape: Qt.PointingHandCursor
                            preventStealing: true

                            onPressed: mouse => {
                                volumeSlider.dragging = true;
                                root.setVolume(volumeSlider.valueAt(mouse.x));
                            }
                            onPositionChanged: mouse => {
                                if (volumeSlider.dragging)
                                    root.setVolume(volumeSlider.valueAt(mouse.x));
                            }
                            onReleased: mouse => {
                                if (!volumeSlider.dragging)
                                    return;
                                root.setVolume(volumeSlider.valueAt(mouse.x));
                                volumeSlider.dragging = false;
                            }
                            onCanceled: volumeSlider.dragging = false
                        }
                    }
                }

                DashTile {
                    Layout.fillWidth: true
                    icon: root.batteryIcon()
                    label: "Battery"
                    value: root.batPct + "%"
                    hint: root.batStatus
                    accent: root.batteryAccent()
                    onRightClicked: root.openOmarchyPanel("battery")

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 4
                        radius: 2
                        color: shell.withAlpha(shell.colors.theme_border || "#45475a", 0.5)

                        Rectangle {
                            width: parent.width * root.batPct / 100
                            height: parent.height
                            radius: 2
                            color: root.batteryAccent()

                            Behavior on width {
                                NumberAnimation {
                                    duration: 300
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
                    }
                }

                DashTile {
                    Layout.fillWidth: true
                    icon: "bluetooth"
                    label: "Bluetooth"
                    value: root.btLabel
                    hint: root.btOn ? "Click to turn off" : "Click to turn on"
                    accent: root.btOn ? (shell.colors.theme_accent || "#89b4fa") : (shell.colors.theme_fg_muted || "#9aa1b7")
                    on: root.btOn
                    showDot: true
                    onClicked: root.toggleBt()
                    onRightClicked: root.openOmarchyPanel("bluetooth")

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.btOn ? "devices connected" : "adapter off"
                        font.pixelSize: 9
                        color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.6)
                    }
                }

                DashTile {
                    Layout.fillWidth: true
                    icon: root.wifiOn ? (root.netConnected ? "wifi" : "wifi_find") : "wifi_off"
                    label: "Network"
                    value: root.netLabel
                    hint: root.wifiOn ? (root.netConnected ? "Click to turn Wi-Fi off" : "Click to turn Wi-Fi off") : "Click to turn Wi-Fi on"
                    accent: root.netConnected ? (shell.colors.theme_good || "#30d158") : (shell.colors.theme_fg_muted || "#9aa1b7")
                    on: root.wifiOn && root.netConnected
                    showDot: true
                    onClicked: root.toggleWifi()
                    onRightClicked: root.openOmarchyPanel("network")

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.wifiOn ? "Wi-Fi enabled" : "Wi-Fi disabled"
                        font.pixelSize: 9
                        color: shell.withAlpha(shell.colors.theme_fg_muted || "#9aa1b7", 0.6)
                    }
                }
            }
        }
    }
}
