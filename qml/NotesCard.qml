// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// The notifications of the device, the newest first.
Card {
    id: card
    required property var app
    readonly property bool on: notes.on
    title: qsTr("Notifications")
    visible: on
    spacing: 6
    tools: GlyphButton {
        glyph: "clear-all"
        label: qsTr("Clear all")
        visible: list.count > 1
        onClicked: {
            for (let i = 0; i < all.count; ++i)
                all.itemAt(i).dismiss();
        }
    }

    Plugin {
        id: notes
        app: card.app
        name: "notifications"
        onOnChanged: card.read()
        onPathChanged: { list.clear(); card.read(); }
        onEmitted: name => { if (name !== "notificationUpdated") card.read(); }
        Component.onCompleted: card.read()
    }
    function read() {
        if (!notes.on) {
            list.clear();
            return;
        }
        const path = notes.path;
        Qt.callLater(() => notes.call("activeNotifications", "", [], ids => {
            if (path !== notes.path)
                return;
            ids = [...ids].sort((a, b) => b - a);
            for (let i = list.count - 1; i >= 0; --i)
                if (!ids.includes(list.get(i).key))
                    list.remove(i);
            ids.forEach((id, i) => {
                if (i >= list.count || list.get(i).key !== id)
                    list.insert(i, { key: id });
            });
        }));
    }
    ListModel { id: list }

    Item {
        visible: list.count === 0
        width: parent.width
        height: Theme.px(74)
        Column {
            anchors.centerIn: parent
            spacing: 6
            Glyph { anchors.horizontalCenter: parent.horizontalCenter; name: "notifications"; size: Theme.px(24); color: Theme.faint }
            Text { text: qsTr("Nothing new"); color: Theme.dim; font.pixelSize: Theme.px(12) }
        }
    }
    Repeater {
        id: all
        model: list
        Rectangle {
            id: note
            required property string key
            readonly property var says: one.values
            readonly property bool talk: (says.replyId ?? "") !== ""
            property bool replying: false
            function dismiss() { if (says.dismissable) one.call("dismiss"); }
            function send() {
                if (answer.text.trim() === "")
                    return;
                one.call("sendReply", "s", [answer.text.trim()], () => card.app.toast(qsTr("Reply sent"), "send"));
                answer.text = "";
                replying = false;
            }
            width: parent.width
            height: inside.height + 20
            radius: 14
            clip: true
            color: hover.hovered ? Theme.hover : Theme.action
            Behavior on height { NumberAnimation { duration: 130 * Theme.pace } }
            HoverHandler { id: hover }
            Remote {
                id: one
                path: notes.path + "/" + note.key
                iface: "org.kde.kdeconnect.device.notifications.notification"
                onFailed: (method, error) => card.app.toast(error, "error")
            }
            Column {
                id: inside
                x: 12
                y: 10
                width: parent.width - 24
                spacing: 8
                Item {
                    width: parent.width
                    height: Math.max(Theme.px(34), words.height)
                    Avatar { size: Theme.px(34); name: note.says.appName ?? ""; picture: note.says.hasIcon ? note.says.iconPath : "" }
                    Column {
                        id: words
                        x: 12 + Theme.px(34)
                        width: parent.width - x - buttons.width - 4
                        spacing: 2
                        Text { width: parent.width; elide: Text.ElideRight; text: note.says.appName ?? ""; textFormat: Text.PlainText; color: Theme.dim; font.pixelSize: Theme.px(11) }
                        Text { visible: text !== ""; width: parent.width; elide: Text.ElideRight; text: note.says.title ?? ""; textFormat: Text.PlainText; color: Theme.text; font.pixelSize: Theme.px(13); font.weight: Font.DemiBold }
                        Text {
                            visible: text !== ""
                            width: parent.width
                            wrapMode: Text.Wrap
                            maximumLineCount: 6
                            elide: Text.ElideRight
                            text: note.says.text || (note.says.title ? "" : note.says.ticker ?? "")
                            textFormat: Text.PlainText
                            color: Theme.text
                            opacity: 0.82
                            font.pixelSize: Theme.px(12)
                        }
                    }
                    Row {
                        id: buttons
                        anchors { right: parent.right; rightMargin: -4 }
                        y: -3
                        GlyphButton { visible: note.talk; glyph: "reply"; label: qsTr("Reply"); active: note.replying; onClicked: { note.replying = !note.replying; if (note.replying) answer.input.forceActiveFocus(); } }
                        GlyphButton { visible: note.says.dismissable ?? false; glyph: "close"; label: qsTr("Dismiss"); onClicked: note.dismiss() }
                    }
                }
                Row {
                    visible: note.replying
                    width: parent.width
                    spacing: 6
                    TextArea { id: answer; width: parent.width - 6 - Theme.px(38); hint: qsTr("Reply to %1…").arg(note.says.title || note.says.appName || ""); onAccepted: note.send(); Keys.onEscapePressed: note.replying = false }
                    SendButton { anchors.bottom: parent.bottom; enabled: answer.text.trim() !== ""; onClicked: note.send() }
                }
            }
        }
    }
}
