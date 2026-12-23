// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// Text or a link for the device.
Sheet {
    id: sheet
    property var done: null
    glyph: "link"
    title: qsTr("Send text or a link")
    subtitle: qsTr("A link opens on the device, text goes to its clipboard")
    first: box.input
    function show(done) { sheet.done = done; box.text = ""; open = true; }
    function send() {
        if (box.text.trim() === "")
            return;
        open = false;
        done(box.text);
    }
    TextArea { id: box; width: parent.width; least: 110; most: 220; radius: 14; enterSends: false; hint: qsTr("Write or paste here"); onAccepted: sheet.send() }
    buttons: [
        PillButton { text: qsTr("Cancel"); onClicked: sheet.dismiss() },
        PillButton { primary: true; glyph: "send"; text: qsTr("Send"); enabled: box.text.trim() !== ""; onClicked: sheet.send() }
    ]
}
