// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// A small battery with its charge.
Item {
    id: battery
    property int charge: -1
    property bool charging: false
    readonly property color tint: charging ? Theme.good : charge <= 15 ? Theme.danger : Theme.text
    visible: charge >= 0
    implicitWidth: row.width
    implicitHeight: Theme.px(14)
    Accessible.role: Accessible.StaticText
    Accessible.name: qsTr("Battery at %1%").arg(charge)
    Row {
        id: row
        spacing: 5
        anchors.verticalCenter: parent.verticalCenter
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: battery.charge + "%"
            color: Theme.dim
            font.pixelSize: Theme.px(11)
            font.features: ({ "tnum": 1 })
        }
        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: 22
            height: 11
            Rectangle {
                width: 20
                height: 11
                radius: 3.5
                color: "transparent"
                border.color: Theme.faint
                Rectangle {
                    x: 2
                    y: 2
                    width: Math.max(2, 16 * battery.charge / 100)
                    height: 7
                    radius: 2
                    color: battery.tint
                }
            }
            Rectangle { x: 20.5; y: 3.5; width: 1.5; height: 4; radius: 0.75; color: Theme.faint }
        }
    }
}
