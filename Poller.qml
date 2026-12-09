import Quickshell
import Quickshell.Io
import QtQuick

Scope {
    id: root

    property string value: ""
    property string command: ""
    property int interval: 3000

    function refresh() {
        proc.running = true;
    }

    Process {
        id: proc
        running: true
        command: ["sh", "-c", root.command]
        stdout: StdioCollector {
            onStreamFinished: root.value = this.text.trim()
        }
    }

    Timer {
        repeat: true
        running: true
        interval: root.interval
        onTriggered: proc.running = true
    }
}
