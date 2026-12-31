// SPDX-License-Identifier: GPL-3.0-or-later
import QtCore
import QtQuick
import QtQuick.Dialogs
import QtQuick.Window

Window {
    id: window
    property string wanted // the device to open
    readonly property bool filled: visibility === Window.Maximized || visibility === Window.FullScreen
    readonly property bool compact: width < Theme.px(700) // the devices and the open one take turns
    readonly property int sideWidth: compact ? 0 : Theme.px(226)
    readonly property alias picker: picker
    readonly property string downloads: daemon.localPath(StandardPaths.writableLocation(StandardPaths.DownloadLocation))
    readonly property bool sheetOpen: [ask, write, command, preferences, keys, picker].some(s => s.open)

    property string chosen
    property bool inside: false // in a compact window, whether the device is what is seen
    property string page: "overview"
    readonly property var device: daemon.devices.find(d => d.id === chosen) ?? null
    readonly property bool usable: device !== null && device.reachable && device.paired
    readonly property var pages: [
        { id: "overview", name: qsTr("Overview"), glyph: Say.glyph(device?.type) },
        { id: "messages", name: qsTr("Messages"), glyph: "chat", on: has("sms") },
        { id: "remote", name: qsTr("Control"), glyph: "mouse", on: has("remotecontrol") || has("remotekeyboard") },
        { id: "settings", name: qsTr("Settings"), glyph: "tune" }].filter(p => p.on !== false)
    readonly property string shown: pages.some(p => p.id === page) ? page : "overview"

    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    title: device && usable ? device.name + " — Connect" : "Connect"
    width: 1040
    height: 700
    minimumWidth: Math.max(380, Theme.px(380))
    minimumHeight: Math.max(480, Math.min(Theme.px(480), Screen.desktopAvailableHeight * 0.9))
    visible: true

    function has(plugin) { return device?.has[plugin] ?? false; }
    function toast(text, glyph, action, run) { note.show(text, glyph, action, run); }
    function choose(id) {
        if (id !== chosen)
            page = "overview";
        chosen = id;
        inside = true;
    }
    function follow() {
        if (wanted && daemon.devices.some(d => d.id === wanted)) {
            choose(wanted);
            wanted = "";
        }
        // whoever asks to pair comes first, then what was open, then what is connected
        const asking = daemon.devices.find(d => d.asked);
        if (asking && asking.id !== chosen && !usable)
            choose(asking.id);
        else if (asking && asking.id !== chosen && asking.id !== told) {
            told = asking.id;
            toast(qsTr("%1 wants to pair").arg(asking.name), "link", qsTr("See"), () => choose(asking.id));
        } else if (!device && daemon.devices.length) {
            chosen = daemon.devices[0].id;
            page = "overview";
        }
        if (!asking)
            told = "";
        if (!device)
            inside = false;
    }
    property string told
    function chooseFiles(done) { files.done = done; files.open(); }
    function chooseFolder(done) { folder.done = done; folder.open(); }
    function writeText(done) { write.show(done); }
    function editCommand(it, done) { command.show(it, done); }
    function localPath(url) { return daemon.localPath(url); }
    function showPreferences() { preferences.open = true; }
    function showKeys() { base.call("encryptionInfo", "", [], text => { keys.text = text.trim(); keys.open = true; }); }
    function unpair() {
        const it = device;
        ask.show(qsTr("Unpair %1?").arg(it.name), qsTr("They stop sharing until you pair them again."), it.reachable ? qsTr("Unpair") : qsTr("Forget"), () => daemon.pairing(it.id, "unpair"));
    }

    Daemon {
        id: daemon
        onDevicesChanged: window.follow()
        Component.onCompleted: start()
    }
    Remote { id: base; path: window.device?.path ?? ""; iface: "org.kde.kdeconnect.device" }
    Frame { id: frame; window: window; radius: 12 }
    FileDialog { id: files; property var done; title: qsTr("Send files"); fileMode: FileDialog.OpenFiles; onAccepted: done([...selectedFiles]) }
    FolderDialog { id: folder; property var done; onAccepted: done(daemon.localPath(selectedFolder)) }

    Shortcut { sequences: [StandardKey.Quit, StandardKey.Close]; onActivated: window.close() }
    Shortcut { sequences: ["Ctrl+R", StandardKey.Refresh]; onActivated: { daemon.search(); window.toast(qsTr("Looking for devices"), "refresh"); } }
    Shortcut { sequence: "Ctrl+,"; enabled: !window.sheetOpen; onActivated: window.showPreferences() }
    Shortcut { sequences: [StandardKey.Open]; enabled: !window.sheetOpen && window.has("share"); onActivated: window.chooseFiles(urls => overview.send(urls)) }
    Shortcut { sequence: "Alt+Left"; enabled: window.compact && window.inside && !window.sheetOpen; onActivated: window.inside = false }
    Repeater {
        model: 4
        Item { id: nth; required property int index; Shortcut { sequence: "Ctrl+" + (nth.index + 1); enabled: window.usable && !window.sheetOpen && nth.index < window.pages.length; onActivated: window.page = window.pages[nth.index].id } }
    }

    Rectangle {
        anchors.fill: parent
        radius: window.filled ? 0 : 12
        color: Theme.glass(frame.blur)
        border.width: window.filled ? 0 : 1
        border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(0, 0, 0, 0.1)
    }
    Rectangle {
        visible: !window.compact
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: window.filled ? 0 : 1 }
        width: window.sideWidth - 1
        topLeftRadius: window.filled ? 0 : 11
        bottomLeftRadius: topLeftRadius
        color: Theme.sideGlass()
        Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.line }
    }
    MouseArea { // any empty spot moves the window
        anchors.fill: parent
        property point from
        onPressed: mouse => { from = Qt.point(mouse.x, mouse.y); home.forceActiveFocus(); }
        onPositionChanged: mouse => {
            if (pressed && Math.hypot(mouse.x - from.x, mouse.y - from.y) > 5)
                window.startSystemMove();
        }
        onDoubleClicked: mouse => {
            if (mouse.y < 18 + Theme.px(30))
                window.filled ? window.showNormal() : window.showMaximized();
        }
    }
    Item { id: home; focus: true }

    Sidebar {
        visible: daemon.state === Daemon.Ready && (!window.compact || !window.inside)
        width: window.compact ? parent.width : window.sideWidth
        height: parent.height
        app: window
        daemon: daemon
    }

    Item {
        id: main
        visible: window.device !== null && (!window.compact || window.inside)
        anchors { fill: parent; leftMargin: window.sideWidth + (window.compact ? 14 : 18); rightMargin: window.compact ? 14 : 18; topMargin: 14; bottomMargin: 14 }
        readonly property bool stacked: width < Theme.px(620) // the tabs below the name

        GlyphButton { visible: window.compact; x: 74; y: -6; width: Theme.px(32); height: width; size: Theme.px(20); glyph: "arrow-back"; label: qsTr("Devices"); onClicked: window.inside = false }
        Column {
            id: names
            x: window.compact ? 78 + Theme.px(32) : 0
            y: window.compact ? -1 : 0
            width: (main.stacked ? parent.width : tabs.x) - x - 10
            spacing: 1
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: window.device?.name ?? ""
                textFormat: Text.PlainText
                color: Theme.text
                font.pixelSize: Theme.px(window.compact ? 16 : 19)
                font.weight: Font.DemiBold
            }
            Text {
                visible: !window.compact
                width: parent.width
                elide: Text.ElideRight
                text: !window.device ? "" : window.usable ? [qsTr("Connected"), window.device.links.join(", "), window.device.addresses.join(", ")].filter(t => t).join(" · ") : window.device.reachable ? qsTr("Not paired") : qsTr("Out of reach")
                textFormat: Text.PlainText
                color: Theme.dim
                font.pixelSize: Theme.px(12)
            }
        }
        Tabs {
            id: tabs
            visible: window.usable
            tight: parent.width < Theme.px(440)
            x: main.stacked ? Math.round((parent.width - width) / 2) : parent.width - width
            y: main.stacked ? (window.compact ? 4 + Theme.px(30) : 10 + Theme.px(40)) : 3
            options: window.pages
            current: window.shown
            onPicked: id => window.page = id
        }
        Item {
            id: stage
            anchors { fill: parent; topMargin: !main.stacked ? 16 + Theme.px(40) : tabs.visible ? tabs.y + tabs.height + 12 : Theme.px(40) }
            Overview { id: overview; visible: window.usable && window.shown === "overview"; anchors.fill: parent; app: window }
            MessagesPage { visible: window.usable && window.shown === "messages"; anchors.fill: parent; app: window }
            RemotePage { visible: window.usable && window.shown === "remote"; anchors.fill: parent; app: window }
            SettingsPage { visible: window.usable && window.shown === "settings"; anchors.fill: parent; app: window; daemon: daemon }
            PairPage { visible: !window.usable; anchors.fill: parent; app: window; daemon: daemon }
        }
        DropArea {
            id: drop
            anchors.fill: parent
            enabled: window.usable && window.has("share") && !window.sheetOpen
            onEntered: drag => drag.accepted = drag.hasUrls || drag.hasText
            onDropped: drop => {
                if (drop.hasUrls)
                    overview.send(drop.urls);
                else
                    overview.sendText(drop.text);
                drop.accept(Qt.CopyAction);
            }
            Rectangle {
                visible: drop.containsDrag
                anchors { fill: parent; margins: -6 }
                radius: 20
                color: Qt.alpha(Theme.sheet, 0.94)
                border.width: 2
                border.color: Theme.accent
                Column {
                    anchors.centerIn: parent
                    spacing: 10
                    Glyph { anchors.horizontalCenter: parent.horizontalCenter; name: "upload-file"; size: Theme.px(46); color: Theme.accent }
                    Text { text: qsTr("Drop it to send to %1").arg(window.device?.name ?? ""); textFormat: Text.PlainText; color: Theme.text; font.pixelSize: Theme.px(16); font.weight: Font.DemiBold }
                }
            }
        }
    }

    Column { // no devices, or no KDE Connect
        visible: daemon.state !== Daemon.Waiting && window.device === null && (!window.compact || daemon.state === Daemon.Missing)
        x: window.sideWidth + (window.width - window.sideWidth - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(Theme.px(380), window.width - window.sideWidth - 40)
        spacing: 12
        readonly property bool missing: daemon.state === Daemon.Missing
        id: nobody
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Theme.px(64)
            height: width
            radius: 22
            color: Qt.alpha(nobody.missing ? Theme.warning : Theme.accent, 0.18)
            Glyph { anchors.centerIn: parent; size: Theme.px(32); name: nobody.missing ? "warning" : "devices"; color: nobody.missing ? Theme.warning : Theme.accent }
        }
        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: nobody.missing ? qsTr("KDE Connect isn't running") : qsTr("Bring your phone"); color: Theme.text; font.pixelSize: Theme.px(18); font.weight: Font.DemiBold }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            lineHeight: 1.12
            text: nobody.missing ? qsTr("Connect is a window for KDE Connect. Install the package kdeconnect of your system and try again.") : qsTr("Install KDE Connect on it and open it on the same network. It shows up here by itself.")
            color: Theme.dim
            font.pixelSize: Theme.px(13)
        }
        PillButton { anchors.horizontalCenter: parent.horizontalCenter; primary: true; glyph: "refresh"; text: nobody.missing ? qsTr("Try again") : qsTr("Look again"); onClicked: nobody.missing ? daemon.start() : daemon.search() }
    }
    WindowButtons { x: 18; y: 2.5 + Theme.px(15); window: window }

    Toast { id: note; z: 30 }
    AskSheet { id: ask }
    WriteSheet { id: write }
    CommandSheet { id: command }
    PreferencesSheet { id: preferences; daemon: daemon }
    KeysSheet { id: keys }
    Picker { id: picker }

    Repeater { // the edges resize the window
        model: window.filled ? [] : [Qt.TopEdge, Qt.BottomEdge, Qt.LeftEdge, Qt.RightEdge, Qt.TopEdge | Qt.LeftEdge, Qt.TopEdge | Qt.RightEdge, Qt.BottomEdge | Qt.LeftEdge, Qt.BottomEdge | Qt.RightEdge]
        MouseArea {
            required property int modelData
            readonly property bool atLeft: modelData & Qt.LeftEdge
            readonly property bool atRight: modelData & Qt.RightEdge
            readonly property bool atTop: modelData & Qt.TopEdge
            readonly property bool atBottom: modelData & Qt.BottomEdge
            readonly property bool corner: (atLeft || atRight) && (atTop || atBottom)
            readonly property int thick: corner ? 10 : 5
            x: atRight ? window.width - thick : atLeft ? 0 : 10
            y: atBottom ? window.height - thick : atTop ? 0 : 10
            width: atLeft || atRight ? thick : window.width - 20
            height: atTop || atBottom ? thick : window.height - 20
            cursorShape: !corner ? (atLeft || atRight ? Qt.SizeHorCursor : Qt.SizeVerCursor) : atLeft === atTop ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
            onPressed: window.startSystemResize(modelData)
        }
    }
}
