#!/usr/bin/env python3
"""Listen to ancs4linux observer signals and emit one JSON line per event.

Runs as a child of the Quickshell config. Requires the current user to be in
the ancs4linux group (installed by ancs4linux's install.sh). Output:

  {"kind": "ready"}
  {"kind": "show", ...ancs4linux notification fields...}
  {"kind": "dismiss", "id": 123}
  {"kind": "error", "message": "..."}
"""

import json
import sys

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib

BUS_NAME = "ancs4linux.Observer"
INTERFACE = "ancs4linux.Observer"
OBJECT_PATH = "/"


def emit(payload):
    sys.stdout.write(json.dumps(payload) + "\n")
    sys.stdout.flush()


def on_signal(_conn, _sender, _path, _iface, member, params, _data):
    try:
        args = params.unpack()
    except Exception:
        return

    if member == "ShowNotification":
        try:
            data = json.loads(args[0])
        except Exception:
            return
        if isinstance(data, dict):
            data["kind"] = "show"
            emit(data)
    elif member == "DismissNotification":
        try:
            emit({"kind": "dismiss", "id": int(args[0])})
        except Exception:
            return


def add_match(conn, rule):
    conn.call_sync(
        "org.freedesktop.DBus",
        "/org/freedesktop/DBus",
        "org.freedesktop.DBus",
        "AddMatch",
        GLib.Variant("(s)", (rule,)),
        None,
        Gio.DBusCallFlags.NONE,
        -1,
        None,
    )


def main():
    try:
        conn = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
    except Exception as exc:
        emit({"kind": "error", "message": f"system bus unavailable: {exc}"})
        return 1

    for member in ("ShowNotification", "DismissNotification"):
        rule = (
            f"type='signal',interface='{INTERFACE}',"
            f"member='{member}'"
        )
        try:
            add_match(conn, rule)
        except Exception as exc:
            emit({"kind": "error", "message": f"AddMatch failed: {exc}"})
            return 1

    conn.signal_subscribe(
        BUS_NAME,
        INTERFACE,
        None,
        OBJECT_PATH,
        None,
        Gio.DBusSignalFlags.NONE,
        on_signal,
        None,
    )

    emit({"kind": "ready"})
    GLib.MainLoop().run()
    return 0


if __name__ == "__main__":
    sys.exit(main())
