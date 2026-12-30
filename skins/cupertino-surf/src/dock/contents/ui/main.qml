// The dock. At rest it is drawn inside the panel. While the pointer is over it, a transparent
// window above the panel takes over, because a panel cannot draw outside its own height.
import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtCore
import Qt.labs.folderlistmodel
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as P5Support
import org.kde.taskmanager as TaskManager
import org.kde.layershell as LayerShell

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    toolTipMainText: ""
    toolTipSubText: ""

    readonly property alias tasks: tasksModel
    readonly property alias minis: miniModel
    property bool trashFull: false
    property var downloads: []          // the newest files, newest first: { url, name, type }
    readonly property bool magnify: Plasmoid.configuration.magnify
    readonly property real factor: magnify ? Math.max(1, Math.min(3, Plasmoid.configuration.magnification)) : 1
    // The panel pads its widgets; the shelf uses the whole panel
    readonly property real panelHeight: Window.window && Window.window.height > 0 ? Window.window.height : height
    readonly property int base: Math.round(Math.max(24, panelHeight * 0.75))
    property bool menuOpen: false
    property bool overlayShown: false   // the overlay has drawn itself, so the panel copy can go

    Layout.minimumWidth: rest.restWidth
    Layout.preferredWidth: rest.restWidth
    Layout.maximumWidth: rest.restWidth

    // This widget draws the shelf itself, so that it can grow with the icons
    Binding {
        target: Plasmoid.containment
        property: "backgroundHints"
        value: PlasmaCore.Types.NoBackground
        when: Plasmoid.containment && Plasmoid.containment.applets.length === 1
    }
    // Keeps an automatically hidden panel in place while the overlay is in use
    Plasmoid.status: overlay.visible || pad.visible || fan.visible ? PlasmaCore.Types.RequiresAttentionStatus : PlasmaCore.Types.ActiveStatus

    function kept(app) { return tasksModel.launcherPosition(app) !== -1; }
    function keep(app, on, place) {
        if (!on) { tasksModel.requestRemoveLauncher(app); return; }
        if (!kept(app)) tasksModel.requestAddLauncher(app);
        for (let i = 0; place >= 0 && i < tasksModel.count; ++i) {
            const at = tasksModel.makeModelIndex(i);
            if (tasksModel.data(at, roles.IsLauncher) && tasksModel.data(at, roles.LauncherUrlWithoutIcon).toString() === tasksModel.launcherList[tasksModel.launcherPosition(app)]) { tasksModel.move(i, Math.min(place, tasksModel.count - 1)); tasksModel.syncLaunchers(); break; }
        }
    }
    function run(command) { shell.connectSource(command); }
    function quote(url) { return "'" + String(url).replace(/'/g, "%27") + "'"; }
    P5Support.DataSource {
        id: shell
        engine: "executable"
        onNewData: (source, data) => disconnectSource(source)
    }
    // The picture behind the frosted shelf; looked up again whenever the pointer comes to the dock
    property string wallpaper: ""
    P5Support.DataSource {
        id: picture
        engine: "executable"
        readonly property string command: "sh -c 'q=$(command -v qdbus6 || echo /usr/lib/qt6/bin/qdbus); p=$($q org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.wallpaper 0 | sed -n \"s/^Image: //p\"); p=${p#file://}; [ ! -d \"$p\" ] || p=$(ls -S \"$p\"/contents/images/* 2>/dev/null | head -1); [ ! -f \"$p\" ] || printf %s \"$p\"'"
        function look() { if (connectedSources.length === 0) connectSource(command); }
        Component.onCompleted: first.start()
        onNewData: (source, data) => { disconnectSource(source); root.wallpaper = data.stdout ? "file://" + encodeURI(decodeURI(data.stdout)) : ""; }
    }
    Timer { id: first; interval: 1500; onTriggered: picture.look() }
    // KDE notes in trashrc whether anything is in the Trash of any disk, so other disks count too
    FolderListModel {
        id: trashNote
        folder: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation)
        nameFilters: ["trashrc"]; showDirs: false
        onDataChanged: trash.look()
        onModelReset: trash.look()
        onCountChanged: trash.look()
    }
    FolderListModel {
        folder: StandardPaths.writableLocation(StandardPaths.GenericDataLocation) + "/Trash/files"
        showDirs: true; showHidden: true; showDotAndDotDot: false
        onCountChanged: trash.look()
    }
    P5Support.DataSource {
        id: trash
        engine: "executable"
        readonly property string command: "kreadconfig6 --file trashrc --group Status --key Empty --default true"
        function look() { again.restart(); }
        onNewData: (source, data) => { disconnectSource(source); root.trashFull = data.stdout.trim() === "false"; }
    }
    Timer { id: again; interval: 250; running: true; onTriggered: if (trash.connectedSources.length === 0) trash.connectSource(trash.command) }
    // The Downloads stack
    readonly property string downloadsPath: decodeURIComponent(String(StandardPaths.writableLocation(StandardPaths.DownloadLocation)).replace("file://", ""))
    FolderListModel {
        folder: StandardPaths.writableLocation(StandardPaths.DownloadLocation)
        showDirs: true
        sortField: FolderListModel.Time
        onCountChanged: later.restart()
        onDataChanged: later.restart()
        onModelReset: later.restart()
    }
    Timer { id: later; interval: 400; onTriggered: files.look() }
    P5Support.DataSource {
        id: files
        engine: "executable"
        readonly property string command: "LC_ALL=C gio list -u -a standard::content-type,time::modified '" + root.downloadsPath.replace(/'/g, "'\\''") + "'"
        function look() { if (connectedSources.length === 0) connectSource(command); }
        onNewData: (source, data) => {
            disconnectSource(source);
            const found = [];
            for (const line of data.stdout.split("\n")) {
                const url = line.split("\t")[0];
                // What a browser is still loading is not there yet
                if (!url.startsWith("file:") || /\.(part|crdownload|download|tmp)$/i.test(url)) continue;
                found.push({ url: url, name: decodeURIComponent(url.slice(url.lastIndexOf("/") + 1)),
                             type: (/standard::content-type=(\S+)/.exec(line) ?? ["", ""])[1], time: Number((/time::modified=(\d+)/.exec(line) ?? [0, 0])[1]) });
            }
            root.downloads = found.sort((a, b) => b.time - a.time).slice(0, 9);
        }
    }
    TaskManager.ActivityInfo { id: activityInfo }
    TaskManager.VirtualDesktopInfo { id: desktopInfo }
    TaskManager.TasksModel {
        id: tasksModel
        activity: activityInfo.currentActivity
        virtualDesktop: desktopInfo.currentDesktop
        filterByActivity: true
        sortMode: TaskManager.TasksModel.SortManual
        groupMode: TaskManager.TasksModel.GroupApplications
        launchInPlace: true
        separateLaunchers: true
        hideActivatedLaunchers: true
        Component.onCompleted: launcherList = Plasmoid.configuration.launchers
        onLauncherListChanged: Plasmoid.configuration.launchers = launcherList
    }
    // Minimized windows, shown one by one next to the Trash
    TaskManager.TasksModel {
        id: miniModel
        activity: activityInfo.currentActivity
        virtualDesktop: desktopInfo.currentDesktop
        filterByActivity: true
        filterNotMinimized: true
        sortMode: TaskManager.TasksModel.SortDisabled
        groupMode: TaskManager.TasksModel.GroupDisabled
        onCountChanged: { settle.restart(); Qt.callLater(publish.tell, true); }
    }
    readonly property var roles: TaskManager.AbstractTasksModel

    // One window: show it. Several: go through them one by one.
    function activate(row) {
        const index = tasksModel.makeModelIndex(row);
        const count = tasksModel.data(index, roles.ChildCount) || 0;
        if (tasksModel.data(index, roles.IsGroupParent) && count > 0) {
            let next = 0;
            for (let i = 0; i < count; ++i) {
                if (tasksModel.data(tasksModel.makeModelIndex(row, i), roles.IsActive)) next = (i + 1) % count;
            }
            tasksModel.requestActivate(tasksModel.makeModelIndex(row, next));
        } else if (tasksModel.data(index, roles.IsActive)) {
            return;
        } else {
            tasksModel.requestActivate(index);
        }
    }

    Dock {
        id: rest
        width: root.width; height: root.panelHeight
        y: Math.round((root.height - height) / 2)
        dock: root
        opacity: root.overlayShown ? 0 : 1
        progress: 0
        HoverHandler {
            id: restHover
            onHoveredChanged: if (hovered && !pad.visible && !fan.visible) { picture.look(); files.look(); trash.look(); overlay.visible = true; safety.restart(); }
        }
        // Files dragged onto an app or the Trash
        DropArea {
            anchors.fill: parent
            onDropped: drop => {
                const slot = rest.slotAt(drop.x);
                if (!drop.hasUrls) return;
                // A program dropped between the icons stays in the Dock
                if (slot !== rest.trashSlot && drop.urls.every(u => /\.desktop$/.test(String(u)))) {
                    for (const u of drop.urls) root.keep(u, true, slot - 1);
                    drop.accept(Qt.CopyAction);
                    return;
                }
                if (slot === rest.trashSlot) {
                    root.run("kioclient move " + drop.urls.map(root.quote).join(" ") + " trash:/");
                    drop.accept(Qt.MoveAction);
                } else if (slot > 0 && slot <= tasksModel.count) {
                    tasksModel.requestOpenUrls(tasksModel.makeModelIndex(slot - 1), drop.urls);
                    drop.accept(Qt.CopyAction);
                }
            }
        }
    }
    // Tells KWin where each window goes when it is minimized: to its own tile next to the Trash, also while there is no tile yet.
    // So it comes back from where it went. The tiles stand in the order of this list, which has all windows
    TaskManager.TasksModel {
        id: allModel
        activity: activityInfo.currentActivity
        virtualDesktop: desktopInfo.currentDesktop
        filterByActivity: true
        sortMode: TaskManager.TasksModel.SortDisabled
        groupMode: TaskManager.TasksModel.GroupDisabled
        onCountChanged: publish.restart()
    }
    Item { id: spot; parent: rest; width: root.base; height: root.base } // Plasma takes the place from an item, not from the numbers it is given
    Timer {
        id: publish
        interval: 300
        running: true
        property var small: ({})   // the windows that were minimized
        onTriggered: if (!settle.running) tell(false)
        function tell(moving) {
            const now = {};
            let before = 0;
            for (let i = 0; i < allModel.count; ++i) {
                const at = allModel.makeModelIndex(i);
                if (!allModel.data(at, roles.IsWindow)) continue;
                const u = rest.restCenter(rest.stackSlot + 1 + before);
                const id = String(allModel.data(at, roles.WinIdList)), minimized = allModel.data(at, roles.IsMinimized);
                // Its tile is gone and the Dock became narrower: it still comes from where the tile was
                const back = moving && !minimized && small[id];
                if (minimized || back) now[id] = true;
                spot.x = Math.round(u - spot.width / 2 - (back ? rest.cell / 2 : 0));
                spot.y = Math.round(rest.height - spot.height - rest.height * 0.13);
                allModel.requestPublishDelegateGeometry(at, Qt.rect(0, 0, 0, 0), spot);
                if (minimized) ++before;
            }
            small = now;
        }
    }
    // Not while a window is on its way: the place it goes to or comes from must not move
    Timer { id: settle; interval: 1500; onTriggered: publish.restart() }
    Connections {
        target: allModel
        function onDataChanged() { if (!publish.running) publish.start(); }
    }
    onWidthChanged: publish.restart()

    Timer { id: safety; interval: 500; onTriggered: if (!big.inside && !root.menuOpen) overlay.leave() }
    Window {
        id: overlay
        transientParent: null
        flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus
        color: "transparent"
        screen: Application.screens.find(s => s.name === root.Screen.name) || Application.screens[0]
        width: rest.restWidth + 2 * big.maxShift + 20
        height: root.base * root.factor + 64
        LayerShell.Window.scope: "dock"
        LayerShell.Window.layer: LayerShell.Window.LayerTop
        LayerShell.Window.anchors: LayerShell.Window.AnchorBottom
        LayerShell.Window.exclusionZone: -1
        LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
        LayerShell.Window.activateOnShow: false
        function leave() { big.progress = 0; closeTimer.restart(); }
        onVisibleChanged: if (!visible) { root.overlayShown = false; big.progress = 0; }
        onFrameSwapped: if (visible && !root.overlayShown) { root.overlayShown = true; if (big.inside) big.progress = 1; }

        Item { id: menuAnchor; width: 1; height: 1 }
        Timer { id: closeTimer; interval: 170; onTriggered: if (!big.inside && !root.menuOpen) overlay.visible = false }
        Dock {
            id: big
            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
            width: rest.restWidth
            height: root.panelHeight
            dock: root
            live: true
            Behavior on progress { NumberAnimation { duration: 130; easing.type: Easing.OutQuad } }
            onInsideChanged: {
                if (inside) { closeTimer.stop(); if (root.overlayShown) progress = 1; }
                else if (!root.menuOpen) overlay.leave();
            }
            onLaunchpad: { overlay.visible = false; pad.toggle(); }
            onStack: { const at = stackCenter(); overlay.visible = false; fan.toggle(at); }
            onMenuRequested: (slot, item) => menu.show(slot, item)
        }
    }
    onMenuOpenChanged: if (!menuOpen && !big.inside) overlay.leave()

    PlasmaExtras.Menu {
        id: menu
        property int slot: 0
        property var task: null
        readonly property int row: slot - 1
        readonly property bool isTask: slot > 0 && slot <= tasksModel.count
        readonly property bool isMini: slot > rest.stackSlot && slot < rest.trashSlot
        readonly property int miniRow: slot - rest.stackSlot - 1
        readonly property bool isStack: slot === rest.stackSlot
        readonly property bool isTrash: slot === rest.trashSlot
        readonly property bool isDivider: slot < 0
        readonly property bool pinned: isTask && task !== null && tasksModel.launcherPosition(task.LauncherUrlWithoutIcon) !== -1
        readonly property bool open: isTask && task !== null && !task.IsLauncher && !task.IsStartup
        placement: PlasmaExtras.Menu.TopPosedLeftAlignedPopup
        onStatusChanged: root.menuOpen = status === PlasmaExtras.Menu.Open
        function show(slot, item) {
            menu.slot = slot;
            menu.task = item && item.model ? item.model : null;
            const at = item.mapToItem(overlay.contentItem, 0, 0);
            menuAnchor.x = at.x; menuAnchor.y = at.y - 12;
            menu.visualParent = menuAnchor;
            menu.openRelative();
        }
        PlasmaExtras.MenuItem { visible: menu.slot === 0 || (menu.isTask && !menu.open) || menu.isTrash || menu.isStack; text: "Open"
            onClicked: menu.isTrash ? root.run("kioclient exec trash:/") : menu.isStack ? root.openDownloads() : menu.slot === 0 ? pad.toggle() : root.activate(menu.row) }
        PlasmaExtras.MenuItem { visible: menu.open && menu.task.CanLaunchNewInstance; text: "New Window"
            onClicked: tasksModel.requestNewInstance(tasksModel.makeModelIndex(menu.row)) }
        PlasmaExtras.MenuItem { visible: menu.open; text: menu.open && menu.task.IsMinimized ? "Show" : "Hide"
            onClicked: tasksModel.requestToggleMinimized(tasksModel.makeModelIndex(menu.row)) }
        PlasmaExtras.MenuItem { visible: menu.isTask; text: menu.pinned ? "Remove from Dock" : "Keep in Dock"
            onClicked: menu.pinned ? tasksModel.requestRemoveLauncher(menu.task.LauncherUrlWithoutIcon) : tasksModel.requestAddLauncher(menu.task.LauncherUrl) }
        PlasmaExtras.MenuItem { visible: menu.open; separator: true }
        PlasmaExtras.MenuItem { visible: menu.open; text: "Quit"
            onClicked: tasksModel.requestClose(tasksModel.makeModelIndex(menu.row)) }
        PlasmaExtras.MenuItem { visible: menu.isTrash; enabled: root.trashFull; text: "Empty Trash…"; onClicked: confirm.show() }
        PlasmaExtras.MenuItem { visible: menu.isMini; text: "Open"; onClicked: miniModel.requestActivate(miniModel.makeModelIndex(menu.miniRow)) }
        PlasmaExtras.MenuItem { visible: menu.isMini; text: "Close"; onClicked: miniModel.requestClose(miniModel.makeModelIndex(menu.miniRow)) }
        PlasmaExtras.MenuItem { visible: menu.isDivider; text: root.magnify ? "Turn Magnification Off" : "Turn Magnification On"
            onClicked: Plasmoid.configuration.magnify = !root.magnify }
    }

    function openDownloads() { Qt.openUrlExternally(StandardPaths.writableLocation(StandardPaths.DownloadLocation)); }
    Fan { id: fan; dock: root; visualParent: root }
    Launchpad { id: pad; visualParent: root; dock: root }
    // The Meta key: Plasma activates the widget that provides "launchermenu" in metadata.json
    Connections {
        target: Plasmoid
        function onActivated() { overlay.visible = false; pad.toggle(); }
    }

    Window {
        id: confirm
        title: "Trash"
        width: 430; height: 130
        minimumWidth: width; maximumWidth: width; minimumHeight: height; maximumHeight: height
        color: "#ececec"
        Text {
            x: 24; y: 20; width: parent.width - 48; wrapMode: Text.WordWrap; color: "#222"; font.pixelSize: 13
            text: "<b>Are you sure you want to permanently erase the items in the Trash?</b><br><br>You can’t undo this action."
        }
        Row {
            anchors { right: parent.right; bottom: parent.bottom; margins: 16 }
            spacing: 10
            QQC2.Button { text: "Cancel"; focus: true; onClicked: confirm.close() }
            QQC2.Button { text: "Empty Trash"; onClicked: { root.run("ktrash6 --empty"); confirm.close(); } }
        }
    }
}
