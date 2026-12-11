import QtQuick

// ListView with the shared list animation: rows slide+fade in/out, and the
// remaining rows glide to their new positions. `sync()` reconciles a ListModel
// in place (remove / move / insert) so those transitions actually run instead
// of the list resetting.
ListView {
    id: list

    clip: true
    spacing: 6
    boundsBehavior: Flickable.StopAtBounds

    // Kept as properties so every panel animates the same way.
    property real slideDistance: 30
    property int slideDuration: 280
    property int addOpacityDuration: 220
    property int removeSlideDuration: 220
    property int removeOpacityDuration: 180

    add: Transition {
        ParallelAnimation {
            NumberAnimation {
                property: "opacity"
                from: 0
                to: 1
                duration: list.addOpacityDuration
            }
            NumberAnimation {
                property: "x"
                from: list.slideDistance
                to: 0
                duration: list.slideDuration
                easing.type: Easing.OutCubic
            }
        }
    }

    remove: Transition {
        ParallelAnimation {
            NumberAnimation {
                property: "opacity"
                to: 0
                duration: list.removeOpacityDuration
            }
            NumberAnimation {
                property: "x"
                to: -list.slideDistance
                duration: list.removeSlideDuration
                easing.type: Easing.InCubic
            }
        }
    }

    displaced: Transition {
        NumberAnimation {
            properties: "x,y"
            duration: list.slideDuration
            easing.type: Easing.OutCubic
        }
    }

    move: Transition {
        NumberAnimation {
            properties: "x,y"
            duration: list.slideDuration
            easing.type: Easing.OutCubic
        }
    }

    // Reconcile the current ListModel with `rows` without resetting it.
    // keyFn defaults to a `key` field on each row.
    function sync(rows, keyFn) {
        const model = list.model;
        if (!model || typeof model.get !== "function" || typeof model.remove !== "function")
            return;

        const keyOf = keyFn || function (row) {
            return row.key;
        };
        const items = rows || [];
        const wanted = {};
        for (let i = 0; i < items.length; i++)
            wanted[keyOf(items[i])] = true;

        // 1. rows that disappeared
        for (let i = model.count - 1; i >= 0; i--) {
            if (!wanted[keyOf(model.get(i))])
                model.remove(i);
        }

        // 2. walk the target order: keep, move into place, or insert
        for (let i = 0; i < items.length; i++) {
            const row = items[i];
            if (i < model.count && keyOf(model.get(i)) === keyOf(row)) {
                mergeRow(i, row);
                continue;
            }
            let from = -1;
            for (let k = i + 1; k < model.count; k++) {
                if (keyOf(model.get(k)) === keyOf(row)) {
                    from = k;
                    break;
                }
            }
            if (from >= 0) {
                model.move(from, i, 1);
                mergeRow(i, row);
            } else {
                model.insert(i, row);
            }
        }
    }

    function mergeRow(i, row) {
        const current = list.model.get(i);
        for (const key in row) {
            if (current[key] !== row[key])
                list.model.setProperty(i, key, row[key]);
        }
    }
}
