import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    id: root

    width: pill.width
    height: pill.height
    anchors.centerIn: pill

    property bool confirmDestructive: true

    readonly property int padX: 16
    readonly property int tileH: 54
    readonly property int tileW: 100
    readonly property int tileGap: 8
    readonly property int iconSize: Math.round(Math.min(tileW, tileH) * 0.32)
    readonly property real stripWidth: options.length * tileW + (options.length - 1) * tileGap

    property int openCount: 0
    property int armedIndex: -1
    property real armProgress: 0
    property int selectedIndex: 0

    readonly property real preferredWidth: stripWidth + padX * 2
    readonly property real preferredHeight: 14 + picker.implicitHeight + 14

    readonly property var options: [
        {
            id: "reboot",
            label: "Reboot",
            icon: "restart_alt",
            danger: true
        },
        {
            id: "shutdown",
            label: "Power Off",
            icon: "power_settings_new",
            danger: true
        },
    ]

    signal actionTriggered(string actionId)

    Process {
        id: powerProc
        running: false
    }

    onActionTriggered: actionId => {
        if (actionId === "reboot") {
            powerProc.command = ["systemctl", "reboot"];
            powerProc.running = true;
        } else if (actionId === "shutdown") {
            powerProc.command = ["systemctl", "poweroff"];
            powerProc.running = true;
        }
    }

    visible: opacity > 0.01
    opacity: shell.active === "powerButtons" ? 1 : 0

    Behavior on opacity {
        NumberAnimation {
            duration: shell.active === "powerButtons" ? 320 : 160
            easing.type: shell.active === "powerButtons" ? Easing.OutQuint : Easing.OutCubic
        }
    }

    onVisibleChanged: {
        disarm();
        if (visible) {
            selectedIndex = 0;
            openCount++;
            Qt.callLater(() => keys.forceActiveFocus());
        }
    }

    onSelectedIndexChanged: {
        if (armedIndex !== -1 && armedIndex !== selectedIndex)
            disarm();
    }

    function move(delta) {
        selectedIndex = (selectedIndex + delta + options.length) % options.length;
    }

    function disarm() {
        armedIndex = -1;
        armTimer.stop();
        armAnim.stop();
        armProgress = 0;
    }

    function trigger(i) {
        const o = options[i];
        if (o.danger && confirmDestructive && armedIndex !== i) {
            armedIndex = i;
            armTimer.restart();
            armAnim.restart();
            return;
        }
        disarm();
        actionTriggered(o.id);
    }

    Timer {
        id: armTimer
        interval: 3000
        onTriggered: root.disarm()
    }

    NumberAnimation {
        id: armAnim
        to: 0
        from: 1
        target: root
        duration: 3000
        property: "armProgress"
    }

    Item {
        id: keys
        focus: true
        anchors.fill: parent

        Keys.onPressed: event => {
            event.accepted = true;
            switch (event.key) {
            case Qt.Key_Left:
                root.move(-1);
                break;
            case Qt.Key_Right:
                root.move(1);
                break;
            case Qt.Key_Return:
            case Qt.Key_Enter:
            case Qt.Key_Space:
                root.trigger(root.selectedIndex);
                break;
            case Qt.Key_Escape:
                shell.active = "none";
                break;
            default:
                event.accepted = false;
            }
        }
    }

    Column {
        id: picker
        spacing: 10
        anchors.topMargin: 14
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter

        Item {
            id: strip
            height: root.tileH
            width: root.stripWidth

            // layer 1: resting tile backgrounds
            Repeater {
                model: root.options

                Rectangle {
                    required property int index
                    radius: 12
                    width: root.tileW
                    height: root.tileH
                    x: index * (root.tileW + root.tileGap)
                    color: theme.withAlpha(theme.fg, 0.06)
                }
            }

            // layer 2: one highlight that glides between tiles
            Rectangle {
                id: highlight
                radius: 12
                width: root.tileW
                height: root.tileH
                color: theme.accent
                x: root.selectedIndex * (root.tileW + root.tileGap)

                Behavior on x {
                    NumberAnimation {
                        duration: 260
                        easing.overshoot: 0.9
                        easing.type: Easing.OutBack
                    }
                }
            }

            Repeater {
                model: root.options

                delegate: Item {
                    id: tile
                    required property int index
                    required property var modelData

                    property real appear: 1
                    readonly property bool selected: index === root.selectedIndex
                    readonly property bool armed: index === root.armedIndex

                    opacity: appear
                    width: root.tileW
                    height: root.tileH
                    scale: 0.82 + 0.18 * appear
                    transform: Translate {
                        x: index * (root.tileW + root.tileGap)
                        y: (1 - tile.appear) * 10
                    }

                    SequentialAnimation {
                        id: enterAnim
                        PropertyAction {
                            value: 0
                            target: tile
                            property: "appear"
                        }
                        PauseAnimation {
                            duration: tile.index * 45
                        }
                        NumberAnimation {
                            to: 1
                            target: tile
                            duration: 280
                            property: "appear"
                            easing.overshoot: 1.2
                            easing.type: Easing.OutBack
                        }
                    }

                    Connections {
                        target: root
                        function onOpenCountChanged() {
                            enterAnim.restart();
                        }
                    }

                    Item {
                        id: inner
                        anchors.fill: parent
                        scale: tileMouse.pressed ? 0.95 : 1

                        Behavior on scale {
                            NumberAnimation {
                                duration: 100
                                easing.type: Easing.OutQuad
                            }
                        }

                        Column {
                            spacing: 2
                            anchors.centerIn: parent

                            Item {
                                id: iconBox
                                width: root.iconSize + 4
                                height: root.iconSize + 4
                                anchors.horizontalCenter: parent.horizontalCenter

                                Text {
                                    anchors.centerIn: parent
                                    text: tile.modelData.icon
                                    font.pixelSize: root.iconSize
                                    scale: tile.selected ? 1.12 : 1
                                    font.family: "Material Symbols Rounded"
                                    color: tile.selected ? theme.bg : theme.withAlpha(theme.fg, 0.8)

                                    Behavior on color {
                                        ColorAnimation {
                                            duration: 200
                                        }
                                    }
                                    Behavior on scale {
                                        NumberAnimation {
                                            duration: 200
                                            easing.type: Easing.OutCubic
                                        }
                                    }
                                }

                                SequentialAnimation {
                                    running: tile.armed
                                    loops: Animation.Infinite
                                    onRunningChanged: if (!running) {
                                        iconBox.scale = 1;
                                    }

                                    NumberAnimation {
                                        to: 1.15
                                        duration: 450
                                        target: iconBox
                                        property: "scale"
                                        easing.type: Easing.InOutSine
                                    }
                                    NumberAnimation {
                                        to: 1
                                        duration: 450
                                        target: iconBox
                                        property: "scale"
                                        easing.type: Easing.InOutSine
                                    }
                                }
                            }

                            Text {
                                font.weight: 600
                                font.pixelSize: 10
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: tile.armed ? "Confirm" : tile.modelData.label
                                color: tile.selected ? theme.bg : theme.withAlpha(theme.fg, 0.6)

                                Behavior on color {
                                    ColorAnimation {
                                        duration: 200
                                    }
                                }
                            }
                        }

                        // countdown bar until the confirmation expires
                        Rectangle {
                            height: 2.5
                            radius: 1.25
                            visible: tile.armed
                            anchors.bottomMargin: 8
                            anchors.bottom: parent.bottom
                            color: theme.withAlpha(theme.bg, 0.55)
                            width: (root.tileW - 36) * root.armProgress
                            anchors.horizontalCenter: parent.horizontalCenter
                        }
                    }

                    MouseArea {
                        id: tileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor

                        onPositionChanged: root.selectedIndex = tile.index
                        onClicked: {
                            root.selectedIndex = tile.index;
                            root.trigger(tile.index);
                            keys.forceActiveFocus();
                        }
                    }
                }
            }
        }
    }
}
