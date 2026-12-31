// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// The settings of KDE Connect on this computer.
Sheet {
    id: sheet
    required property Daemon daemon
    glyph: "desktop-windows"
    light: true
    title: qsTr("This computer")
    subtitle: "Connect " + Qt.application.version + " · KDE Connect"
    onOpenChanged: if (open) { name.text = daemon.name; address.text = ""; } else daemon.rename(name.text)
    onAccepted: open = false

    TextBox { id: name; width: parent.width; label: qsTr("Name that others see"); onAccepted: sheet.open = false }
    Card {
        width: parent.width
        title: qsTr("Find devices by")
        visible: sheet.daemon.providers.length > 0
        Repeater {
            model: sheet.daemon.providers
            Item {
                id: provider
                required property var modelData
                width: parent.width
                height: Theme.px(28)
                Glyph { x: 2; anchors.verticalCenter: parent.verticalCenter; size: Theme.px(17); name: provider.modelData.id.toLowerCase().includes("bluetooth") ? "bluetooth" : "wifi"; color: Theme.dim }
                Text { x: 13 + Theme.px(17); anchors.verticalCenter: parent.verticalCenter; text: provider.modelData.name; textFormat: Text.PlainText; color: Theme.text; font.pixelSize: Theme.px(13) }
                Toggle { anchors { right: parent.right; verticalCenter: parent.verticalCenter } on: provider.modelData.on; label: provider.modelData.name; onToggled: on => sheet.daemon.setProvider(provider.modelData.id, on) }
            }
        }
    }
    Card {
        width: parent.width
        title: qsTr("Devices on other networks")
        Flow {
            visible: sheet.daemon.addresses.length > 0
            width: parent.width
            spacing: 6
            Repeater {
                model: sheet.daemon.addresses
                PillButton { required property string modelData; height: Theme.px(26); glyph: "close"; text: modelData; onClicked: sheet.daemon.setAddresses(sheet.daemon.addresses.filter(a => a !== modelData)) }
            }
        }
        Row {
            width: parent.width
            spacing: 8
            TextBox { id: address; width: parent.width - plus.width - 8; label: qsTr("IP address"); onAccepted: plus.add() }
            PillButton {
                id: plus
                height: Theme.px(40)
                glyph: "add"
                text: qsTr("Add")
                enabled: sheet.daemon.isAddress(address.text)
                function add() {
                    if (!enabled)
                        return;
                    const ip = address.text.trim();
                    if (!sheet.daemon.addresses.includes(ip))
                        sheet.daemon.setAddresses([...sheet.daemon.addresses, ip]);
                    address.text = "";
                }
                onClicked: add()
            }
        }
    }
    buttons: PillButton { primary: true; text: qsTr("Done"); onClicked: sheet.open = false }
}
