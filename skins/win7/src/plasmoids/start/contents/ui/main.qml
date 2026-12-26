// The Start button and the Start menu. Opens with a click or the Meta key.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.private.kicker as Kicker
import org.kde.plasma.private.sessions as Sessions
import org.kde.coreaddons as KCoreAddons

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    toolTipMainText: ""
    toolTipSubText: ""

    P5Support.DataSource {
        id: shell
        engine: "executable"
        onNewData: (source, data) => disconnectSource(source)
    }
    property bool open: false
    function run(command) { open = false; shell.connectSource(command); }
    function toggle() { open = !open; }
    Sessions.SessionManagement { id: sessions }
    KCoreAddons.KUser { id: person }

    readonly property Kicker.RootModel apps: Kicker.RootModel {
        autoPopulate: false
        appletInterface: root
        flat: true
        sorted: true
        showSeparators: false
        showTopLevelItems: false
        showAllApps: false
        showRecentApps: false
        showRecentDocs: false
        showRecentFolders: false
        showPowerSession: false
        Component.onCompleted: {
            favoritesModel.initForClient("org.koroui.seven.start.favorites.instance-" + Plasmoid.id);
            if (!Plasmoid.configuration.pinned) {
                Plasmoid.configuration.pinned = true;
                if (favoritesModel.count === 0) for (const app of ["org.kde.dolphin.desktop", "firefox.desktop", "org.kde.konsole.desktop", "org.kde.gwenview.desktop", "vlc.desktop"]) favoritesModel.addFavorite("applications:" + app);
            }
            refresh();
        }
    }
    readonly property Kicker.RecentUsageModel recent: Kicker.RecentUsageModel {
        ordering: 1
        shownItems: Kicker.RecentUsageModel.OnlyApps
    }
    readonly property Kicker.RunnerModel search: Kicker.RunnerModel {
        appletInterface: root
        favoritesModel: root.apps.favoritesModel
        mergeResults: true
    }
    Connections {
        target: Plasmoid
        function onActivated() { root.toggle(); }
    }

    fullRepresentation: Item {
        id: button
        Layout.minimumWidth: 54
        Layout.preferredWidth: 54
        Layout.maximumWidth: 54
        clip: false
        // Three pictures above each other: resting, under the pointer, pressed
        Item {
            anchors.centerIn: parent
            width: 50; height: 50
            clip: true
            Image {
                source: Qt.resolvedUrl("../images/orb.png")
                width: 50; height: 150
                y: root.open || touch.pressed ? -100 : 0
                smooth: true; mipmap: true
            }
            Image {
                source: Qt.resolvedUrl("../images/orb.png")
                width: 50; height: 150
                y: -50
                smooth: true; mipmap: true
                opacity: touch.containsMouse && !root.open && !touch.pressed ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 180 } }
            }
        }
        MouseArea {
            id: touch
            property double closed: 0
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            // A click outside has already closed the menu when it lands on the button
            onPressed: if (Date.now() - menu.closedAt > 250) root.toggle()
        }
        Accessible.role: Accessible.Button
        Accessible.name: "Start"
        Accessible.onPressAction: root.toggle()

        PlasmaCore.Dialog {
            id: menu
            property double closedAt: 0
            visualParent: button
            location: Plasmoid.location
            flags: Qt.WindowStaysOnTopHint
            hideOnWindowDeactivate: true
            backgroundHints: PlasmaCore.Dialog.SolidBackground
            visible: root.open
            onVisibleChanged: {
                if (visible) { panel.open(); requestActivate(); } else { closedAt = Date.now(); root.open = false; }
                Plasmoid.status = visible ? PlasmaCore.Types.RequiresAttentionStatus : PlasmaCore.Types.PassiveStatus;
            }
            mainItem: StartPanel {
                id: panel
                plasmoid: root
                session: sessions
                user: person
                onDone: root.open = false
            }
        }
    }
}
