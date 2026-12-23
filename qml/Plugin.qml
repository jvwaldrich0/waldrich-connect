// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// What a plugin of KDE Connect does on the device that is open.
Remote {
    required property var app
    property string name
    path: app.device ? app.device.path + "/" + name : ""
    iface: "org.kde.kdeconnect.device." + name
    on: app.has(name)
    onFailed: (method, error) => app.toast(error, "error")
}
