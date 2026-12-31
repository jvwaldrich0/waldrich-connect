// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// The volume of each output of a computer.
Card {
    id: card
    required property var app
    property var sinks: []
    title: qsTr("Volume")
    visible: remote.on && sinks.length > 0
    spacing: 10
    function read() {
        try {
            sinks = JSON.parse(remote.values.sinks || "[]");
        } catch (error) {
            sinks = [];
        }
    }
    Plugin {
        id: remote
        app: card.app
        name: "remotesystemvolume"
        onValuesChanged: card.read()
        onEmitted: (name, values) => { // these two don't come in the list
            const key = ({ volumeChanged: "volume", mutedChanged: "muted" })[name];
            if (key)
                card.sinks = card.sinks.map(s => s.name === values[0] ? Object.assign({}, s, { [key]: values[1] }) : s);
        }
    }
    Repeater {
        model: card.sinks.length
        Item {
            id: sink
            required property int index
            readonly property var it: card.sinks[index] ?? ({})
            width: parent.width
            height: Theme.px(38)
            GlyphButton {
                x: -4
                y: Theme.px(13)
                glyph: sink.it.muted ? "volume-off" : "volume-up"
                label: sink.it.muted ? qsTr("Unmute") : qsTr("Mute")
                onClicked: remote.call("sendMuted", "sb", [sink.it.name, !sink.it.muted])
            }
            Text { x: 2 + Theme.px(28); width: parent.width - x; elide: Text.ElideRight; text: sink.it.description || sink.it.name || ""; textFormat: Text.PlainText; color: Theme.text; font.pixelSize: Theme.px(12) }
            Slide {
                x: 2 + Theme.px(28)
                y: Theme.px(17)
                width: parent.width - x
                live: true
                label: sink.it.description ?? ""
                tint: sink.it.muted ? Theme.faint : Theme.accent
                value: (sink.it.volume ?? 0) / (sink.it.maxVolume || 100)
                onMoved: value => remote.call("sendVolume", "si", [sink.it.name, Math.round(value * (sink.it.maxVolume || 100))])
            }
        }
    }
}
