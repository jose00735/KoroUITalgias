// Windows 7 login screen: users in a row, a password field under the chosen one, the red button at the bottom right.
// Loaded by the patched plasma-login-greeter; if it cannot be loaded, the normal screen is used.
import QtQuick
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.breeze.components as BreezeComponents
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator
import org.kde.plasma.workspace.components as WorkspaceComponents
import org.kde.plasma.workspace.keyboardlayout as Keyboards
import org.kde.plasma.login as PlasmaLogin

Item {
    id: root
    anchors.fill: parent

    readonly property var users: PlasmaLogin.UserModel
    readonly property int userCount: users.rowCount()
    readonly property int otherSlot: userCount             // the last entry asks for a name
    property int chosen: userCount === 0 ? otherSlot : userCount > 7 ? otherSlot : PlasmaLogin.GreeterState.userListIndex
    property string message: ""
    property bool busy: false

    function choose(slot) {
        if (busy) return;
        message = "";
        PlasmaLogin.GreeterState.clearPasswords();
        chosen = slot;
        if (slot < userCount) PlasmaLogin.GreeterState.userListIndex = slot;
    }
    function login(name, password) {
        if (busy || !name) return;
        busy = true;
        message = "";
        PlasmaLogin.GreeterState.handleLoginRequest(name, password);
    }
    Connections {
        target: PlasmaLogin.Authenticator
        function onLoginFailed() { root.busy = false; root.failed(); }
        function onLoginSucceeded() { fade.start(); }
        function onInformationMessage(text) { root.message = text; }
    }
    signal failed()
    KeyboardIndicator.KeyState { id: caps; key: Qt.Key_CapsLock }

    Image {
        anchors.fill: parent
        source: Qt.resolvedUrl("background")
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
    }

    Item {
        id: ui
        anchors.fill: parent
        NumberAnimation { id: fade; target: ui; property: "opacity"; to: 0; duration: 250 }

        // Top right: keyboard, battery and clock
        Row {
            anchors { top: parent.top; right: parent.right; topMargin: 8; rightMargin: 16 }
            spacing: 16
            Item {
                width: 22; height: 22
                Kirigami.Icon { anchors.fill: parent; source: "input-keyboard-virtual"; isMask: true; color: "#d8dade" }
                Accessible.role: Accessible.Button
                Accessible.name: "On-screen keyboard"
                MouseArea {
                    anchors.fill: parent
                    onClicked: Keyboards.KWinVirtualKeyboard.visible ? Keyboards.KWinVirtualKeyboard.active = false : Keyboards.KWinVirtualKeyboard.forceActivate()
                }
            }
            Text {
                visible: layouts.hasMultipleKeyboardLayouts
                height: 22; verticalAlignment: Text.AlignVCenter
                text: layouts.layoutNames.shortName.toUpperCase()
                color: "#e4e6ea"; font.pixelSize: 14; font.weight: Font.Medium
                WorkspaceComponents.KeyboardLayoutSwitcher { id: layouts; anchors.fill: parent }
            }
            BreezeComponents.Battery { height: 22 }
            Text {
                id: clock
                height: 22; verticalAlignment: Text.AlignVCenter
                color: "#e4e6ea"; font.pixelSize: 14; font.weight: Font.Medium
                function tick() { const now = new Date(); text = now.toLocaleDateString(Qt.locale(), "ddd") + "  " + now.toLocaleTimeString(Qt.locale(), Locale.ShortFormat); }
                Component.onCompleted: tick()
                Timer { interval: 1000; running: true; repeat: true; onTriggered: clock.tick() }
            }
        }

        Image {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 34 }
            height: 50; fillMode: Image.PreserveAspectFit; mipmap: true
            source: Qt.resolvedUrl("brand.png")
        }

        Row {
            id: row
            anchors.horizontalCenter: parent.horizontalCenter
            // The middle of the picture, name and field is the middle of the screen
            y: Math.round((parent.height - 300) / 2)
            spacing: 26
            Repeater {
                model: root.userCount + 1
                Item {
                    id: person
                    required property int index
                    readonly property int slot: index
                    readonly property bool other: slot === root.otherSlot
                    readonly property bool current: root.chosen === slot
                    readonly property var at: other ? null : root.users.index(slot, 0)
                    readonly property string login: other ? "" : root.users.data(at, PlasmaLogin.UserModel.NameRole)
                    readonly property string title: other ? "Other…" : root.users.data(at, Qt.DisplayRole)
                    readonly property string face: other ? "" : String(root.users.data(at, PlasmaLogin.UserModel.IconRole) || "")
                    readonly property bool asks: other || root.users.data(at, PlasmaLogin.UserModel.NeedsPasswordRole) !== false
                    // Either the users or the "Other" entry, so what is shown is always centred
                    visible: other === (root.chosen === root.otherSlot)
                    width: root.userCount === 1 || current ? 320 : 190; height: 300
                    Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    opacity: current ? 1 : 0.62

                    function submit() { root.login(other ? nameField.text : login, secret.text); }
                    function focusField() { if (other && !nameField.text) nameField.input.forceActiveFocus(); else if (asks) secret.input.forceActiveFocus(); else forceActiveFocus(); }
                    onCurrentChanged: { secret.text = ""; if (current) Qt.callLater(focusField); }
                    Component.onCompleted: if (current) Qt.callLater(focusField)
                    Keys.onReturnPressed: if (!asks) submit()
                    Keys.onEnterPressed: if (!asks) submit()

                    Connections {
                        target: root
                        function onFailed() { if (!person.current) return; shake.start(); secret.text = ""; person.focusField(); }
                    }
                    SequentialAnimation {
                        id: shake
                        loops: 3
                        NumberAnimation { target: move; property: "x"; to: -14; duration: 45 }
                        NumberAnimation { target: move; property: "x"; to: 14; duration: 90 }
                        NumberAnimation { target: move; property: "x"; to: 0; duration: 45 }
                    }
                    transform: Translate { id: move }

                    Tile {
                        id: avatar
                        anchors.horizontalCenter: parent.horizontalCenter
                        source: person.face && !person.face.includes(".face.icon") || person.face.includes("/home/") ? (person.face.startsWith("/") ? "file://" + person.face : person.face) : Qt.resolvedUrl("user.png")
                    }
                    Text {
                        id: name
                        anchors { top: avatar.bottom; topMargin: 12; horizontalCenter: parent.horizontalCenter }
                        width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                        text: person.title
                        color: "white"; font.pixelSize: 25
                        style: Text.Raised; styleColor: "#80000000"
                    }
                    MouseArea {
                        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: name.bottom }
                        Accessible.role: Accessible.Button
                        Accessible.name: person.title
                        onClicked: { root.choose(person.slot); if (!person.asks) person.submit(); }
                    }
                    Column {
                        anchors { top: name.bottom; topMargin: 12; horizontalCenter: parent.horizontalCenter }
                        spacing: 8
                        visible: person.current
                        opacity: root.busy ? 0.6 : 1
                        Field {
                            id: nameField
                            locked: root.busy
                            visible: person.other
                            hint: "Name"
                            onAccepted: secret.input.forceActiveFocus()
                            onTextChanged: if (person.other) PlasmaLogin.GreeterState.userPromptUsername = text
                        }
                        Field {
                            id: secret
                            locked: root.busy
                            visible: person.asks
                            hint: "Password"
                            hidden: true
                            capsLock: caps.locked
                            onAccepted: person.submit()
                            onStep: direction => { const n = root.userCount; if (n > 1 && !person.other) root.choose((person.slot + direction + n) % n); }
                        }
                    }
                }
            }
        }
        Text {
            anchors { horizontalCenter: parent.horizontalCenter; top: row.bottom; topMargin: 4 }
            text: root.message
            color: "white"; font.pixelSize: 14
        }

        Corner {
            anchors { right: parent.right; bottom: parent.bottom; margins: 30 }
            readonly property var power: PlasmaLogin.SessionManagement
            entries: [{ name: "Shut down", on: power.canShutdown }, { name: "Restart", on: power.canReboot }, { name: "Sleep", on: power.canSuspend }]
            onChosen: slot => {
                PlasmaLogin.GreeterState.clearPasswords();
                if (slot === 2) power.suspend();
                else if (slot === 1) power.requestReboot(power.ConfirmationMode.Skip);
                else power.requestShutdown(power.ConfirmationMode.Skip);
            }
        }

        // Someone who is not in the list, or back to the list
        Text {
            anchors { horizontalCenter: parent.horizontalCenter; top: row.bottom; topMargin: 34 }
            visible: root.userCount > 0 && root.userCount <= 7
            text: root.chosen === root.otherSlot ? "Show Users" : "Switch User"
            color: "white"; font.pixelSize: 13
            Accessible.role: Accessible.Button
            Accessible.name: text
            MouseArea { anchors { fill: parent; margins: -8 }
                onClicked: root.choose(root.chosen === root.otherSlot ? Math.max(0, Math.min(root.userCount - 1, PlasmaLogin.GreeterState.userListIndex)) : root.otherSlot) }
        }

        // Which desktop to start; only shown when there is a choice
        Item {
            id: session
            readonly property var model: PlasmaLogin.SessionModel
            property bool open: false
            visible: model.rowCount() > 1
            anchors { left: parent.left; bottom: parent.bottom; margins: 18 }
            width: label.implicitWidth; height: 24
            Text { id: label; text: session.model.data(session.model.index(PlasmaLogin.GreeterState.sessionIndex, 0), Qt.DisplayRole) + "  ▴"; color: "white"; font.pixelSize: 13 }
            MouseArea { anchors.fill: parent; onClicked: session.open = !session.open }
            Rectangle {
                visible: session.open
                anchors { left: parent.left; bottom: parent.top; bottomMargin: 6 }
                width: list.width + 2; height: list.height + 10; radius: 5; color: "#f4f4f4"; border.color: "#8a8a8a"
                Column {
                    id: list
                    x: 1; y: 5; width: 230
                    Repeater {
                        model: session.model.rowCount()
                        Rectangle {
                            required property int index
                            width: list.width; height: 24
                            color: over.containsMouse ? "#3399ff" : "transparent"
                            Text { x: 14; anchors.verticalCenter: parent.verticalCenter; text: session.model.data(session.model.index(parent.index, 0), Qt.DisplayRole); font.pixelSize: 13; color: over.containsMouse ? "white" : "#222" }
                            MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; onClicked: { PlasmaLogin.GreeterState.sessionIndex = parent.index; session.open = false; } }
                        }
                    }
                }
            }
        }
    }
}
