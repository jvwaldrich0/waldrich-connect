// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// The device at a glance: two columns, or one below the other with less room.
Flickable {
    acceptedButtons: Qt.NoButton // else a click while it still moves would only stop it
    id: page
    required property var app
    readonly property var device: app.device
    readonly property bool wide: width >= Theme.px(660)
    readonly property int gap: 12
    readonly property int side: wide ? Math.min(Theme.px(330), Math.max(Theme.px(276), width * 0.36)) : width
    contentHeight: wide ? Math.max(left.height, right.height) : left.height + gap + right.height
    boundsBehavior: Flickable.StopAtBounds
    clip: true

    function send(urls) {
        const list = [...urls].map(url => url.toString());
        if (!list.length)
            return;
        share.call("shareUrls", "as", [list]);
        app.toast(list.length === 1 ? qsTr("Sending “%1”").arg(decodeURIComponent(list[0].replace(/\/+$/, "").split("/").pop())) : qsTr("Sending %1 files").arg(list.length), "upload-file");
    }
    function sendText(text) {
        const link = /^https?:\/\/\S+$/.test(text.trim());
        if (link)
            share.call("shareUrls", "as", [[text.trim()]]);
        else
            share.call("shareText", "s", [text]);
        app.toast(link ? qsTr("Link sent") : qsTr("Text sent"), "send");
    }

    Plugin { id: battery; app: page.app; name: "battery" }
    Plugin { id: network; app: page.app; name: "connectivity_report" }
    Plugin { id: finder; app: page.app; name: "findmyphone" }
    Plugin { id: clipboard; app: page.app; name: "clipboard" }
    Plugin { id: files; app: page.app; name: "sftp" }
    Plugin { id: lock; app: page.app; name: "lockdevice" }
    Plugin { id: ping; app: page.app; name: "ping" }
    Plugin { id: screen; app: page.app; name: "virtualmonitor" }
    Plugin {
        id: share
        app: page.app
        name: "share"
        onEmitted: (name, values) => {
            if (name === "shareReceived")
                page.app.toast(qsTr("“%1” arrived").arg(decodeURIComponent(values[0].split("/").pop())), "download", qsTr("Open"), () => Qt.openUrlExternally(values[0]));
        }
    }

    readonly property var actions: {
        const list = [];
        const add = (on, glyph, name, run, active) => { if (on) list.push({ glyph: glyph, name: name, run: run, active: !!active }); };
        add(share.on, "upload-file", qsTr("Send files"), () => app.chooseFiles(urls => send(urls)));
        add(share.on, "link", qsTr("Send text or link"), () => app.writeText(text => sendText(text)));
        add(clipboard.on, "content-paste", qsTr("Send clipboard"), () => { clipboard.call("sendClipboard"); app.toast(qsTr("Clipboard sent"), "content-paste"); });
        add(files.on, "folder-open", qsTr("Browse files"), () => { files.call("startBrowsing", "", [], ok => { if (!ok) files.call("getMountError", "", [], error => app.toast(error || qsTr("The files can't be opened"), "error")); }); app.toast(qsTr("Opening the files"), "folder-open"); });
        add(finder.on, "ring-volume", device?.type === "phone" ? qsTr("Ring the phone") : qsTr("Make it ring"), () => { finder.call("ring"); mock.calling = false; mock.calling = true; app.toast(qsTr("It should be ringing"), "ring-volume"); });
        add(lock.on, lock.values.isLocked ? "lock" : "lock-open", lock.values.isLocked ? qsTr("Unlock") : qsTr("Lock"), () => lock.call("setLocked", "b", [!lock.values.isLocked]), lock.values.isLocked);
        add(screen.on && (screen.values.isVirtualMonitorAvailable || screen.values.active), "screen-share", screen.values.active ? qsTr("Stop the display") : qsTr("Use as display"), () => {
            if (screen.values.active)
                screen.call("stop");
            else
                screen.call("requestVirtualMonitor", "", [], ok => { if (!ok) app.toast(screen.values.lastError || qsTr("It can't be used as a display"), "error"); });
        }, screen.values.active);
        add(ping.on, "waving-hand", qsTr("Ping"), () => { ping.call("sendPing"); app.toast(qsTr("Ping sent"), "waving-hand"); });
        return list;
    }

    Column {
        id: left
        width: page.side
        spacing: page.gap
        Card {
            id: hero
            width: parent.width
            pad: 14
            readonly property int charge: battery.values.hasBattery === false ? -1 : battery.values.charge ?? -1
            Item {
                width: parent.width
                height: Theme.px(page.wide ? 236 : 168)
                Mock {
                    id: mock
                    width: page.wide ? parent.width : Math.min(parent.width * 0.42, Theme.px(190))
                    height: parent.height
                    type: page.device?.type ?? "phone"
                    charge: hero.charge
                    charging: battery.values.isCharging ?? false
                    network: network.on && (network.values.cellularNetworkStrength ?? -1) >= 0 ? network.values.cellularNetworkType ?? "" : ""
                    bars: network.on ? network.values.cellularNetworkStrength ?? -1 : -1
                    locked: lock.values.isLocked ?? false
                }
                Column {
                    visible: !page.wide
                    x: mock.width + 18
                    width: parent.width - x
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12
                    Fact { glyph: "battery-charging-full"; visible: hero.charge >= 0; name: qsTr("Battery"); value: hero.charge + "%" + (mock.charging ? " · " + qsTr("charging") : "") }
                    Fact { glyph: "signal-cellular-alt"; visible: mock.network !== ""; name: qsTr("Mobile network"); value: mock.network }
                    Fact { glyph: page.device?.links[0] === "Bluetooth" ? "bluetooth" : "wifi"; name: qsTr("Connection"); value: page.device?.addresses[0] || page.device?.links[0] || "" }
                }
            }
            component Fact: Item {
                property string glyph
                property string name
                property string value
                width: parent.width
                height: Theme.px(34)
                Glyph { anchors.verticalCenter: parent.verticalCenter; size: Theme.px(20); name: parent.glyph; color: Theme.dim }
                Text { x: 12 + Theme.px(20); text: parent.name; color: Theme.dim; font.pixelSize: Theme.px(11) }
                Text { x: 12 + Theme.px(20); y: Theme.px(15); width: parent.width - x; elide: Text.ElideRight; text: parent.value; textFormat: Text.PlainText; color: Theme.text; font.pixelSize: Theme.px(13); font.weight: Font.Medium }
            }
        }
        Grid {
            id: grid
            width: parent.width
            spacing: 8
            columns: page.wide ? 3 : Math.max(3, Math.floor((width + spacing) / Theme.px(104)))
            Repeater {
                model: page.actions.length
                Tile {
                    required property int index
                    readonly property var it: page.actions[index] ?? ({})
                    width: (grid.width - (grid.columns - 1) * grid.spacing) / grid.columns
                    glyph: it.glyph ?? ""
                    text: it.name ?? ""
                    active: it.active ?? false
                    onClicked: it.run()
                }
            }
        }
        VolumeCard { app: page.app; width: parent.width }
    }
    Column {
        id: right
        x: page.wide ? page.side + page.gap : 0
        y: page.wide ? 0 : left.height + page.gap
        width: page.wide ? page.width - x : page.width
        spacing: page.gap
        MediaCard { app: page.app; width: parent.width }
        NotesCard { app: page.app; width: parent.width }
        CommandsCard { app: page.app; width: parent.width }
    }
}
