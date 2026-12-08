import QtQuick
import Quickshell.Io

Item {
    id: root

    // Newest first. Each entry mirrors the ancs4linux ShowNotification JSON.
    property var items: []

    readonly property int count: items.length

    // Listener health, surfaced by the panel's footer.
    property bool ready: false
    property string lastError: ""

    signal received(var item)

    function handleLine(line) {
        line = (line || "").trim();
        if (!line)
            return;

        let msg = null;
        try {
            msg = JSON.parse(line);
        } catch (e) {
            return;
        }
        if (!msg || !msg.kind)
            return;

        if (msg.kind === "ready") {
            root.ready = true;
            root.lastError = "";
        } else if (msg.kind === "show") {
            const entry = {
                id: msg.id,
                deviceHandle: msg.device_handle || "",
                deviceName: msg.device_name || "",
                appId: msg.app_id || "",
                appName: msg.app_name || "iOS",
                title: msg.title || "",
                body: msg.body || "",
                positive: msg.positive_action || "",
                negative: msg.negative_action || "",
                ts: Date.now()
            };
            const rest = root.items.filter(n => !(n.id === entry.id && n.deviceHandle === entry.deviceHandle));
            root.items = [entry].concat(rest).slice(0, 50);
            root.received(entry);
        } else if (msg.kind === "dismiss") {
            root.items = root.items.filter(n => n.id !== msg.id);
        } else if (msg.kind === "error") {
            root.ready = false;
            root.lastError = msg.message || "listener error";
            console.warn("ios-notifications:", msg.message);
        }
    }

    function removeLocal(item) {
        root.items = root.items.filter(n => !(n.id === item.id && n.deviceHandle === item.deviceHandle));
    }

    function dismiss(item) {
        removeLocal(item);
        if (!item.deviceHandle || item.deviceHandle === "preview")
            return;
        actionProc.exec(["gdbus", "call", "--system", "--dest", "ancs4linux.Observer", "--object-path", "/", "--method", "ancs4linux.Observer.InvokeDeviceAction", item.deviceHandle, String(item.id), "false"]);
    }

    function invoke(item, positive) {
        if (!item.deviceHandle || item.deviceHandle === "preview")
            return;
        actionProc.exec(["gdbus", "call", "--system", "--dest", "ancs4linux.Observer", "--object-path", "/", "--method", "ancs4linux.Observer.InvokeDeviceAction", item.deviceHandle, String(item.id), positive ? "true" : "false"]);
    }

    function clearAll() {
        root.items = [];
    }

    function preview() {
        handleLine(JSON.stringify({
            kind: "show",
            device_name: "iPhone",
            device_handle: "preview",
            app_id: "com.apple.MobileSMS",
            app_name: "Messages",
            id: 2147483647,
            title: "Preview notification",
            body: "iOS notifications will appear here with their app, title and content.",
            positive_action: "Reply",
            negative_action: "Dismiss"
        }));
    }

    Process {
        id: listener
        command: ["/usr/bin/python3", "/home/ayakashi/.config/quickshell/ios-notifications.py"]
        running: true

        stdout: SplitParser {
            onRead: line => root.handleLine(line)
        }

        onExited: {
            root.ready = false;
            listenerRetry.restart();
        }
    }

    Timer {
        id: listenerRetry
        interval: 10000
        onTriggered: listener.running = true
    }

    Process {
        id: actionProc
        running: false
    }
}
