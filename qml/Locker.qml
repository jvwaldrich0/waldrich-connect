// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kdeconnect

// Keeps the mouse for the device. It comes with KDE Connect, so it is loaded apart:
// without it the rest works the same.
QtObject {
    id: locker
    property var window
    readonly property bool can: PointerLocker.isSupported
    readonly property bool locked: PointerLocker.isLocked
    signal moved(point by)
    function lock(on) {
        PointerLocker.window = window;
        PointerLocker.isLocked = on;
    }
    property Connections heard: Connections {
        target: PointerLocker
        function onPointerMoved(delta) { if (PointerLocker.isLocked) locker.moved(delta); }
    }
    Component.onDestruction: if (PointerLocker.isLocked) PointerLocker.isLocked = false
}
