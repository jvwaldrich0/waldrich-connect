// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// The device, drawn: its screen fills up with the charge of the battery.
Item {
    id: mock
    property string type: "phone"
    property int charge: -1
    property bool charging: false
    property real level: Math.max(0, charge) // what is drawn
    Behavior on level { NumberAnimation { duration: 700 * Theme.pace; easing.type: Easing.OutCubic } }
    property string network
    property int bars: -1
    property bool lit: true // reachable
    property bool locked: false
    property bool calling: false // moves, while it rings
    readonly property bool hand: type === "phone" || type === "tablet"
    readonly property real ratio: type === "phone" ? 0.49 : type === "tablet" ? 0.72 : 1.5
    readonly property color low: charging ? "#1fae52" : charge >= 0 && charge <= 15 ? "#e5453b" : Theme.accent
    readonly property real unit: Math.min(width / ratio / (type === "laptop" ? 1.2 : 1), height * (hand ? 1 : 0.86)) / 100 // of the height of the body

    Accessible.role: Accessible.Graphic
    Accessible.name: charge >= 0 ? qsTr("Battery at %1%").arg(charge) : ""

    Rectangle {
        id: body
        anchors.horizontalCenter: parent.horizontalCenter
        y: (parent.height - height * (mock.hand ? 1 : 1.12)) / 2
        height: 100 * mock.unit
        width: height * mock.ratio
        radius: (mock.type === "phone" ? 8.5 : 5) * mock.unit
        color: Theme.dark ? "#0b0b0d" : "#26262a"
        border.width: Math.max(1, 0.7 * mock.unit)
        border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.26) : Qt.rgba(1, 1, 1, 0.4)

        SequentialAnimation on rotation {
            running: mock.calling && Theme.pace > 0
            loops: 5
            NumberAnimation { to: 3; duration: 55 }
            NumberAnimation { to: -3; duration: 110 }
            NumberAnimation { to: 0; duration: 55 }
            PauseAnimation { duration: 160 }
        }

        Rectangle {
            id: screen
            anchors { fill: parent; margins: 2.6 * mock.unit }
            radius: Math.max(0, body.radius - 2.4 * mock.unit)
            gradient: Gradient {
                GradientStop { position: 0; color: mock.lit ? Qt.tint("#17171c", Qt.alpha(mock.low, 0.3)) : "#1b1b1f" }
                GradientStop { position: 1; color: mock.lit ? Qt.tint("#101014", Qt.alpha(mock.low, 0.12)) : "#141417" }
            }
            Rectangle { // the charge
                visible: mock.lit && mock.charge >= 0
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: Math.max(2 * radius, parent.height * mock.level / 100)
                radius: screen.radius
                topLeftRadius: mock.level >= 97 ? radius : 2.2 * mock.unit
                topRightRadius: topLeftRadius
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.lighter(mock.low, 1.22) }
                    GradientStop { position: 1; color: Qt.darker(mock.low, 1.5) }
                }
                Rectangle { // light on its surface
                    x: parent.topLeftRadius
                    y: 0.6 * mock.unit
                    width: parent.width - 2 * x
                    height: Math.max(1, 0.5 * mock.unit)
                    radius: height / 2
                    color: Qt.rgba(1, 1, 1, 0.45)
                }
            }
            Text {
                visible: mock.network !== ""
                x: 5 * mock.unit
                y: 3 * mock.unit
                text: mock.network
                textFormat: Text.PlainText
                color: Qt.rgba(1, 1, 1, 0.85)
                font.pixelSize: Math.max(7, 4.6 * mock.unit)
                font.weight: Font.DemiBold
            }
            Row {
                visible: mock.bars >= 0 && mock.type === "phone"
                anchors { right: parent.right; rightMargin: 5 * mock.unit }
                y: 3.6 * mock.unit
                spacing: 0.7 * mock.unit
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        anchors.bottom: parent?.bottom
                        width: 1.3 * mock.unit
                        height: (1.6 + index * 0.9) * mock.unit
                        radius: width / 2
                        color: Qt.rgba(1, 1, 1, index < mock.bars ? 0.9 : 0.28)
                    }
                }
            }
            Rectangle { // the hole of the camera
                visible: mock.type === "phone"
                anchors.horizontalCenter: parent.horizontalCenter
                y: 3 * mock.unit
                width: 3.6 * mock.unit
                height: width
                radius: width / 2
                color: "#050506"
            }
            Column {
                anchors.centerIn: parent
                spacing: 1.2 * mock.unit
                Glyph {
                    visible: mock.locked || mock.charging || mock.charge < 0 || !mock.lit
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: (mock.charge < 0 || !mock.lit ? 20 : 11) * mock.unit
                    name: !mock.lit ? "link-off" : mock.locked ? "lock" : mock.charging ? "bolt" : Say.glyph(mock.type)
                    color: Qt.rgba(1, 1, 1, mock.lit ? 0.92 : 0.35)
                }
                Text {
                    visible: mock.lit && mock.charge >= 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: mock.charge + "%"
                    color: "#ffffff"
                    font.pixelSize: Math.max(9, 13 * mock.unit)
                    font.weight: Font.Bold
                    font.features: ({ "tnum": 1 })
                }
            }
            Rectangle { // light on the glass
                anchors.fill: parent
                radius: parent.radius
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.12) }
                    GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.02) }
                    GradientStop { position: 1; color: "transparent" }
                }
            }
        }
        Rectangle { // the keyboard of a laptop or the foot of a screen
            visible: !mock.hand
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom; topMargin: mock.type === "laptop" ? 0 : 5 * mock.unit }
            width: mock.type === "laptop" ? parent.width * 1.2 : parent.width * 0.34
            height: 5 * mock.unit
            radius: height / 2
            topLeftRadius: mock.type === "laptop" ? 0 : radius
            topRightRadius: topLeftRadius
            color: Theme.dark ? "#3a3a40" : "#b9b9c0"
        }
        Rectangle {
            visible: !mock.hand && mock.type !== "laptop"
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom }
            width: 8 * mock.unit
            height: 6 * mock.unit
            color: Theme.dark ? "#2c2c31" : "#a5a5ad"
        }
    }
}
