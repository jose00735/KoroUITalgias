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
        onNewData: (source, data) => {
            disconnectSource(source);
            if (source === root.askUsual) root.usual = String(data.stdout).trim().split("\n");
        }
        Component.onCompleted: connectSource(root.askUsual)
    }
    // Which programs "the file manager" and "the browser" on the taskbar are
    readonly property string askUsual: "xdg-mime query default inode/directory; xdg-mime query default x-scheme-handler/https"
    property var usual: []
    property bool open: false
    function run(command) { open = false; shell.connectSource(command); }
    function toggle() { open = !open; }
    // Pinning to the taskbar next to this button
    function taskbar() {
        const all = Plasmoid.containment ? Plasmoid.containment.applets : [];
        for (let i = 0; i < all.length; ++i) if (/icontasks|taskmanager/.test(all[i].pluginName)) return all[i];
        return null;
    }
    function address(app) { return app.startsWith("applications:") || app.startsWith("preferred:") ? app : "applications:" + app; }
    function same(launcher, app) {
        const name = address(app).slice("applications:".length);
        return launcher === address(app) || (launcher === "preferred://filemanager" && usual[0] === name) || (launcher === "preferred://browser" && usual[1] === name);
    }
    function isPinned(app) { const bar = taskbar(); return !!bar && Array.from(bar.configuration.launchers).some(l => same(l, app)); }
    function pin(app, on) {
        const bar = taskbar(); if (!bar) return;
        const rest = Array.from(bar.configuration.launchers).filter(l => !same(l, app));
        bar.configuration.launchers = on ? rest.concat([address(app)]) : rest;
    }
    function settings(page) { run("sh \"${XDG_DATA_HOME:-$HOME/.local/share}/koroui-seven/controlpanel/run.sh\" " + (page || "")); }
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
                // Windows opens the Control Panel from its own place in the menu
                if (favoritesModel.isFavorite("applications:systemsettings.desktop")) favoritesModel.removeFavorite("applications:systemsettings.desktop");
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
            width: 60; height: 60
            clip: true
            Image {
                source: Qt.resolvedUrl("../images/orb.png")
                width: 60; height: 180
                y: root.open || touch.pressed ? -120 : 0
                smooth: true; mipmap: true
            }
            Image {
                source: Qt.resolvedUrl("../images/orb.png")
                width: 60; height: 180
                y: -60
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
