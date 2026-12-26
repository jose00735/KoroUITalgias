// Lock screen, the same design as the login screen. The compiled locker (src/apps/patches/kscreenlocker.patch)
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
            y: Math.round((parent.height - 190) / 2)
            width: 250; height: 260
            SequentialAnimation {
                id: shake
                loops: 3
                NumberAnimation { target: move; property: "x"; to: -14; duration: 45 }
                NumberAnimation { target: move; property: "x"; to: 14; duration: 90 }
                NumberAnimation { target: move; property: "x"; to: 0; duration: 45 }
            }
            transform: Translate { id: move }

            Item {
                id: avatar
                anchors.horizontalCenter: parent.horizontalCenter
                width: 104; height: 104
                Kirigami.ShadowedRectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: "#e9ebee"
                    shadow { size: 14; yOffset: 3; color: "#a0000000" }
                }
                Kirigami.ShadowedImage {
                    anchors { fill: parent; margins: 4 }
                    radius: width / 2
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(192 * Screen.devicePixelRatio, 192 * Screen.devicePixelRatio)
                    source: kscreenlocker_userImage ? "file://" + kscreenlocker_userImage.split("/").map(encodeURIComponent).join("/") : Qt.resolvedUrl("user.svg")
                }
            }
            Text {
                id: name
                anchors { top: avatar.bottom; topMargin: 12; horizontalCenter: parent.horizontalCenter }
                width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                text: kscreenlocker_userName
                color: "white"; font.pixelSize: 16; font.weight: Font.Medium
                style: Text.Raised; styleColor: "#80000000"
            }
            Field {
                id: secret
                anchors { top: name.bottom; topMargin: 12; horizontalCenter: parent.horizontalCenter }
                visible: !root.open
                hint: "Password"
                hidden: true
                capsLock: caps.locked
                opacity: root.busy ? 0.6 : 1
                onAccepted: root.submit()
            }
            Rectangle {
                anchors { top: name.bottom; topMargin: 12; horizontalCenter: parent.horizontalCenter }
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
                anchors { top: name.bottom; topMargin: 52; horizontalCenter: parent.horizontalCenter }
                width: 420; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                text: root.message
                textFormat: Text.PlainText
                color: "#d8dade"; font.pixelSize: 13
            }
        }

        Row {
            anchors { bottom: parent.bottom; bottomMargin: 44; horizontalCenter: parent.horizontalCenter }
            spacing: 34
            Below { picture: "sleep.svg"; label: "Sleep"; visible: session.canSuspend; onClicked: { root.clearPassword(); session.suspend(); } }
            Below { picture: "user.svg"; label: "Switch User"; visible: session.canSwitchUser; onClicked: { root.clearPassword(); session.switchUser(); } }
        }
    }

    component Below: Item {
        id: below
        property string picture
        property string label
        signal clicked()
        width: 86; height: 68
        Kirigami.ShadowedImage {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 42; height: 42
            color: "transparent"
            radius: below.picture === "user.svg" ? 21 : 0
            border { width: below.picture === "user.svg" ? 2 : 0; color: "#e9ebee" }
            sourceSize: Qt.size(42 * Screen.devicePixelRatio, 42 * Screen.devicePixelRatio)
            source: Qt.resolvedUrl(below.picture)
            opacity: press.pressed ? 0.6 : 1
        }
        Text { anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
            text: below.label; color: "#d8dade"; font.pixelSize: 13; style: Text.Raised; styleColor: "#80000000" }
        Accessible.role: Accessible.Button
        Accessible.name: label
        MouseArea { id: press; anchors.fill: parent; onClicked: below.clicked() }
    }
    component Field: Rectangle {
        id: field
        property alias text: input.text
        property alias input: input
        property string hint
        property bool hidden: false
        property bool capsLock: false
        signal accepted()
        signal step(int direction)
        width: 210; height: 28; radius: 5
        color: "#f7f8f9"
        border { width: input.activeFocus ? 2 : 1; color: input.activeFocus ? "#6fa8f0" : "#5c6067" }
        Text { visible: !input.text; x: 10; anchors.verticalCenter: parent.verticalCenter; text: field.hint; color: "#9a9da2"; font.pixelSize: 14 }
        TextInput {
            id: input
            anchors { fill: parent; leftMargin: 10; rightMargin: 30 }
            verticalAlignment: TextInput.AlignVCenter
            clip: true; enabled: !root.busy
            color: "#1c1c1c"; selectionColor: "#a9cdf8"; selectedTextColor: "#1c1c1c"
            font.pixelSize: 14
            echoMode: field.hidden ? TextInput.Password : TextInput.Normal
            passwordCharacter: "●"
            inputMethodHints: field.hidden ? Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText : Qt.ImhNoAutoUppercase
            activeFocusOnTab: true
            onAccepted: field.accepted()
            Keys.onPressed: event => {
                if (text || (event.key !== Qt.Key_Left && event.key !== Qt.Key_Right)) return;
                field.step(event.key === Qt.Key_Left ? -1 : 1);
                event.accepted = true;
            }
        }
        Text { visible: field.capsLock; anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
            text: "⇪"; font.pixelSize: 16; color: "#6d7177" }
    }
}
