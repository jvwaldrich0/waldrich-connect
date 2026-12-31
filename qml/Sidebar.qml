// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// The devices, and this computer below. In a narrow window it is a page of its own.
Item {
    id: side
    required property var app
    required property Daemon daemon
    readonly property var devices: daemon.devices

    function group(device) {
        return !device ? "" : device.reachable && device.paired ? qsTr("Connected") : device.reachable ? qsTr("Available") : qsTr("Remembered");
    }

    ListView {
        acceptedButtons: Qt.NoButton // else a click while it still moves would only stop it
        id: list
        anchors { fill: parent; topMargin: 32 + Theme.px(14); bottomMargin: 14 + Theme.px(46); leftMargin: 8; rightMargin: 8 }
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: side.devices.length // by number, so that the rows stay while the devices change
        delegate: Item {
            id: item
            required property int index
            readonly property var device: side.devices[index] ?? null
            readonly property bool on: !side.app.compact && device !== null && device.id === side.app.device?.id
            readonly property bool first: index === 0 || side.group(side.devices[index - 1]) !== side.group(device)
            width: list.width
            height: Theme.px(56) + (first ? Theme.px(28) : 0)
            Text {
                visible: item.first
                x: 10
                y: Theme.px(8)
                text: side.group(item.device)
                color: Theme.dim
                font.pixelSize: Theme.px(11)
                font.weight: Font.DemiBold
            }
            Rectangle {
                y: item.first ? Theme.px(28) : 0
                width: parent.width
                height: Theme.px(56)
                radius: 14
                color: item.on ? Qt.alpha(Theme.accent, Theme.dark ? 0.24 : 0.16) : area.containsMouse ? Theme.hover : "transparent"
                Accessible.role: Accessible.ListItem
                Accessible.name: (item.device?.name ?? "") + ", " + side.group(item.device)
                Accessible.selected: item.on
                Accessible.onPressAction: side.app.choose(item.device.id)

                Remote {
                    id: battery
                    path: item.device ? item.device.path + "/battery" : ""
                    iface: "org.kde.kdeconnect.device.battery"
                    on: item.device?.has.battery ?? false
                }
                Rectangle {
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.px(36)
                    height: width
                    radius: 12
                    color: item.device?.reachable ? Qt.alpha(Theme.accent, 0.2) : Theme.action
                    Glyph {
                        anchors.centerIn: parent
                        size: Theme.px(19)
                        name: Say.glyph(item.device?.type)
                        color: item.device?.reachable ? Theme.accent : Theme.faint
                    }
                }
                Text {
                    x: 20 + Theme.px(36)
                    y: sub.visible ? Theme.px(10) : (parent.height - height) / 2
                    width: parent.width - x - (asks.visible ? 24 + Theme.px(10) : 10)
                    elide: Text.ElideRight
                    text: item.device?.name ?? ""
                    textFormat: Text.PlainText
                    color: item.device?.reachable ? Theme.text : Theme.dim
                    font.pixelSize: Theme.px(13)
                    font.weight: Font.Medium
                }
                Battery {
                    visible: charge >= 0
                    x: 20 + Theme.px(36)
                    y: Theme.px(31)
                    charge: battery.values.hasBattery === false ? -1 : battery.values.charge ?? -1
                    charging: battery.values.isCharging ?? false
                    id: power
                }
                Text {
                    id: sub
                    visible: true
                    opacity: power.visible ? 0 : 1
                    x: 20 + Theme.px(36)
                    y: Theme.px(30)
                    width: parent.width - x - 10
                    elide: Text.ElideRight
                    text: !item.device ? "" : item.device.asked ? qsTr("Wants to pair") : item.device.asking ? qsTr("Waiting for an answer") : !item.device.paired ? qsTr("Not paired") : item.device.reachable ? qsTr("Connected") : qsTr("Out of reach")
                    color: item.device?.asked ? Theme.accent : Theme.dim
                    font.pixelSize: Theme.px(11)
                }
                Rectangle {
                    id: asks
                    visible: item.device?.asked ?? false
                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                    width: Theme.px(10)
                    height: width
                    radius: width / 2
                    color: Theme.accent
                }
                MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: side.app.choose(item.device.id) }
            }
        }
    }
    Column {
        visible: side.devices.length === 0
        anchors.centerIn: parent
        width: parent.width - 40
        spacing: 8
        Glyph { anchors.horizontalCenter: parent.horizontalCenter; name: "devices"; size: Theme.px(34); color: Theme.faint }
        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: qsTr("No devices yet"); color: Theme.dim; font.pixelSize: Theme.px(13) }
    }
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 8 }
        height: Theme.px(46)
        radius: 14
        color: Theme.action
        Glyph { id: here; x: 12; anchors.verticalCenter: parent.verticalCenter; size: Theme.px(18); name: "desktop-windows"; color: Theme.dim }
        Text {
            anchors { left: here.right; leftMargin: 9; right: tools.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
            elide: Text.ElideRight
            text: side.daemon.name
            textFormat: Text.PlainText
            color: Theme.text
            font.pixelSize: Theme.px(12)
        }
        Row {
            id: tools
            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
            GlyphButton { above: true; glyph: "refresh"; label: qsTr("Look for devices"); spinning: spin.running; onClicked: { spin.restart(); side.daemon.search(); } Timer { id: spin; interval: 2200 } }
            GlyphButton { above: true; glyph: "settings"; label: qsTr("This computer"); onClicked: side.app.showPreferences() }
        }
    }
}
