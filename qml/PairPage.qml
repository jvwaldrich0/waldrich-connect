// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// A device that isn't paired, or that is out of reach.
Item {
    id: page
    required property var app
    required property Daemon daemon
    readonly property var device: app.device
    readonly property bool here: device?.reachable ?? false
    readonly property bool pairing: here && (device.asking || device.asked)
    property string error
    onDeviceChanged: if (pairing || (device?.paired ?? false)) error = ""
    Connections {
        target: page.daemon
        function onPairingFailed(id, error) { if (id === page.device?.id) page.error = error; }
    }

    Column {
        anchors.centerIn: parent
        width: Math.min(Theme.px(400), parent.width)
        spacing: 14
        Item {
            width: parent.width
            height: Math.min(Theme.px(190), page.height * 0.36)
            Rectangle { // waves, while it waits
                id: wave
                anchors.centerIn: parent
                width: Theme.px(150)
                height: width
                radius: width / 2
                visible: page.pairing
                color: "transparent"
                border.width: 2
                border.color: Theme.accent
                ParallelAnimation {
                    running: page.pairing && Theme.pace > 0
                    loops: Animation.Infinite
                    NumberAnimation { target: wave; property: "scale"; from: 0.7; to: 1.7; duration: 1700; easing.type: Easing.OutCubic }
                    NumberAnimation { target: wave; property: "opacity"; from: 0.5; to: 0; duration: 1700 }
                }
            }
            Mock { anchors.fill: parent; type: page.device?.type ?? "phone"; lit: page.here }
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: !page.device ? "" : !page.here ? qsTr("%1 is out of reach").arg(page.device.name) : page.device.asked ? qsTr("%1 wants to pair").arg(page.device.name) : page.device.asking ? qsTr("Accept on %1").arg(page.device.name) : qsTr("Pair with %1?").arg(page.device.name)
            textFormat: Text.PlainText
            color: Theme.text
            font.pixelSize: Theme.px(19)
            font.weight: Font.DemiBold
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            lineHeight: 1.12
            text: !page.here ? qsTr("Open KDE Connect on it, and check that both are on the same network.") : page.pairing ? qsTr("The same key has to be on both screens.") : qsTr("Paired devices can share files, notifications, messages and more. Only pair with those you trust.")
            color: Theme.dim
            font.pixelSize: Theme.px(13)
        }
        Row { // the key, in groups that are easy to compare
            visible: page.pairing
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            Repeater {
                model: page.pairing ? page.device.key.match(/.{1,4}/g) ?? [] : []
                Rectangle {
                    required property string modelData
                    width: key.implicitWidth + 28
                    height: Theme.px(46)
                    radius: 14
                    color: Theme.action
                    border.color: Theme.line
                    Text { id: key; anchors.centerIn: parent; text: parent.modelData; textFormat: Text.PlainText; color: Theme.text; font.pixelSize: Theme.px(22); font.family: "monospace"; font.weight: Font.DemiBold; font.letterSpacing: 2 }
                }
            }
        }
        Text {
            visible: page.error !== "" && !page.pairing
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: page.error
            textFormat: Text.PlainText
            color: Theme.danger
            font.pixelSize: Theme.px(12)
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            PillButton { visible: page.here && !page.pairing; primary: true; glyph: "link"; text: qsTr("Pair"); onClicked: { page.error = ""; page.daemon.pairing(page.device.id, "requestPairing"); } }
            PillButton { visible: page.pairing; text: page.device?.asked ? qsTr("Reject") : qsTr("Cancel"); onClicked: page.daemon.pairing(page.device.id, "cancelPairing") }
            PillButton { visible: page.here && (page.device?.asked ?? false); primary: true; glyph: "check"; text: qsTr("Accept"); onClicked: page.daemon.pairing(page.device.id, "acceptPairing") }
            PillButton { visible: !page.here; text: qsTr("Forget"); onClicked: page.app.unpair() }
            PillButton { visible: !page.here; primary: true; glyph: "refresh"; text: qsTr("Look again"); onClicked: { page.daemon.search(); page.app.toast(qsTr("Looking for devices"), "refresh"); } }
        }
    }
}
