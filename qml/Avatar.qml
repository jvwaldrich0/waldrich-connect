// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// A picture, or the first letter of a name.
Item {
    id: avatar
    property string name
    property string picture
    property bool group: false
    property real size: Theme.px(36)
    readonly property color tint: Say.color(name)
    implicitWidth: size
    implicitHeight: size
    Rectangle {
        visible: !cover.ready
        anchors.fill: parent
        radius: width * 0.32
        color: Qt.alpha(avatar.tint, 0.24)
        Text {
            visible: !person.visible
            anchors.centerIn: parent
            text: Say.initial(avatar.name)
            textFormat: Text.PlainText
            color: avatar.tint
            font.pixelSize: avatar.size * 0.42
            font.weight: Font.DemiBold
        }
        Glyph {
            id: person
            visible: avatar.group || /^\+?[\d\s()-]+$/.test(avatar.name)
            anchors.centerIn: parent
            name: avatar.group ? "group" : "person"
            size: avatar.size * 0.56
            color: avatar.tint
        }
    }
    Cover { id: cover; anchors.fill: parent; radius: width * 0.32; source: avatar.picture ? "file://" + avatar.picture : "" }
}
