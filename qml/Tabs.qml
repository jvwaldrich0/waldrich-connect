// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// The pages of a device. With little room only the open one has its name.
Rectangle {
    id: tabs
    property var options: [] // [{ id, name, glyph }]
    property string current
    property bool tight: false
    signal picked(string id)
    implicitWidth: row.width + 6
    implicitHeight: Theme.px(34)
    radius: height / 2
    color: Theme.action
    Row {
        id: row
        x: 3
        y: 3
        Repeater {
            model: tabs.options
            Rectangle {
                id: tab
                required property var modelData
                readonly property bool on: modelData.id === tabs.current
                width: label.visible ? label.x + label.implicitWidth + 14 : 24 + Theme.px(16)
                height: Theme.px(28)
                radius: height / 2
                color: on ? (Theme.dark ? Qt.rgba(1, 1, 1, 0.14) : "#ffffff") : area.containsMouse ? Theme.hover : "transparent"
                border.width: activeFocus ? 2 : 0
                border.color: Theme.accent
                activeFocusOnTab: true
                Accessible.role: Accessible.PageTab
                Accessible.name: modelData.name
                Accessible.selected: on
                Accessible.onPressAction: tabs.picked(modelData.id)
                Keys.onSpacePressed: tabs.picked(modelData.id)
                Keys.onReturnPressed: tabs.picked(modelData.id)
                Glyph { x: label.visible ? 11 : 12; anchors.verticalCenter: parent.verticalCenter; size: Theme.px(16); name: tab.modelData.glyph; color: tab.on ? Theme.accent : Theme.dim }
                Text {
                    id: label
                    visible: !tabs.tight || tab.on
                    x: 17 + Theme.px(16)
                    anchors.verticalCenter: parent.verticalCenter
                    text: tab.modelData.name
                    color: tab.on ? Theme.text : Theme.dim
                    font.pixelSize: Theme.px(12)
                    font.weight: Font.Medium
                }
                MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: tabs.picked(tab.modelData.id) }
                Tip { shown: area.containsMouse && !label.visible; text: tab.modelData.name }
            }
        }
    }
}
