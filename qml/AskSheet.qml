// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// Asks before something that can't be undone.
Sheet {
    id: sheet
    property string text
    property string yes
    property var done: null
    cardWidth: Theme.px(400)
    glyph: "warning"
    tint: Theme.warning
    light: true
    function show(title, text, yes, done) {
        sheet.title = title;
        sheet.text = text;
        sheet.yes = yes;
        sheet.done = done;
        open = true;
    }
    Text {
        width: parent.width
        wrapMode: Text.Wrap
        lineHeight: 1.12
        text: sheet.text
        textFormat: Text.PlainText
        color: Theme.text
        font.pixelSize: Theme.px(13)
    }
    buttons: [
        PillButton { text: qsTr("Cancel"); onClicked: sheet.dismiss() },
        PillButton { text: sheet.yes; primary: true; danger: true; onClicked: { sheet.open = false; sheet.done(); } }
    ]
}
