// "Are you sure you want to shut down your computer now?" as a small dialog with a blue default button.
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

    Rectangle { anchors.fill: parent; color: "black"; opacity: 0.28 }
    MouseArea { anchors.fill: parent; onClicked: count.running = false } // like a dialog: clicks beside it do nothing, but someone is there

    readonly property bool dark: Kirigami.Theme.backgroundColor.hslLightness < 0.5
    readonly property color ink: dark ? "#e6e6e6" : "#1e1e1e"

    Item {
        id: dialog
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -parent.height * 0.08
        width: 520; height: body.height + 40
        scale: 0.92; opacity: 0
        NumberAnimation on scale { to: 1; duration: 160; easing.type: Easing.OutCubic }
        NumberAnimation on opacity { to: 1; duration: 120 }

        Kirigami.ShadowedRectangle {
            anchors.fill: parent
            radius: 6
            color: root.dark ? "#2d2d2f" : "#ececec"
            border { width: 1; color: root.dark ? "#5a5a5c" : "#9a9a9a" }
            shadow { size: 44; yOffset: 14; color: "#a0000000" }
        }
        MouseArea { anchors.fill: parent }

        Image {
            x: 24; y: 22
            width: 64; height: 64
            sourceSize: Qt.size(64 * Screen.devicePixelRatio, 64 * Screen.devicePixelRatio)
            source: Qt.resolvedUrl(root.main + ".svg")
        }
        Column {
            id: body
            x: 106; y: 20
            width: parent.width - x - 20
            spacing: 9
            Text {
                width: parent.width; wrapMode: Text.Wrap
                text: root.leaving ? "Are you sure you want to quit all applications and log out now?"
                    : root.restarting ? "Are you sure you want to restart your computer now?"
                    : "Are you sure you want to shut down your computer now?"
                color: root.ink; font { pixelSize: 14; bold: true }
            }
            Text {
                width: parent.width; wrapMode: Text.Wrap
                visible: !root.all
                text: {
                    const time = root.remaining + (root.remaining === 1 ? " second." : " seconds.");
                    if (!count.running) return root.leaving ? "Open applications are asked to save their work." : "Open applications are asked to save their work first.";
                    if (root.leaving) return "If you do nothing, " + (user.fullName || user.loginName) + " will be logged out automatically in " + time;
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
                width: parent.width; height: 32
                Row {
                    anchors { left: parent.left; bottom: parent.bottom }
                    spacing: 8
                    visible: root.all
                    Push { text: "Restart"; visible: maysd; onClicked: root.act("restart") }
                    Push { text: "Sleep"; visible: spdMethods.SuspendState; onClicked: root.act("sleep") }
                    Push { text: "Log Out"; visible: canLogout && maysd; onClicked: root.act("logout") }
                }
                Row {
                    anchors { right: parent.right; bottom: parent.bottom }
                    spacing: 8
                    Push { text: "Cancel"; onClicked: root.act("cancel") }
                    Push { blue: true; text: root.leaving ? "Log Out" : root.restarting ? "Restart" : "Shut Down"; onClicked: root.act(root.main) }
                }
            }
        }
    }

    component Push: Rectangle {
        id: push
        property alias text: label.text
        property bool blue: false
        signal clicked()
        width: Math.max(68, label.implicitWidth + 22); height: 22; radius: 4
        border { width: activeFocus ? 2 : 1; color: activeFocus ? "#6aa5ee" : blue ? (root.dark ? "#16325c" : "#4f6a94") : root.dark ? "#161617" : "#8c8c8c" }
        gradient: Gradient {
            GradientStop { position: 0; color: push.blue ? (root.dark ? "#4d8fe8" : "#cfe5fc") : root.dark ? "#707072" : "#ffffff" }
            GradientStop { position: 0.5; color: push.blue ? (root.dark ? "#2f6fd0" : "#86c3fa") : root.dark ? "#5c5c5e" : "#f0f0f0" }
            GradientStop { position: 1; color: push.blue ? (root.dark ? "#2a62bc" : "#c4eeff") : root.dark ? "#555557" : "#e8e8e8" }
        }
        Rectangle { anchors.fill: parent; radius: parent.radius; color: "black"; opacity: area.pressed ? 0.18 : 0 }
        Text { id: label; anchors.centerIn: parent; color: root.dark ? "#f2f2f2" : "#1a1a1a"; font.pixelSize: 13 }
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: text
        Accessible.onPressAction: clicked()
        Keys.onSpacePressed: clicked()
        Keys.onReturnPressed: clicked()
        MouseArea { id: area; anchors.fill: parent; onClicked: push.clicked() }
    }
}
