// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

Rectangle {
    id: button
    signal clicked
    width: Theme.px(38)
    height: width
    radius: width / 2
    opacity: enabled ? 1 : 0.4
    color: area.pressed ? Qt.darker(Theme.accent, 1.15) : area.containsMouse ? Qt.lighter(Theme.accent, 1.08) : Theme.accent
    activeFocusOnTab: true
    border.width: activeFocus ? 2 : 0
    border.color: Theme.text
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Send")
    Accessible.onPressAction: clicked()
    Keys.onSpacePressed: clicked()
    Keys.onReturnPressed: clicked()
    Glyph { anchors.centerIn: parent; anchors.horizontalCenterOffset: 1; name: "send"; size: Theme.px(18); color: Theme.accentText }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: button.clicked() }
}
