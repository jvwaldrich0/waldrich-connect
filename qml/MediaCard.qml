// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// What plays on the device.
Card {
    id: card
    required property var app
    readonly property var now: player.values
    readonly property var players: now.playerList ?? []
    readonly property bool some: players.length > 0
    readonly property color tint: cover.ready ? cover.tint : Theme.accent
    readonly property color bright: Theme.dark ? Qt.hsla(tint.hslHue, Math.min(0.9, tint.hslSaturation), 0.66, 1) : Qt.hsla(tint.hslHue, tint.hslSaturation, 0.42, 1)
    property real at: 0 // where the song is, counted here between answers
    readonly property real length: now.length ?? 0
    visible: some
    pad: 16
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: Qt.alpha(Qt.tint(Theme.sheet, Qt.alpha(card.tint, Theme.dark ? 0.34 : 0.26)), 0.94) }
        GradientStop { position: 1; color: Qt.alpha(Qt.tint(Theme.sheet, Qt.alpha(card.tint, 0.08)), 0.94) }
    }

    Plugin {
        id: player
        app: card.app
        name: "mprisremote"
        onPathChanged: ask.restart()
        onOnChanged: ask.restart()
        onValuesChanged: { card.at = values.position ?? 0; tick.since = Date.now(); card.hunt(); }
    }
    // The daemon starts with the first one by name. If that one is silent, look for one that plays.
    property string known
    property var untried: []
    function hunt() {
        const list = player.values.playerList ?? [], all = list.join("\n"); // “players” may still be the one before
        if (all !== known) {
            known = all;
            untried = list.filter(p => p !== player.values.player);
            wait.interval = 700; // the device tells first what each one plays
        }
        if (untried.length && !wait.running)
            wait.start();
    }
    Timer {
        id: wait
        onTriggered: {
            if (!player.values.title && card.untried.length) {
                interval = 150;
                player.set("player", card.untried[0]);
                card.untried = card.untried.slice(1);
                restart();
            } else {
                card.untried = [];
            }
        }
    }
    Timer { id: ask; interval: 300; running: true; onTriggered: player.call("requestPlayerList") }
    Timer {
        id: tick
        property real since: 0
        interval: 500
        repeat: true
        running: card.now.isPlaying === true && card.length > 0 && card.app.active
        onRunningChanged: if (running) player.refresh()
        onTriggered: {
            card.at = Math.min(card.length, card.at + Date.now() - since);
            since = Date.now();
        }
    }

    Item {
        width: parent.width
        height: Theme.px(84)
        Rectangle {
            visible: !cover.ready
            width: Theme.px(84)
            height: width
            radius: 14
            color: Qt.alpha(Theme.accent, 0.2)
            Glyph { anchors.centerIn: parent; name: "music-note"; size: Theme.px(36); color: Theme.accent }
        }
        Cover { id: cover; width: Theme.px(84); height: width; radius: 14; source: card.now.localAlbumArtUrl ?? "" }
        Column {
            x: 14 + Theme.px(84)
            width: parent.width - x
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: card.now.title || qsTr("Nothing playing")
                textFormat: Text.PlainText
                color: Theme.text
                font.pixelSize: Theme.px(16)
                font.weight: Font.DemiBold
            }
            Text {
                visible: text !== ""
                width: parent.width
                elide: Text.ElideRight
                text: [card.now.artist, card.now.album].filter(t => t).join(" · ")
                textFormat: Text.PlainText
                color: Theme.dim
                font.pixelSize: Theme.px(12)
            }
            Item { width: 1; height: 3 }
            Rectangle { // which app
                width: Math.min(parent.width, name.implicitWidth + (card.players.length > 1 ? 22 + Theme.px(14) : 20))
                height: Theme.px(22)
                radius: height / 2
                color: pick.containsMouse && card.players.length > 1 ? Theme.hover : Theme.action
                Text {
                    id: name
                    x: 10
                    width: Math.min(implicitWidth, parent.width - 20)
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: card.now.player ?? ""
                    textFormat: Text.PlainText
                    color: Theme.dim
                    font.pixelSize: Theme.px(11)
                }
                Glyph { visible: card.players.length > 1; anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter } size: Theme.px(14); name: "keyboard-arrow-down"; color: Theme.dim }
                MouseArea {
                    id: pick
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: card.players.length > 1
                    onClicked: card.app.picker.show(card.players.map(p => ({ name: p })), card.players.indexOf(card.now.player), i => { card.untried = []; player.set("player", card.players[i]); }, mapToItem(null, 0, height + 4))
                }
            }
        }
    }
    Item {
        visible: card.length > 0
        width: parent.width
        height: Theme.px(34)
        Slide {
            width: parent.width
            enabled: card.now.canSeek ?? false
            label: qsTr("Position")
            tint: card.bright
            value: card.length ? card.at / card.length : 0
            onMoved: value => { card.at = value * card.length; player.set("position", Math.round(card.at)); }
            id: seek
        }
        Text { y: Theme.px(20); text: Say.clock(seek.dragging ? seek.drag * card.length : card.at); color: Theme.dim; font.pixelSize: Theme.px(11); font.features: ({ "tnum": 1 }) }
        Text { y: Theme.px(20); anchors.right: parent.right; text: Say.clock(card.length); color: Theme.dim; font.pixelSize: Theme.px(11); font.features: ({ "tnum": 1 }) }
    }
    Item {
        width: parent.width
        height: Theme.px(40)
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            GlyphButton { width: Theme.px(36); height: width; size: Theme.px(24); tint: Theme.text; anchors.verticalCenter: parent.verticalCenter; glyph: "skip-previous"; label: qsTr("Previous"); onClicked: player.call("sendAction", "s", ["Previous"]) }
            Rectangle {
                width: Theme.px(40)
                height: width
                radius: width / 2
                color: play.pressed ? Qt.darker(card.bright, 1.15) : card.bright
                activeFocusOnTab: true
                border.width: activeFocus ? 2 : 0
                border.color: Theme.text
                Accessible.role: Accessible.Button
                Accessible.name: card.now.isPlaying ? qsTr("Pause") : qsTr("Play")
                Accessible.onPressAction: toggle()
                Keys.onSpacePressed: toggle()
                function toggle() { player.call("sendAction", "s", ["PlayPause"]); }
                Glyph { anchors.centerIn: parent; size: Theme.px(24); name: card.now.isPlaying ? "pause" : "play-arrow"; color: Theme.dark ? "#111114" : "#ffffff" }
                MouseArea { id: play; anchors.fill: parent; onClicked: parent.toggle() }
            }
            GlyphButton { width: Theme.px(36); height: width; size: Theme.px(24); tint: Theme.text; anchors.verticalCenter: parent.verticalCenter; glyph: "skip-next"; label: qsTr("Next"); onClicked: player.call("sendAction", "s", ["Next"]) }
        }
        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 4
            property real before: 0.5
            id: sound
            readonly property real level: (card.now.volume ?? 0) / 100
            GlyphButton {
                anchors.verticalCenter: parent.verticalCenter
                glyph: sound.level === 0 ? "volume-off" : sound.level < 0.5 ? "volume-down" : "volume-up"
                label: sound.level === 0 ? qsTr("Unmute") : qsTr("Mute")
                onClicked: {
                    if (sound.level > 0)
                        sound.before = sound.level;
                    player.set("volume", sound.level > 0 ? 0 : Math.round(sound.before * 100));
                }
            }
            Slide {
                width: Math.min(Theme.px(120), card.width - Theme.px(230))
                anchors.verticalCenter: parent.verticalCenter
                live: true
                label: qsTr("Volume")
                tint: Theme.dark ? Qt.rgba(1, 1, 1, 0.75) : Qt.rgba(0, 0, 0, 0.55)
                value: sound.level
                onMoved: value => player.set("volume", Math.round(value * 100))
            }
        }
    }
}
