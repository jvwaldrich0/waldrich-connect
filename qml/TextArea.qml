// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// Text of more than one line, which grows up to a limit.
Rectangle {
    id: box
    property alias text: edit.text
    property alias input: edit
    property string hint
    property int most: 120
    property int least: 38
    property bool enterSends: true
    signal accepted
    implicitWidth: Theme.px(200)
    implicitHeight: Math.max(Theme.px(least), Math.min(Theme.px(most), edit.implicitHeight + 2 * Theme.px(9)))
    radius: 19
    color: Theme.field
    border.width: edit.activeFocus ? 1.5 : 1
    border.color: edit.activeFocus ? Theme.accent : Theme.line

    Flickable {
        acceptedButtons: Qt.NoButton // else a click while it still moves would only stop it
        id: flick
        anchors { fill: parent; leftMargin: 15; rightMargin: 12; topMargin: Theme.px(9); bottomMargin: Theme.px(9) }
        clip: true
        contentHeight: edit.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        TextEdit {
            id: edit
            width: flick.width
            height: Math.max(implicitHeight, flick.height)
            wrapMode: TextEdit.Wrap
            textFormat: TextEdit.PlainText
            selectByMouse: true
            activeFocusOnTab: true
            color: Theme.text
            selectionColor: Qt.alpha(Theme.accent, 0.5)
            selectedTextColor: Theme.text
            font.pixelSize: Theme.px(13)
            Accessible.role: Accessible.EditableText
            Accessible.name: box.hint
            onCursorRectangleChanged: {
                if (cursorRectangle.y < flick.contentY)
                    flick.contentY = cursorRectangle.y;
                else if (cursorRectangle.y + cursorRectangle.height > flick.contentY + flick.height)
                    flick.contentY = cursorRectangle.y + cursorRectangle.height - flick.height;
            }
            Keys.onPressed: event => {
                const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
                if (enter && (event.modifiers & Qt.ControlModifier || box.enterSends && !(event.modifiers & Qt.ShiftModifier))) {
                    event.accepted = true;
                    box.accepted();
                } else if (enter) {
                    event.accepted = true;
                    insert(cursorPosition, "\n");
                } else if (event.key === Qt.Key_Tab) {
                    event.accepted = true;
                    nextItemInFocusChain().forceActiveFocus();
                }
            }
        }
        Text {
            visible: edit.text === "" && edit.preeditText === ""
            width: flick.width
            elide: Text.ElideRight
            text: box.hint
            textFormat: Text.PlainText
            color: Theme.faint
            font.pixelSize: Theme.px(13)
        }
    }
    HoverHandler { cursorShape: Qt.IBeamCursor }
}
