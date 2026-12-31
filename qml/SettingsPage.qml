// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// What this computer and the device do together.
Flickable {
    acceptedButtons: Qt.NoButton // else a click while it still moves would only stop it
    id: page
    required property var app
    required property Daemon daemon
    readonly property var device: app.device
    readonly property var plugins: daemon.plugins().filter(p => device?.supported.includes(p.id))
    property var states: ({})
    property string expanded
    property int version: 0 // an option changed
    contentHeight: column.height + 4
    boundsBehavior: Flickable.StopAtBounds
    clip: true

    readonly property string id: device?.id ?? ""
    onIdChanged: { expanded = ""; states = {}; if (id) daemon.readPlugins(id); }
    onVisibleChanged: if (visible && id) daemon.readPlugins(id)
    Component.onCompleted: if (id) daemon.readPlugins(id)
    Connections { target: page.daemon; function onPluginsRead(id, on) { if (id === page.id) page.states = on; } }

    readonly property var options: ({
        kdeconnect_clipboard: [
            { key: "autoShare", name: qsTr("Send it whenever something is copied"), kind: "bool", value: true, old: "sendUnknown" },
            { key: "sendPassword", name: qsTr("Also what password managers copy"), kind: "bool", value: true },
            { key: "maxClipboardFileSizeMB", name: qsTr("Largest file to share"), kind: "number", unit: "MB", value: 50 }],
        kdeconnect_pausemusic: [
            { key: "conditionTalking", name: qsTr("When"), kind: "choice", value: false, choices: [{ value: false, label: qsTr("It rings") }, { value: true, label: qsTr("Talking") }] },
            { key: "actionPause", name: qsTr("Pause what is playing"), kind: "bool", value: true },
            { key: "actionMute", name: qsTr("Mute this computer"), kind: "bool", value: false },
            { key: "actionResume", name: qsTr("Go on after the call"), kind: "bool", value: true }],
        kdeconnect_share: [{ key: "incoming_path", name: qsTr("Received files go to"), kind: "folder", value: app.downloads }],
        kdeconnect_sendnotifications: [
            { key: "generalPersistent", name: qsTr("Only those that stay"), kind: "bool", value: false },
            { key: "generalIncludeBody", name: qsTr("With their text"), kind: "bool", value: true },
            { key: "generalSynchronizeIcons", name: qsTr("With their icon"), kind: "bool", value: true },
            { key: "generalUrgency", name: qsTr("From this urgency"), kind: "choice", value: 0, choices: [{ value: 0, label: qsTr("Low") }, { value: 1, label: qsTr("Normal") }, { value: 2, label: qsTr("High") }] }],
        kdeconnect_shareinputdevices: [{ key: "edge", name: qsTr("The device is beyond the edge"), kind: "choice", value: 2, choices: [{ value: 2, label: qsTr("Left") }, { value: 4, label: qsTr("Right") }, { value: 1, label: qsTr("Top") }, { value: 8, label: qsTr("Bottom") }] }],
        kdeconnect_presenter: [{ key: "current", name: qsTr("Pointer"), kind: "choice", value: "PresenterRedDot.qml", choices: [{ value: "PresenterRedDot.qml", label: qsTr("Red dot") }, { value: "PresenterElectric.qml", label: qsTr("Electric") }] }],
        kdeconnect_runcommand: [{ kind: "commands" }]
    })
    function read(plugin, option) {
        page.version;
        const before = option.old ? daemon.option(id, plugin, option.old, option.value) : option.value;
        return daemon.option(id, plugin, option.key, before);
    }
    function write(plugin, key, value) {
        daemon.setOption(id, plugin, key, value);
        ++version;
    }

    Column {
        id: column
        width: parent.width
        spacing: 12
        Card {
            width: parent.width
            title: qsTr("What they do together")
            spacing: 0
            Repeater {
                model: page.plugins
                Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property var more: page.options[modelData.id] ?? null
                    readonly property bool on: page.states[modelData.id] ?? false
                    readonly property bool open: page.expanded === modelData.id
                    width: parent.width
                    height: head.height + (open ? extra.height + 14 : 0)
                    clip: true
                    Behavior on height { NumberAnimation { duration: 150 * Theme.pace; easing.type: Easing.OutCubic } }
                    Rectangle { visible: row.index > 0; width: parent.width; height: 1; color: Theme.line; opacity: 0.6 }
                    Item {
                        id: head
                        width: parent.width
                        height: Math.max(Theme.px(54), names.height + 18)
                        Column {
                            id: names
                            x: 2
                            width: parent.width - 60 - (tune.visible ? 6 + Theme.px(28) : 0)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            Text { width: parent.width; wrapMode: Text.Wrap; text: row.modelData.name; textFormat: Text.PlainText; color: Theme.text; font.pixelSize: Theme.px(13); font.weight: Font.Medium }
                            Text { width: parent.width; wrapMode: Text.Wrap; text: row.modelData.about; textFormat: Text.PlainText; color: Theme.dim; font.pixelSize: Theme.px(11) }
                        }
                        GlyphButton { id: tune; visible: row.more !== null; anchors { right: onoff.left; rightMargin: 8; verticalCenter: parent.verticalCenter } glyph: "tune"; label: qsTr("Options"); active: row.open; onClicked: page.expanded = row.open ? "" : row.modelData.id }
                        Toggle { id: onoff; anchors { right: parent.right; verticalCenter: parent.verticalCenter } on: row.on; label: row.modelData.name; onToggled: on => page.daemon.setPlugin(page.id, row.modelData.id, on) }
                    }
                    Rectangle {
                        id: extra
                        y: head.height
                        visible: row.height > head.height
                        width: parent.width
                        height: inside.height + 20
                        radius: 14
                        color: Theme.action
                        Column {
                            id: inside
                            x: 12
                            y: 10
                            width: parent.width - 24
                            spacing: 6
                            Repeater {
                                model: row.open ? row.more : []
                                Loader {
                                    id: slot
                                    required property var modelData
                                    readonly property string plugin: row.modelData.id
                                    readonly property var value: modelData.key ? page.read(plugin, modelData) : null
                                    width: parent.width
                                    sourceComponent: ({ bool: yesNo, choice: choice, number: number, folder: folder, commands: commands })[modelData.kind]
                                }
                            }
                        }
                    }
                }
            }
        }
        Card {
            width: parent.width
            title: qsTr("This device")
            PillButton { glyph: "shield"; text: qsTr("Keys of both"); onClicked: page.app.showKeys() }
            PillButton { glyph: "link-off"; danger: true; text: qsTr("Unpair"); onClicked: page.app.unpair() }
        }
    }

    component Named: Item {
        readonly property var slot: parent
        default property alias control: place.data
        width: parent?.width ?? 0
        height: Math.max(Theme.px(32), name.height + 10)
        Text { id: name; anchors.verticalCenter: parent.verticalCenter; width: parent.width - place.width - 12; wrapMode: Text.Wrap; text: parent.slot?.modelData.name ?? ""; color: Theme.text; font.pixelSize: Theme.px(12) }
        Item { id: place; anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: childrenRect.width; height: childrenRect.height }
    }
    Component { id: yesNo; Named { id: it; Toggle { on: it.slot?.value ?? false; label: it.slot?.modelData.name ?? ""; onToggled: on => page.write(it.slot.plugin, it.slot.modelData.key, on) } } }
    Component { id: choice; Named { id: it; Chips { options: it.slot?.modelData.choices ?? []; value: it.slot?.value; onPicked: value => page.write(it.slot.plugin, it.slot.modelData.key, value) } } }
    Component {
        id: number
        Named {
            id: it
            TextBox { width: Theme.px(120); implicitHeight: Theme.px(32); numeric: true; unit: it.slot?.modelData.unit ?? ""; text: it.slot?.value ?? ""; onAccepted: page.write(it.slot.plugin, it.slot.modelData.key, Number(text)); input.onEditingFinished: if (text !== "" && Number(text) !== it.slot.value) page.write(it.slot.plugin, it.slot.modelData.key, Number(text)) }
        }
    }
    Component { id: folder; Named { id: it; PillButton { glyph: "folder-open"; text: (it.slot?.value ?? "").replace(/^\/home\/[^/]+/, "~"); onClicked: page.app.chooseFolder(path => page.write(it.slot.plugin, it.slot.modelData.key, path)) } } }
    Component {
        id: commands
        Column {
            id: editor
            readonly property var all: {
                page.version;
                try {
                    return JSON.parse(page.daemon.option(page.id, "kdeconnect_runcommand", "commands", "{}"));
                } catch (error) {
                    return {};
                }
            }
            function change(key, name, command) {
                const next = Object.assign({}, all);
                if (command === null)
                    delete next[key];
                else
                    next[key || "waldrich" + Date.now().toString(36)] = { name: name, command: command };
                page.write("kdeconnect_runcommand", "commands", JSON.stringify(next));
            }
            width: parent?.width ?? 0
            spacing: 6
            Text { width: parent.width; wrapMode: Text.Wrap; text: qsTr("The device can run these on this computer:"); color: Theme.dim; font.pixelSize: Theme.px(12) }
            Repeater {
                model: Object.keys(editor.all)
                Rectangle {
                    id: command
                    required property string modelData
                    readonly property var it: editor.all[modelData] ?? ({ name: "", command: "" })
                    width: editor.width
                    height: Theme.px(46)
                    radius: 12
                    color: Theme.row
                    Text { x: 12; y: Theme.px(7); width: parent.width - 34 - 2 * Theme.px(28); elide: Text.ElideRight; text: command.it.name; textFormat: Text.PlainText; color: Theme.text; font.pixelSize: Theme.px(13) }
                    Text { x: 12; y: Theme.px(25); width: parent.width - 34 - 2 * Theme.px(28); elide: Text.ElideRight; text: command.it.command; textFormat: Text.PlainText; color: Theme.dim; font.pixelSize: Theme.px(11); font.family: "monospace" }
                    Row {
                        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        GlyphButton { glyph: "edit"; label: qsTr("Edit"); onClicked: page.app.editCommand(command.it, (name, text) => editor.change(command.modelData, name, text)) }
                        GlyphButton { glyph: "delete"; label: qsTr("Delete"); onClicked: editor.change(command.modelData, "", null) }
                    }
                }
            }
            PillButton { glyph: "add"; text: qsTr("New command"); onClicked: page.app.editCommand(null, (name, text) => editor.change("", name, text)) }
        }
    }
}
