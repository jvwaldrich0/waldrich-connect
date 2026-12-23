// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// The commands that the device lets others run on it.
Card {
    id: card
    required property var app
    readonly property var commands: {
        try {
            const all = JSON.parse(remote.values.commands || "{}");
            return Object.keys(all).map(key => ({ key: key, name: all[key].name ?? key })).sort((a, b) => a.name.localeCompare(b.name));
        } catch (error) {
            return [];
        }
    }
    title: qsTr("Commands")
    visible: remote.on && commands.length > 0
    tools: GlyphButton { visible: remote.values.canAddCommand ?? false; glyph: "edit"; label: qsTr("Change them on the device"); onClicked: { remote.call("editCommands"); card.app.toast(qsTr("Go on at %1").arg(card.app.device.name), "edit"); } }
    Plugin { id: remote; app: card.app; name: "remotecommands" }
    Flow {
        width: parent.width
        spacing: 6
        Repeater {
            model: card.commands
            PillButton {
                required property var modelData
                glyph: "bolt"
                text: modelData.name
                onClicked: { remote.call("triggerCommand", "s", [modelData.key]); card.app.toast(qsTr("“%1” sent").arg(modelData.name), "bolt"); }
            }
        }
    }
}
