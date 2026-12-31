// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// The certificates of the two, to compare them.
Sheet {
    id: sheet
    property string text
    glyph: "shield"
    light: true
    title: qsTr("Keys of both")
    subtitle: qsTr("They are the same on the two devices")
    cardWidth: Theme.px(520)
    onAccepted: open = false
    TextEdit { width: parent.width; wrapMode: TextEdit.WrapAnywhere; readOnly: true; selectByMouse: true; text: sheet.text; textFormat: TextEdit.PlainText; color: Theme.text; selectionColor: Qt.alpha(Theme.accent, 0.5); font.pixelSize: Theme.px(12); font.family: "monospace" }
    buttons: PillButton { primary: true; text: "OK"; onClicked: sheet.open = false }
}
