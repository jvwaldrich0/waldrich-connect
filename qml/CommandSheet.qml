// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// A command that the device can run here.
Sheet {
    id: sheet
    property var done: null
    glyph: "terminal"
    first: name.input
    onAccepted: save()
    function show(command, done) {
        title = command ? qsTr("Change the command") : qsTr("New command");
        sheet.done = done;
        name.text = command?.name ?? "";
        text.text = command?.command ?? "";
        open = true;
    }
    function save() {
        if (!open || text.text.trim() === "") // Enter reaches the field and the sheet
            return;
        open = false;
        done(name.text.trim() || text.text.trim(), text.text.trim());
    }
    TextBox { id: name; width: parent.width; label: qsTr("Name"); onAccepted: text.input.forceActiveFocus() }
    TextBox { id: text; width: parent.width; label: qsTr("Command"); onAccepted: sheet.save() }
    Flow {
        width: parent.width
        spacing: 6
        Repeater {
            model: [{ name: qsTr("Lock the screen"), command: "loginctl lock-session" }, { name: qsTr("Sleep"), command: "systemctl suspend" }, { name: qsTr("Shut down"), command: "systemctl poweroff" }]
            PillButton { required property var modelData; height: Theme.px(26); text: modelData.name; onClicked: { name.text = modelData.name; text.text = modelData.command; } }
        }
    }
    buttons: [
        PillButton { text: qsTr("Cancel"); onClicked: sheet.dismiss() },
        PillButton { primary: true; text: qsTr("Save"); enabled: text.text.trim() !== ""; onClicked: sheet.save() }
    ]
}
