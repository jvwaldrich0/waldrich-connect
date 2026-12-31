// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// The text messages of the phone. With little room, the conversations and the open one take turns.
Item {
    id: page
    required property var app
    readonly property bool wide: width >= Theme.px(560)
    readonly property bool talking: sms.current >= 0 || writing
    readonly property int side: wide ? Math.min(Theme.px(280), Math.max(Theme.px(210), width * 0.36)) : width
    readonly property var thread: sms.threads.find(t => t.id === sms.current) ?? null
    property bool writing: false // to somebody new
    property string filter
    readonly property var threads: filter === "" ? sms.threads : sms.threads.filter(t => Say.plain(t.title + " " + t.body).includes(Say.plain(filter)))
    property var files: []

    function back() {
        if (writing)
            writing = false;
        else
            sms.open(-1);
    }
    function open(id) {
        writing = false;
        files = [];
        box.text = "";
        sms.open(id);
        if (id >= 0)
            box.input.forceActiveFocus();
    }
    function send() {
        if (writing) {
            const number = to.text.trim();
            if (!/\d/.test(number) || box.text.trim() === "")
                return;
            sms.sendTo(number, box.text);
            app.toast(qsTr("Message sent to the phone"), "send");
            writing = false;
        } else {
            if (box.text.trim() === "" && !files.length)
                return;
            sms.send(box.text, files);
        }
        box.text = "";
        files = [];
    }

    Messages {
        id: sms
        device: page.app.has("sms") ? page.app.device.id : ""
        onFetched: path => Qt.openUrlExternally("file://" + path)
        onFailed: error => page.app.toast(error, "error")
        onDeviceChanged: page.writing = false
    }

    // ---- conversations ----
    Item {
        z: 1 // its tips go over the talk
        visible: page.wide || !page.talking
        width: page.side
        height: parent.height
        Rectangle {
            id: find
            width: parent.width - 8 - Theme.px(34)
            height: Theme.px(34)
            radius: height / 2
            color: Theme.field
            border.width: search.activeFocus ? 1.5 : 1
            border.color: search.activeFocus ? Theme.accent : Theme.line
            Glyph { x: 11; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: Theme.px(16); color: Theme.dim }
            TextInput {
                id: search
                anchors { fill: parent; leftMargin: 18 + Theme.px(16); rightMargin: 12 }
                verticalAlignment: TextInput.AlignVCenter
                clip: true
                selectByMouse: true
                activeFocusOnTab: true
                color: Theme.text
                selectionColor: Qt.alpha(Theme.accent, 0.5)
                font.pixelSize: Theme.px(13)
                Accessible.name: qsTr("Search")
                onTextChanged: page.filter = text
                Keys.onEscapePressed: text = ""
                Text { visible: parent.text === ""; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Search"); color: Theme.faint; font.pixelSize: Theme.px(13) }
            }
        }
        GlyphButton { anchors { right: parent.right; verticalCenter: find.verticalCenter } width: Theme.px(34); height: width; size: Theme.px(19); glyph: "edit"; label: qsTr("New message"); active: page.writing; onClicked: { sms.open(-1); page.writing = true; to.text = ""; to.input.forceActiveFocus(); } }
        ListView {
            acceptedButtons: Qt.NoButton // else a click while it still moves would only stop it
            id: list
            anchors { fill: parent; topMargin: 10 + find.height }
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: page.threads.length
            delegate: Rectangle {
                id: row
                required property int index
                readonly property var it: page.threads[index] ?? ({ title: "", body: "", numbers: [], date: 0 })
                readonly property bool on: it.id === sms.current && page.wide
                width: list.width
                height: Theme.px(60)
                radius: 14
                color: on ? Qt.alpha(Theme.accent, Theme.dark ? 0.24 : 0.16) : over.containsMouse ? Theme.hover : "transparent"
                Accessible.role: Accessible.ListItem
                Accessible.name: it.title + ": " + it.body
                Accessible.onPressAction: page.open(it.id)
                Avatar { x: 10; anchors.verticalCenter: parent.verticalCenter; name: row.it.title; group: row.it.numbers.length > 1 }
                Text { x: 20 + Theme.px(36); y: Theme.px(11); width: parent.width - x - date.width - 18; elide: Text.ElideRight; text: row.it.title; textFormat: Text.PlainText; color: Theme.text; font.pixelSize: Theme.px(13); font.weight: row.it.unread ? Font.Bold : Font.Medium }
                Text { id: date; anchors { right: parent.right; rightMargin: 10 } y: Theme.px(13); text: row.it.date ? Say.when(row.it.date) : ""; color: row.it.unread ? Theme.accent : Theme.dim; font.pixelSize: Theme.px(11) }
                Text { x: 20 + Theme.px(36); y: Theme.px(31); width: parent.width - x - 12; elide: Text.ElideRight; maximumLineCount: 1; text: (row.it.mine ? qsTr("You: ") : "") + (row.it.body.replace(/\s+/g, " ") || (row.it.files ? qsTr("Attachment") : "")); textFormat: Text.PlainText; color: row.it.unread ? Theme.text : Theme.dim; font.pixelSize: Theme.px(12) }
                MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; onClicked: page.open(row.it.id) }
            }
        }
        Text {
            visible: list.count === 0
            anchors.centerIn: parent
            width: parent.width - 30
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: page.filter !== "" ? qsTr("Nothing found") : sms.busy ? qsTr("Asking the phone for the messages…") : qsTr("No messages. The phone may have to allow KDE Connect to read them.")
            color: Theme.dim
            font.pixelSize: Theme.px(12)
        }
    }

    // ---- the open one ----
    Rectangle {
        visible: page.wide || page.talking
        x: page.wide ? page.side + 12 : 0
        width: parent.width - x
        height: parent.height
        radius: 18
        color: Theme.row
        border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.06)

        Column {
            visible: !page.talking
            anchors.centerIn: parent
            spacing: 8
            Glyph { anchors.horizontalCenter: parent.horizontalCenter; name: "chat"; size: Theme.px(36); color: Theme.faint }
            Text { text: qsTr("Choose a conversation"); color: Theme.dim; font.pixelSize: Theme.px(13) }
        }
        Item {
            id: head
            visible: page.talking
            width: parent.width
            height: Theme.px(54)
            GlyphButton { visible: !page.wide; x: 8; anchors.verticalCenter: parent.verticalCenter; glyph: "arrow-back"; label: qsTr("Conversations"); size: Theme.px(19); onClicked: page.back() }
            Avatar { visible: !page.writing; x: 14 + (page.wide ? 0 : Theme.px(28)); anchors.verticalCenter: parent.verticalCenter; size: Theme.px(32); name: page.thread?.title ?? ""; group: (page.thread?.numbers.length ?? 0) > 1 }
            Column {
                visible: !page.writing
                x: 24 + Theme.px(32) + (page.wide ? 0 : Theme.px(28))
                width: parent.width - x - 14
                anchors.verticalCenter: parent.verticalCenter
                Text { width: parent.width; elide: Text.ElideRight; text: page.thread?.title ?? ""; textFormat: Text.PlainText; color: Theme.text; font.pixelSize: Theme.px(14); font.weight: Font.DemiBold }
                Text { visible: text !== "" && text !== page.thread?.title; width: parent.width; elide: Text.ElideRight; text: (page.thread?.numbers ?? []).join(", "); textFormat: Text.PlainText; color: Theme.dim; font.pixelSize: Theme.px(11) }
            }
            TextBox { id: to; visible: page.writing; x: page.wide ? 12 : 14 + Theme.px(28); width: parent.width - x - 12; anchors.verticalCenter: parent.verticalCenter; label: qsTr("To"); atRight: false; onAccepted: box.input.forceActiveFocus() }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.line }
        }
        ListView { // whom to write to
            acceptedButtons: Qt.NoButton
            id: people
            readonly property var found: page.writing ? sms.contacts(to.text) : []
            visible: page.writing
            anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: foot.top; margins: 8 }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: found
            delegate: Rectangle {
                id: person
                required property var modelData
                width: people.width
                height: Theme.px(46)
                radius: 12
                color: mouse.containsMouse ? Theme.hover : "transparent"
                Avatar { x: 8; size: Theme.px(30); anchors.verticalCenter: parent.verticalCenter; name: person.modelData.name }
                Text { x: 18 + Theme.px(30); y: Theme.px(7); width: parent.width - x - 8; elide: Text.ElideRight; text: person.modelData.name; textFormat: Text.PlainText; color: Theme.text; font.pixelSize: Theme.px(13) }
                Text { x: 18 + Theme.px(30); y: Theme.px(25); width: parent.width - x - 8; elide: Text.ElideRight; text: person.modelData.number; textFormat: Text.PlainText; color: Theme.dim; font.pixelSize: Theme.px(11) }
                MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: { to.text = person.modelData.number; box.input.forceActiveFocus(); } }
            }
        }
        ListView {
            acceptedButtons: Qt.NoButton // else a click while it still moves would only stop it
            id: chat
            visible: !page.writing && page.talking
            anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: foot.top; leftMargin: 14; rightMargin: 14 }
            clip: true
            verticalLayoutDirection: ListView.BottomToTop
            boundsBehavior: Flickable.StopAtBounds
            spacing: 3
            topMargin: 10
            bottomMargin: 6
            cacheBuffer: 600
            property bool stick: true // to the newest one, until somebody scrolls
            onContentHeightChanged: settle.restart()
            onHeightChanged: settle.restart()
            onContentYChanged: if (moving) stick = atYEnd
            model: ListModel { id: said }
            Connections { // only what is new is added: the list stays where it was read
                target: sms
                function onMessagesChanged() {
                    const now = sms.messages;
                    const same = said.count && now.length >= said.count;
                    const start = same ? now.findIndex(m => m.id === said.get(0).key) : -1;
                    if (start < 0 || now[start + said.count - 1]?.id !== said.get(said.count - 1).key) {
                        said.clear();
                        now.forEach(m => said.append({ key: m.id }));
                        chat.stick = true;
                        settle.restart();
                    } else {
                        for (let i = start - 1; i >= 0; --i)
                            said.insert(0, { key: now[i].id });
                        for (let i = said.count; i < now.length; ++i)
                            said.append({ key: now[i].id });
                        if (start > 0) {
                            chat.stick = true;
                            settle.restart();
                        }
                    }
                }
            }
            header: Item { width: 1; height: 1 }
            Timer { id: settle; interval: 40; onTriggered: if (chat.stick) chat.positionViewAtBeginning() } // once the rows have their height
            footer: Item {
                width: chat.width
                height: Theme.px(40)
                visible: sms.more || sms.busy
                PillButton { anchors.centerIn: parent; height: Theme.px(26); text: sms.busy ? qsTr("Loading…") : qsTr("Older messages"); enabled: !sms.busy; onClicked: sms.older() }
            }
            delegate: Item {
                id: line
                required property int index
                readonly property var it: sms.messages[index] ?? ({ body: "", files: [], date: 0 })
                readonly property var older: sms.messages[index + 1]
                readonly property bool newDay: !older || new Date(older.date).toDateString() !== new Date(it.date).toDateString()
                width: chat.width
                height: bubble.y + bubble.height + foottext.height
                Text {
                    visible: line.newDay && line.it.date > 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 12
                    text: line.it.date ? Say.day(line.it.date) : ""
                    color: Theme.dim
                    font.pixelSize: Theme.px(11)
                    font.weight: Font.Medium
                }
                Rectangle {
                    id: bubble
                    x: line.it.mine ? parent.width - width : 0
                    y: line.newDay ? 22 + Theme.px(14) : 0
                    width: Math.max(words.visible ? words.width + 24 : 0, pictures.visible ? pictures.width + 12 : 0)
                    height: inside.height + (words.visible ? 14 : 12)
                    radius: 16
                    bottomRightRadius: line.it.mine ? 5 : 16
                    bottomLeftRadius: line.it.mine ? 16 : 5
                    color: line.it.mine ? Theme.accent : Theme.dark ? Qt.rgba(1, 1, 1, 0.1) : "#ffffff"
                    Column {
                        id: inside
                        x: words.visible ? 12 : 6
                        y: words.visible ? 7 : 6
                        spacing: 6
                        Column {
                            id: pictures
                            visible: line.it.files.length > 0
                            spacing: 4
                            Repeater {
                                model: line.it.files
                                Rectangle {
                                    id: file
                                    required property var modelData
                                    width: image.visible ? image.width : Theme.px(170)
                                    height: image.visible ? image.height : Theme.px(40)
                                    radius: 11
                                    color: Qt.rgba(0, 0, 0, 0.14)
                                    Image { id: image; visible: status === Image.Ready; source: file.modelData.image; width: Math.min(220, implicitWidth * 1.6); height: implicitWidth ? width * implicitHeight / implicitWidth : 0 }
                                    Glyph { visible: !image.visible; x: 10; anchors.verticalCenter: parent.verticalCenter; name: "file-present"; size: Theme.px(20); color: words.color }
                                    Text { visible: !image.visible; x: 18 + Theme.px(20); width: parent.width - x - 10; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideMiddle; text: file.modelData.kind; textFormat: Text.PlainText; color: words.color; font.pixelSize: Theme.px(12) }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { sms.fetch(file.modelData.part, file.modelData.name); page.app.toast(qsTr("Bringing it from the phone"), "download"); } }
                                }
                            }
                        }
                        TextEdit {
                            id: words
                            readonly property real most: chat.width * 0.76 - 24
                            visible: line.it.body !== ""
                            width: Math.min(most, measure.implicitWidth + 1)
                            text: Say.linked(line.it.body, line.it.mine ? Theme.accentText : Theme.accent)
                            textFormat: TextEdit.RichText
                            wrapMode: TextEdit.Wrap
                            readOnly: true
                            selectByMouse: true
                            color: line.it.mine ? Theme.accentText : Theme.text
                            selectionColor: line.it.mine ? Qt.rgba(0, 0, 0, 0.3) : Qt.alpha(Theme.accent, 0.4)
                            selectedTextColor: color
                            font.pixelSize: Theme.px(13)
                            onLinkActivated: link => Qt.openUrlExternally(link)
                            HoverHandler { cursorShape: words.hoveredLink ? Qt.PointingHandCursor : Qt.IBeamCursor }
                            Text { id: measure; visible: false; text: line.it.body; textFormat: Text.PlainText; font: words.font }
                        }
                    }
                }
                Text {
                    id: foottext
                    readonly property var newer: sms.messages[line.index - 1]
                    readonly property bool last: !newer || newer.mine !== line.it.mine || newer.date - line.it.date > 300000
                    visible: last
                    height: visible ? 5 + Theme.px(14) : 0
                    y: bubble.y + bubble.height + 2
                    x: line.it.mine ? parent.width - width - 4 : 4
                    text: line.it.failed ? qsTr("Not sent") : line.it.date ? Say.hour(line.it.date) : ""
                    color: line.it.failed ? Theme.danger : Theme.dim
                    font.pixelSize: Theme.px(10)
                }
            }
        }
        Column {
            id: foot
            visible: page.talking
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10 }
            spacing: 6
            Flow {
                visible: page.files.length > 0
                width: parent.width
                spacing: 6
                Repeater {
                    model: page.files
                    PillButton { required property var modelData; required property int index; height: Theme.px(26); glyph: "close"; text: modelData.split("/").pop(); onClicked: page.files = page.files.filter((f, i) => i !== index) }
                }
            }
            Row {
                width: parent.width
                spacing: 6
                GlyphButton {
                    id: attach
                    visible: !page.writing
                    anchors.bottom: parent.bottom
                    width: Theme.px(38)
                    height: width
                    size: Theme.px(20)
                    above: true
                    glyph: "attach-file"
                    label: qsTr("Attach")
                    onClicked: page.app.chooseFiles(urls => { page.files = page.files.concat(urls.map(u => page.app.localPath(u))); box.input.forceActiveFocus(); })
                }
                TextArea { id: box; width: parent.width - (attach.visible ? 2 : 1) * (6 + Theme.px(38)); hint: qsTr("Text message"); onAccepted: page.send() }
                SendButton { anchors.bottom: parent.bottom; enabled: box.text.trim() !== "" || page.files.length > 0; onClicked: page.send() }
            }
        }
    }
}
