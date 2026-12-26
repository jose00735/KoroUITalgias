// "Shut Down Windows"-like question in a glass window.
// If this file cannot be loaded, Plasma falls back to its own screen.
import QtQuick
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.coreaddons as KCoreAddons
import org.kde.plasma.private.sessions as Sessions

Item {
    id: root

    signal logoutRequested()
    signal haltRequested()
    signal haltUpdateRequested()
    signal suspendRequested(int spdMethod)
    signal rebootRequested()
    signal rebootRequested2(int opt)
    signal rebootUpdateRequested()
    signal cancelRequested()
    signal lockScreenRequested()
    signal cancelSoftwareUpdateRequested()

    readonly property bool all: sdtype === ShutdownType.ShutdownTypeDefault
    readonly property bool restarting: sdtype === ShutdownType.ShutdownTypeReboot
    readonly property bool leaving: sdtype === ShutdownType.ShutdownTypeNone || (all && !maysd)
    readonly property bool updates: softwareUpdatePending && !leaving
    property int remaining: 60
    property bool done: false

    function act(what) {
        if (done) return;
        done = true;
        const install = updates && update.checked;
        if (what === "restart") install ? rebootUpdateRequested() : rebootRequested();
        else if (what === "halt") install ? haltUpdateRequested() : haltRequested();
        else if (what === "logout") logoutRequested();
        else if (what === "sleep") suspendRequested(2);
        else if (what === "hibernate") suspendRequested(4);
        else cancelRequested();
    }
    readonly property string main: leaving ? "logout" : restarting ? "restart" : "halt"

    KCoreAddons.KUser { id: user }
    Sessions.SessionsModel { id: others; includeUnusedSessions: false; includeOwnSession: false }

    Timer {
        id: count
        running: !root.all
        interval: 1000; repeat: true
        onTriggered: if (--root.remaining <= 0) { stop(); root.act(root.main); }
    }
    focus: true
    Component.onCompleted: forceActiveFocus()
    Keys.onEscapePressed: act("cancel")
    Keys.onReturnPressed: act(main)
    Keys.onEnterPressed: act(main)
    HoverHandler { onHoveredChanged: if (hovered && root.Window.window) root.Window.window.requestActivate() }

    Rectangle { anchors.fill: parent; color: "black"; opacity: 0.35 }
    MouseArea { anchors.fill: parent; onClicked: count.running = false } // like a dialog: clicks beside it do nothing, but someone is there

    readonly property bool dark: false
    readonly property color ink: dark ? "#e6e6e6" : "#1e1e1e"

    Item {
        id: dialog
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -parent.height * 0.08
        width: root.all ? 620 : 520; height: body.height + 31
        scale: 0.92; opacity: 0
        NumberAnimation on scale { to: 1; duration: 160; easing.type: Easing.OutCubic }
        NumberAnimation on opacity { to: 1; duration: 120 }

        // Glass frame with a title, white inside
        Kirigami.ShadowedRectangle {
            anchors { fill: parent; margins: -8; topMargin: -30 }
            radius: 7
            color: "#d8bcd6f0"; border { width: 1; color: "#d00a182c" }
            shadow { size: 26; yOffset: 5; color: "#90000000" }
            Rectangle { anchors { fill: parent; margins: 1 } radius: 6; color: "transparent"; border { width: 1; color: "#b0ffffff" } }
            Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top; margins: 2 } height: 13; radius: 5; color: "#48ffffff" }
            Text { x: 10; y: 7; text: root.leaving ? "Log Off" : root.restarting ? "Restart" : "Shut Down"; color: "black"; font.pixelSize: 13 }
        }
        Rectangle { anchors { fill: parent; margins: -1 } color: "white"; border { width: 1; color: "#a014283f" } }
        Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 46; color: "#f0f0f0"; Rectangle { width: parent.width; height: 1; color: "#dfdfdf" } }
        MouseArea { anchors.fill: parent }

        Kirigami.Icon { x: 26; y: 20; width: 48; height: 48; source: "dialog-question" }
        Column {
            id: body
            x: 106; y: 20
            width: parent.width - x - 20
            spacing: 9
            Text {
                width: parent.width; wrapMode: Text.Wrap
                text: root.leaving ? "Are you sure you want to quit all applications and log off now?"
                    : root.restarting ? "Are you sure you want to restart your computer now?"
                    : "Are you sure you want to shut down your computer now?"
                color: "#003399"; font.pixelSize: 16
            }
            Text {
                width: parent.width; wrapMode: Text.Wrap
                visible: !root.all
                text: {
                    const time = root.remaining + (root.remaining === 1 ? " second." : " seconds.");
                    if (!count.running) return root.leaving ? "Open applications are asked to save their work." : "Open applications are asked to save their work first.";
                    if (root.leaving) return "If you do nothing, " + (user.fullName || user.loginName) + " will be logged off automatically in " + time;
                    return "If you do nothing, the computer will " + (root.restarting ? "restart" : "shut down") + " automatically in " + time;
                }
                color: root.ink; font.pixelSize: 12
            }
            Text {
                width: parent.width; wrapMode: Text.Wrap
                visible: others.count > 0 && !root.leaving
                text: others.count === 1 ? "Another user is logged in and could lose unsaved work." : others.count + " other users are logged in and could lose unsaved work."
                color: root.ink; font.pixelSize: 12
            }
            Text {
                width: parent.width; wrapMode: Text.Wrap
                visible: text !== "" && !root.leaving
                text: rebootToFirmwareSetup ? "The next start opens the " + (isUefi ? "UEFI" : "firmware") + " settings." : rebootToBootLoaderMenu ? "The next start opens the boot menu." : rebootToBootLoaderEntry !== "" ? "The next start uses " + rebootToBootLoaderEntry + "." : ""
                color: root.ink; font.pixelSize: 12
            }
            Item {
                id: update
                property bool checked: true
                visible: root.updates
                width: parent.width; height: 20
                Accessible.role: Accessible.CheckBox
                Accessible.name: note.text
                Accessible.checked: checked
                Rectangle {
                    y: 3; width: 14; height: 14; radius: 3
                    border { width: 1; color: root.dark ? "#161617" : "#7d7d7d" }
                    color: update.checked ? "#4a92ee" : root.dark ? "#5a5a5c" : "white"
                    Text { visible: update.checked; anchors.centerIn: parent; text: "✓"; color: "white"; font { pixelSize: 12; bold: true } }
                }
                Text { id: note; x: 22; height: parent.height; verticalAlignment: Text.AlignVCenter; text: "Install the software updates first"; color: root.ink; font.pixelSize: 12 }
                MouseArea { anchors.fill: parent; onClicked: update.checked = !update.checked }
            }
            Item {
                width: parent.width; height: 48
                Row {
                    anchors { left: parent.left; bottom: parent.bottom }
                    spacing: 8
                    visible: root.all
                    Push { text: "Restart"; visible: maysd; onClicked: root.act("restart") }
                    Push { text: "Sleep"; visible: spdMethods.SuspendState; onClicked: root.act("sleep") }
                    Push { text: "Log Off"; visible: canLogout && maysd; onClicked: root.act("logout") }
                }
                Row {
                    anchors { right: parent.right; bottom: parent.bottom }
                    spacing: 8
                    Push { text: "Cancel"; onClicked: root.act("cancel") }
                    Push { blue: true; text: root.leaving ? "Log Off" : root.restarting ? "Restart" : "Shut Down"; onClicked: root.act(root.main) }
                }
            }
        }
    }

    component Push: Rectangle {
        id: push
        property alias text: label.text
        property bool blue: false
        signal clicked()
        readonly property bool hot: area.containsMouse
        width: Math.max(78, label.implicitWidth + 24); height: 24; radius: 3
        border { width: 1; color: area.pressed ? "#2c628b" : hot || blue || activeFocus ? "#3c7fb1" : "#707070" }
        gradient: Gradient {
            GradientStop { position: 0; color: push.hot ? "#eaf6fd" : "#f2f2f2" } GradientStop { position: .49; color: push.hot ? "#d9f0fc" : "#ebebeb" }
            GradientStop { position: .5; color: push.hot ? "#bee6fd" : "#dddddd" } GradientStop { position: 1; color: push.hot ? "#a7d9f5" : "#cfcfcf" }
        }
        Rectangle { anchors { fill: parent; margins: 1 } radius: 2; color: area.pressed ? "#302c628b" : "transparent"; border { width: 1; color: push.blue || push.activeFocus ? "#48d8fb" : "#d0ffffff" } }
        Text { id: label; anchors.centerIn: parent; color: "black"; font.pixelSize: 12 }
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: text
        Accessible.onPressAction: clicked()
        Keys.onSpacePressed: clicked()
        Keys.onReturnPressed: clicked()
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: push.clicked() }
    }
}
