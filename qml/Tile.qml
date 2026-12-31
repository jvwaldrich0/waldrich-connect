// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// Something to do with the device, with one click.
Rectangle {
    id: tile
    property string glyph
    property string text
    property bool active: false
    signal clicked
    implicitWidth: Theme.px(84)
    implicitHeight: Theme.px(74)
    radius: 16
    opacity: enabled ? 1 : 0.4
    color: active ? Qt.alpha(Theme.accent, 0.24) : area.pressed ? Theme.line : area.containsMouse ? Theme.hover : Theme.action
    scale: area.pressed ? 0.97 : 1
    border.width: activeFocus ? 2 : 0
    border.color: Theme.accent
    activeFocusOnTab: true
    Behavior on scale { NumberAnimation { duration: 90 * Theme.pace } }
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: clicked()
    Keys.onSpacePressed: clicked()
    Keys.onReturnPressed: clicked()
    Glyph {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Theme.px(14)
        size: Theme.px(22)
        name: tile.glyph
        color: tile.active || area.containsMouse ? Theme.accent : Theme.text
    }
    Text {
        x: 4
        y: Theme.px(40)
        width: parent.width - 8
        height: Theme.px(30)
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: lineCount > 1 ? Text.AlignTop : Text.AlignVCenter
        wrapMode: Text.Wrap
        maximumLineCount: 2
        elide: Text.ElideRight
        lineHeight: 0.95
        text: tile.text
        textFormat: Text.PlainText
        color: Theme.text
        font.pixelSize: Theme.px(11)
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: tile.clicked() }
}
