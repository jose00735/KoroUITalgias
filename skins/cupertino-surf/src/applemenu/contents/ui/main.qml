import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.coreaddons as KCoreAddons
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.private.sessions as Sessions

PlasmoidItem {
    id: root
    preferredRepresentation: compactRepresentation
    toolTipMainText: ""
    toolTipSubText: ""

    function run(command) { shell.connectSource(command); }
    P5Support.DataSource {
        id: shell
        engine: "executable"
        onNewData: (source, data) => disconnectSource(source)
    }
    Sessions.SessionManagement { id: session }
    KCoreAddons.KUser { id: user }

    compactRepresentation: Item {
        id: button
        Layout.minimumWidth: 40
        Layout.preferredWidth: 40
        Rectangle {
            anchors.fill: parent
            visible: menu.status === PlasmaExtras.Menu.Open
            gradient: Gradient {
                GradientStop { position: 0; color: "#6483f8" }
                GradientStop { position: 1; color: "#254df0" }
            }
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: Math.min(parent.height - 4, 22)
            height: width
            source: "start-here-cupertino"
        }
        MouseArea {
            anchors.fill: parent
            onPressed: menu.status === PlasmaExtras.Menu.Open ? menu.close() : menu.openRelative()
        }
        Connections {
            target: Plasmoid
            function onActivated() { menu.openRelative(); }
        }
        PlasmaExtras.Menu {
            id: menu
            visualParent: button
            placement: PlasmaExtras.Menu.BottomPosedLeftAlignedPopup
            PlasmaExtras.MenuItem { text: "About This Computer"; onClicked: root.run("kcmshell6 kcm_about-distro") }
            PlasmaExtras.MenuItem { text: "Software Update…"; onClicked: root.run("plasma-discover --mode update") }
            PlasmaExtras.MenuItem { text: "App Store…"; onClicked: root.run("plasma-discover") }
            PlasmaExtras.MenuItem { separator: true }
            PlasmaExtras.MenuItem { text: "System Preferences…"; onClicked: root.run("gtk-launch org.cupertinosurf.preferences || systemsettings") }
            PlasmaExtras.MenuItem {
                text: Kirigami.Theme.backgroundColor.hslLightness < 0.5 ? "Use Light Appearance" : "Use Dark Appearance"
                onClicked: root.run("\"${XDG_DATA_HOME:-$HOME/.local/share}/cupertino-surf/mode.sh\" toggle")
            }
            PlasmaExtras.MenuItem { separator: true }
            PlasmaExtras.MenuItem { text: "Force Quit…"; onClicked: root.run("plasma-systemmonitor --page-name applications") }
            PlasmaExtras.MenuItem { separator: true }
            PlasmaExtras.MenuItem { text: "Sleep"; enabled: session.canSuspend; onClicked: session.suspend() }
            PlasmaExtras.MenuItem { text: "Restart…"; enabled: session.canReboot; onClicked: session.requestReboot() }
            PlasmaExtras.MenuItem { text: "Shut Down…"; enabled: session.canShutdown; onClicked: session.requestShutdown() }
            PlasmaExtras.MenuItem { separator: true }
            PlasmaExtras.MenuItem { text: "Lock Screen"; enabled: session.canLock; onClicked: session.lock() }
            PlasmaExtras.MenuItem { text: "Log Out " + (user.fullName || user.loginName) + "…"; enabled: session.canLogout; onClicked: session.requestLogout() }
        }
    }
    fullRepresentation: Item { }
}
