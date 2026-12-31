// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// The mouse and the keyboard of this computer, on the device.
Item {
    id: page
    required property var app
    readonly property bool hand: app.device?.type === "phone" || app.device?.type === "tablet"
    readonly property bool locked: locker.item?.locked ?? false
    readonly property bool canType: keyboard.on && (keyboard.values.remoteState ?? false)

    Plugin { id: mouse; app: page.app; name: "remotecontrol" }
    Plugin { id: keyboard; app: page.app; name: "remotekeyboard" }
    Loader { id: locker; source: "Locker.qml"; onLoaded: item.window = page.app }
    Connections { target: locker.item; function onMoved(by) { page.move(by.x, by.y); } }
    onVisibleChanged: if (!visible && locked) locker.item.lock(false)

    // The moves of a moment go together, as the network is slower than the mouse
    property real dx: 0
    property real dy: 0
    function move(x, y) { dx += x; dy += y; if (!flush.running) flush.start(); }
    function tell(body) { flush.now(); mouse.call("sendCommand", "a{sv}", [body]); }
    function press(key, modifiers, text) { keyboard.call("sendQKeyEvent", "a{sv}", [{ key: key, modifiers: modifiers ?? 0, text: text ?? "" }]); }
    Timer {
        id: flush
        interval: 12
        onTriggered: now()
        function now() {
            stop();
            const x = Math.trunc(page.dx), y = Math.trunc(page.dy);
            if (x || y)
                mouse.call("moveCursor", "(ii)", [Qt.point(x, y)]);
            page.dx -= x;
            page.dy -= y;
        }
    }

    Rectangle {
        id: pad
        visible: mouse.on
        width: parent.width
        height: parent.height - below.height - 12
        radius: 20
        color: page.locked ? Qt.alpha(Theme.accent, 0.12) : Theme.row
        border.width: page.locked ? 1.5 : 1
        border.color: page.locked ? Theme.accent : Theme.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)
        clip: true

        Canvas { // dots, to feel the movement
            anchors.fill: parent
            anchors.margins: 14
            opacity: 0.5
            property color dot: Theme.faint
            onDotChanged: requestPaint()
            onPaint: {
                const c = getContext("2d");
                c.reset();
                c.fillStyle = Qt.alpha(dot, 0.28);
                for (let x = 6; x < width; x += 26)
                    for (let y = 6; y < height; y += 26)
                        c.fillRect(x, y, 2, 2);
            }
        }
        Column {
            anchors.centerIn: parent
            width: parent.width - 40
            spacing: 8
            opacity: area.pressed && !page.locked ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 140 * Theme.pace } }
            Glyph { anchors.horizontalCenter: parent.horizontalCenter; name: page.locked ? "mouse" : "touch-app"; size: Theme.px(36); color: page.locked ? Theme.accent : Theme.faint }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: page.locked ? qsTr("The mouse is on %1").arg(page.app.device?.name ?? "") : qsTr("Drag to move, click to tap, scroll with the wheel")
                textFormat: Text.PlainText
                color: Theme.text
                font.pixelSize: Theme.px(14)
                font.weight: Font.Medium
            }
            Text {
                visible: page.locked
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("Alt+X brings it back")
                color: Theme.dim
                font.pixelSize: Theme.px(12)
            }
        }
        Rectangle { // where the finger is
            visible: area.pressed && !page.locked
            x: area.mouseX - width / 2
            y: area.mouseY - height / 2
            width: Theme.px(46)
            height: width
            radius: width / 2
            color: Qt.alpha(Theme.accent, 0.25)
            border.color: Theme.accent
        }
        MouseArea {
            id: area
            property point from
            property point last
            property bool still: true
            property bool holding: false
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            preventStealing: true
            pressAndHoldInterval: 550
            onPressed: event => {
                from = last = Qt.point(event.x, event.y);
                still = true;
                if (page.locked && event.button === Qt.LeftButton) {
                    holding = true;
                    page.tell({ singlehold: true });
                }
            }
            onPositionChanged: event => {
                if (page.locked)
                    return;
                if (still && Math.hypot(event.x - from.x, event.y - from.y) < 4)
                    return;
                still = false;
                page.move((event.x - last.x) * 1.4, (event.y - last.y) * 1.4);
                last = Qt.point(event.x, event.y);
            }
            onPressAndHold: event => {
                if (!page.locked && still && event.button === Qt.LeftButton) {
                    holding = true;
                    page.tell({ singlehold: true });
                }
            }
            onReleased: event => {
                if (holding)
                    page.tell({ singlerelease: true });
                else if (event.button === Qt.RightButton)
                    page.tell({ rightclick: true });
                else if (event.button === Qt.MiddleButton)
                    page.tell({ middleclick: true });
                else if (still && !page.locked)
                    page.tell({ singleclick: true });
                holding = false;
            }
            onCanceled: { if (holding) page.tell({ singlerelease: true }); holding = false; }
            onWheel: wheel => page.tell({ scroll: true, dx: wheel.angleDelta.x, dy: wheel.angleDelta.y })
        }
        GlyphButton {
            visible: locker.item?.can ?? false
            anchors { right: parent.right; top: parent.top; margins: 10 }
            width: Theme.px(34)
            height: width
            size: Theme.px(19)
            active: page.locked
            glyph: page.locked ? "lock" : "mouse"
            label: page.locked ? qsTr("Bring the mouse back") : qsTr("Move the mouse to the device")
            onClicked: { locker.item.lock(!page.locked); if (page.locked && page.canType) typing.forceActiveFocus(); }
        }
        Shortcut { sequence: "Alt+X"; enabled: page.visible && page.locked; onActivated: locker.item.lock(false) }
    }

    Column {
        id: below
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        spacing: 10
        Row { // the buttons
            visible: mouse.on
            width: parent.width
            spacing: 8
            Repeater {
                model: [{ name: qsTr("Left click"), say: "singleclick" }, { name: qsTr("Middle"), say: "middleclick" }, { name: qsTr("Right click"), say: "rightclick" }]
                PillButton { required property var modelData; width: (below.width - 16) / 3; height: Theme.px(38); text: modelData.name; onClicked: page.tell({ [modelData.say]: true }) }
            }
        }
        Rectangle {
            visible: keyboard.on
            width: parent.width
            height: Theme.px(46)
            radius: 16
            opacity: page.canType ? 1 : 0.6
            color: Theme.field
            border.width: typing.activeFocus ? 1.5 : 1
            border.color: typing.activeFocus ? Theme.accent : Theme.line
            Glyph { x: 14; anchors.verticalCenter: parent.verticalCenter; name: "keyboard"; size: Theme.px(20); color: typing.activeFocus ? Theme.accent : Theme.dim }
            Text {
                visible: typing.preeditText === ""
                x: 26 + Theme.px(20)
                width: keys.x - x - 8
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: !page.canType ? qsTr("To type, open a text field on the device with the KDE Connect keyboard") : typing.activeFocus ? qsTr("Typing on %1").arg(page.app.device?.name ?? "") : qsTr("Click here and type")
                textFormat: Text.PlainText
                color: typing.activeFocus ? Theme.text : Theme.dim
                font.pixelSize: Theme.px(13)
            }
            TextInput { // the letters pass through here, so accents typed in two keys work
                id: typing
                x: 26 + Theme.px(20)
                width: keys.x - x - 8
                anchors.verticalCenter: parent.verticalCenter
                enabled: page.canType
                activeFocusOnTab: true
                color: Theme.text
                font.pixelSize: Theme.px(14)
                Accessible.name: qsTr("Type on the device")
                onTextEdited: {
                    if (text === "")
                        return;
                    keyboard.call("sendKeyPress", "s", [text]);
                    text = "";
                }
                Keys.onPressed: event => {
                    const special = [Qt.Key_Backspace, Qt.Key_Delete, Qt.Key_Return, Qt.Key_Enter, Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down, Qt.Key_Home, Qt.Key_End, Qt.Key_PageUp, Qt.Key_PageDown, Qt.Key_Tab, Qt.Key_Escape].includes(event.key) || event.key >= Qt.Key_F1 && event.key <= Qt.Key_F12;
                    const combined = event.modifiers & (Qt.ControlModifier | Qt.MetaModifier) && event.key < 0x01000000;
                    if (event.key === Qt.Key_X && event.modifiers & Qt.AltModifier || !special && !combined)
                        return;
                    event.accepted = true;
                    page.press(event.key, event.modifiers, event.text);
                }
            }
            MouseArea { x: 0; width: keys.x; height: parent.height; cursorShape: Qt.IBeamCursor; enabled: page.canType; onClicked: typing.forceActiveFocus() }
            Row {
                id: keys
                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                enabled: page.canType
                opacity: enabled ? 1 : 0.4
                GlyphButton { above: true; glyph: "backspace"; label: qsTr("Erase"); onClicked: page.press(Qt.Key_Backspace) }
                GlyphButton { above: true; glyph: "keyboard-return"; label: qsTr("Enter"); onClicked: page.press(Qt.Key_Return) }
            }
        }
        Row { // for the slides of another computer
            visible: keyboard.on && !page.hand
            width: parent.width
            spacing: 8
            PillButton { width: (below.width - 16) / 3; height: Theme.px(38); glyph: "chevron-left"; text: qsTr("Slide"); onClicked: page.press(Qt.Key_PageUp) }
            PillButton { width: (below.width - 16) / 3; height: Theme.px(38); glyph: "slideshow"; text: qsTr("Present"); onClicked: page.press(Qt.Key_F5) }
            PillButton { width: (below.width - 16) / 3; height: Theme.px(38); glyph: "chevron-right"; text: qsTr("Slide"); onClicked: page.press(Qt.Key_PageDown) }
        }
    }
}
