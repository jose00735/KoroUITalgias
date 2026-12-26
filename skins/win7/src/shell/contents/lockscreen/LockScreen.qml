// Windows 7 lock screen, the same design as the login screen. The compiled locker (kscreenlocker.patch of the Cupertino skin; both skins use its place)
// loads it. If this file cannot be loaded, it shows Plasma's normal lock screen instead.
import QtQuick
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.breeze.components as BreezeComponents
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator
import org.kde.plasma.private.sessions as Sessions
import org.kde.plasma.workspace.components as WorkspaceComponents
import org.kde.plasma.workspace.keyboardlayout as Keyboards

Item {
    id: root
    implicitWidth: 800; implicitHeight: 600

    // Set by the locker
    property bool viewVisible: false
    property bool locked: false
    property string notification
    signal clearPassword()

    property string message: ""
    property string waiting: ""          // typed during the pause after a wrong password
    property bool open: false            // unlocked without a password (fingerprint, smart card)
    readonly property bool busy: waiting !== ""

    function submit() {
        if (busy) return;
        if (open) { Qt.quit(); return; }
        const typed = secret.text;
        message = "";
        if (authenticator.inPasswordDelay) waiting = typed;
        else authenticator.respond(typed);
    }
    Connections {
        target: authenticator
        function onFailed(kind) {
            if (kind != 0) return;       // the others report through their messages
            secret.text = "";
            root.waiting = "";
            shake.start();
            authenticator.startAuthenticating();
            secret.input.forceActiveFocus();
        }
        function onSucceeded() {
            authenticator.stopAuthenticating();
            if (authenticator.hadPrompt) Qt.quit(); else root.open = true;
        }
        function onInPasswordDelayChanged() {
            if (authenticator.inPasswordDelay || root.waiting === "") return;
            const typed = root.waiting;
            root.waiting = "";
            authenticator.respond(typed);
        }
        function onInfoMessageChanged() { if (authenticator.infoMessage) root.message = authenticator.infoMessage; }
        function onErrorMessageChanged() { if (authenticator.errorMessage) root.message = authenticator.errorMessage; }
    }
    // Keeps the password check ready while the screen is shown
    Timer { interval: 1000; repeat: true; running: !authenticator.unlocked; triggeredOnStart: true; onTriggered: authenticator.startAuthenticating() }
    onClearPassword: secret.text = ""
    Sessions.SessionManagement { id: session; onAboutToSuspend: root.clearPassword() }
    KeyboardIndicator.KeyState { id: caps; key: Qt.Key_CapsLock }

    Rectangle { anchors.fill: parent; color: "#1d1e21" }
    Image {
        anchors.fill: parent
        source: Qt.resolvedUrl("background")
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
    }

    Item {
        id: ui
        anchors.fill: parent
        focus: true
        opacity: 0
        NumberAnimation on opacity { to: 1; duration: 200 }
        HoverHandler { onPointChanged: if (root.Window.window && !root.Window.active) root.Window.window.requestActivate() }
        Keys.onEscapePressed: root.clearPassword()
        Component.onCompleted: Qt.callLater(() => secret.input.forceActiveFocus())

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

        Item {
            id: person
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round((parent.height - 300) / 2)
            width: 320; height: 300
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
                source: kscreenlocker_userImage ? "file://" + kscreenlocker_userImage.split("/").map(encodeURIComponent).join("/") : Qt.resolvedUrl("user.png")
            }
            Text {
                id: name
                anchors { top: avatar.bottom; topMargin: 12; horizontalCenter: parent.horizontalCenter }
                width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                text: kscreenlocker_userName
                color: "white"; font.pixelSize: 25
                style: Text.Raised; styleColor: "#80000000"
            }
            Text {
                id: state
                anchors { top: name.bottom; topMargin: 2; horizontalCenter: parent.horizontalCenter }
                text: "Locked"; color: "white"; font.pixelSize: 14; style: Text.Raised; styleColor: "#80000000"
            }
            Field {
                id: secret
                locked: root.busy
                anchors { top: state.bottom; topMargin: 10; horizontalCenter: parent.horizontalCenter }
                visible: !root.open
                hint: "Password"
                hidden: true
                capsLock: caps.locked
                opacity: root.busy ? 0.6 : 1
                onAccepted: root.submit()
            }
            Rectangle {
                anchors { top: state.bottom; topMargin: 10; horizontalCenter: parent.horizontalCenter }
                visible: root.open
                onVisibleChanged: if (visible) forceActiveFocus()
                width: 90; height: 26; radius: 5
                color: "#f0f1f3"; border { width: 1; color: "#5c6067" }
                Text { anchors.centerIn: parent; text: "Unlock"; color: "#1c1c1c"; font.pixelSize: 14 }
                Accessible.role: Accessible.Button
                Accessible.name: "Unlock"
                Keys.onReturnPressed: root.submit()
                Keys.onEnterPressed: root.submit()
                MouseArea { anchors.fill: parent; onClicked: root.submit() }
            }
            Text {
                anchors { top: state.bottom; topMargin: 48; horizontalCenter: parent.horizontalCenter }
                width: 420; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                text: root.message
                textFormat: Text.PlainText
                color: "#d8dade"; font.pixelSize: 13
            }
        }

        Image {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 34 }
            height: 50; fillMode: Image.PreserveAspectFit; mipmap: true
            source: Qt.resolvedUrl("brand.png")
        }
        Rectangle {
            id: other
            visible: session.canSwitchUser
            anchors { horizontalCenter: parent.horizontalCenter; top: person.bottom; topMargin: 26 }
            width: 104; height: 27; radius: 3
            border { width: 1; color: "#a0102a4c" }
            gradient: Gradient { GradientStop { position: 0; color: over.containsMouse ? "#c0e8f8ff" : "#90ffffff" } GradientStop { position: .49; color: "#50b8dcf8" } GradientStop { position: .5; color: "#303a78b4" } GradientStop { position: 1; color: "#70a8dcff" } }
            Text { anchors.centerIn: parent; text: "Switch User"; color: "white"; font.pixelSize: 13; style: Text.Raised; styleColor: "#90000000" }
            Accessible.role: Accessible.Button
            Accessible.name: "Switch User"
            MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; onClicked: { root.clearPassword(); session.switchUser(); } }
        }
        Corner {
            anchors { right: parent.right; bottom: parent.bottom; margins: 30 }
            entries: [{ name: "Sleep", on: session.canSuspend }, { name: "Hibernate", on: session.canHibernate }]
            onChosen: slot => { root.clearPassword(); if (slot === 0) session.suspend(); else session.hibernate(); }
        }
    }
}
