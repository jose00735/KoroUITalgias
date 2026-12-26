// Launchpad: every app in pages of a plain grid, with folders and a search field.
// Drop an app on another to make a folder, drag it out of the folder to put it back.
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.private.kicker as Kicker

Kicker.DashboardWindow {
    id: pad
    required property var dock
    readonly property int columns: 7
    readonly property int rows: 5
    readonly property int perPage: columns * rows
    property var apps: null
    property var names: []             // app name per row of the app list
    property var folders: []           // [{ name, apps: [app names] }]
    property var cells: []             // what the grid shows: { row } or { folder, name, rows }
    property int openFolder: -1
    readonly property var openCell: openFolder < 0 ? null : cells.find(c => c.folder === openFolder) || null
    property int page: 0
    property int current: -1
    readonly property int pages: Math.max(1, Math.ceil(cells.length / perPage))
    // Tools that stay out of the "Other" folder that is made the first time
    readonly property var mainApps: /^(dolphin|konsole|alacritty|kitty|kate|kwrite|discover|system preferences|system monitor|ark|kcalc|spectacle|okular|gwenview)$/i

    backgroundColor: "transparent"
    keyEventProxy: search

    readonly property Kicker.RootModel rootModel: Kicker.RootModel {
        autoPopulate: false
        appletInterface: pad.dock
        appNameFormat: 0
        flat: true
        sorted: true
        showSeparators: false
        showTopLevelItems: false
        showAllApps: true
        showAllAppsCategorized: false
        showRecentApps: false
        showRecentDocs: false
        showRecentFolders: false
        showPowerSession: false
        onRefreshed: pad.load()
    }
    Component.onCompleted: rootModel.refresh()

    // Right click: keep in the Dock
    readonly property int idRole: Qt.UserRole + 3    // FavoriteIdRole of Kicker
    readonly property PlasmaExtras.Menu choice: PlasmaExtras.Menu {
        id: choice
        property string app: ""
        property bool there: false
        placement: PlasmaExtras.Menu.BottomPosedLeftAlignedPopup
        function show(row, item) {
            const id = String(pad.apps.data(pad.apps.index(row, 0), pad.idRole) || "");
            if (!/\.desktop$/.test(id)) return;
            app = id.startsWith("applications:") ? id : "applications:" + id;
            there = pad.dock.kept(app); visualParent = item; openRelative();
        }
        PlasmaExtras.MenuItem { text: choice.there ? "Remove from Dock" : "Keep in Dock"; onClicked: pad.dock.keep(choice.app, !choice.there, -1) }
    }

    function nameAt(model, i) { return String(model.data(model.index(i, 0), Qt.DisplayRole) || ""); }
    function load() {
        let best = null;
        for (let i = 0; i < rootModel.count; ++i) {
            const m = rootModel.modelForRow(i);
            if (m && (!best || m.count > best.count)) best = m;
        }
        apps = best;
        const list = [];
        for (let i = 0; best && i < best.count; ++i) list.push(nameAt(best, i));
        names = list;
        let saved = null;
        try { saved = JSON.parse(Plasmoid.configuration.folders); } catch (e) { }
        if (Array.isArray(saved)) folders = saved;
        else if (list.length) {
            const other = [];
            for (let i = 0; i < rootModel.count; ++i) {
                const m = rootModel.modelForRow(i), icon = String(rootModel.data(rootModel.index(i, 0), Qt.DecorationRole));
                if (!m || m === best || !/applications-(development|system|utilities|other)/.test(icon)) continue;
                for (let j = 0; j < m.count; ++j) { const n = nameAt(m, j); if (n && !mainApps.test(n) && !other.includes(n)) other.push(n); }
            }
            // Command line helpers that sort themselves under other categories
            list.forEach(n => { if (/^(qt v4l2|xdvi|avahi|bssh|bvnc)/i.test(n) && !other.includes(n)) other.push(n); });
            folders = other.length > 1 ? [{ name: "Other", apps: other }] : [];
        }
        filter();
    }
    function save() { Plasmoid.configuration.folders = JSON.stringify(folders); }
    function change(list) { folders = list.filter(f => f.apps.length > 0); save(); arrange(); if (!openCell) openFolder = -1; }
    function arrange() {
        const wanted = search.text.trim().toLowerCase(), found = [], taken = {};
        if (!wanted) {
            folders.forEach((f, i) => {
                const rows = [];
                f.apps.forEach(n => { const r = names.indexOf(n); if (r >= 0) { rows.push(r); taken[n] = true; } });
                if (rows.length) found.push({ folder: i, name: f.name, rows: rows });
            });
        }
        names.forEach((n, i) => { if (n && !taken[n] && (!wanted || n.toLowerCase().includes(wanted))) found.push({ folder: -1, name: n, row: i, rows: [i] }); });
        if (!wanted) found.sort((a, b) => a.name.localeCompare(b.name));
        cells = found;
    }
    function filter() {
        openFolder = -1;
        arrange();
        page = 0;
        current = search.text.trim() && cells.length ? 0 : -1;
    }
    function use(cell) {
        if (!cell) return;
        if (cell.folder >= 0) { openFolder = cell.folder; return; }
        launchRow(cell.row);
    }
    function launchRow(row) { toggle(); apps.trigger(row, "", null); }
    // An app dropped on another cell
    function join(app, target) {
        const list = folders.map(f => ({ name: f.name, apps: f.apps.filter(n => n !== app) }));
        if (target.folder >= 0) list[target.folder].apps.push(app);
        else list.push({ name: "New Folder", apps: [target.name, app] });
        change(list);
    }
    function takeOut(app) { change(folders.map(f => ({ name: f.name, apps: f.apps.filter(n => n !== app) }))); }
    function rename(index, name) { if (name.trim()) change(folders.map((f, i) => ({ name: i === index ? name.trim() : f.name, apps: f.apps }))); }

    function go(step) { page = Math.max(0, Math.min(pages - 1, page + step)); }
    function select(step) {
        current = Math.max(0, Math.min(cells.length - 1, current < 0 ? page * perPage : current + step));
        page = Math.floor(current / perPage);
    }
    onVisibleChanged: { search.clear(); filter(); if (visible) { search.forceActiveFocus(); appear.restart(); } }
    onActiveChanged: if (!active && visible) toggle()
    onKeyEscapePressed: openFolder >= 0 ? openFolder = -1 : search.text ? search.clear() : toggle()

    // One app icon with its name; used in the grid and inside folders
    component App: Item {
        id: app
        property int row: -1
        property int size: 64
        property alias picture: icon
        readonly property var at: pad.apps && row >= 0 ? pad.apps.index(row, 0) : null
        Kirigami.Icon {
            id: icon
            anchors.horizontalCenter: parent.horizontalCenter
            y: 8; width: app.size; height: width
            source: app.at ? pad.apps.data(app.at, Qt.DecorationRole) : ""
            fallback: "application-x-executable"
        }
    }
    component Title: Text {
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        color: "white"; font.pixelSize: 14; font.weight: Font.Medium
        style: Text.Raised; styleColor: "#90000000"
    }

    mainItem: MouseArea {
        id: area
        anchors.fill: parent
        property real wheel: 0
        onClicked: pad.openFolder >= 0 ? pad.openFolder = -1 : pad.toggle()
        onWheel: event => {
            const d = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y) ? event.angleDelta.x : event.angleDelta.y;
            if (settle.running || pad.openFolder >= 0) return;
            wheel += d;
            if (Math.abs(wheel) >= 120) { pad.go(wheel < 0 ? 1 : -1); wheel = 0; settle.restart(); }
        }
        Timer { id: settle; interval: 280 }

        Rectangle { anchors.fill: parent; color: "black"; opacity: 0.32 }
        ParallelAnimation {
            id: appear
            NumberAnimation { target: body; property: "opacity"; from: 0; to: 1; duration: 200 }
            NumberAnimation { target: body; property: "scale"; from: 1.12; to: 1; duration: 240; easing.type: Easing.OutCubic }
        }
        Item {
            id: body
            anchors.fill: parent
            readonly property real topSpace: 90
            readonly property real cellW: width * 0.84 / pad.columns
            readonly property real cellH: (height - topSpace - 90) / pad.rows
            readonly property int iconSize: Math.round(Math.min(128, cellH * 0.62, cellW * 0.6))

            Rectangle {
                id: field
                anchors.horizontalCenter: parent.horizontalCenter
                y: 34
                width: 240; height: 28; radius: 5
                color: "#38ffffff"
                border { width: 1; color: "#80ffffff" }
                Kirigami.Icon { x: 7; anchors.verticalCenter: parent.verticalCenter; width: 15; height: 15; source: "search"; color: "white"; isMask: true }
                Text { visible: !search.text; x: 28; anchors.verticalCenter: parent.verticalCenter; text: "Search"; color: "#c8ffffff"; font.pixelSize: 14 }
                TextInput {
                    id: search
                    anchors { fill: parent; leftMargin: 28; rightMargin: 8 }
                    verticalAlignment: TextInput.AlignVCenter
                    color: "white"; font.pixelSize: 14; clip: true
                    selectionColor: "#5a8ff0"
                    onTextChanged: pad.filter()
                    Keys.onPressed: event => {
                        const step = { [Qt.Key_Right]: 1, [Qt.Key_Left]: -1, [Qt.Key_Down]: pad.columns, [Qt.Key_Up]: -pad.columns }[event.key];
                        if (step) pad.select(step);
                        else if (event.key === Qt.Key_PageDown) pad.go(1);
                        else if (event.key === Qt.Key_PageUp) pad.go(-1);
                        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) pad.use(pad.cells[pad.current]);
                        else return;
                        event.accepted = true;
                    }
                }
            }
            Item {
                id: strip
                width: parent.width; height: parent.height
                x: -pad.page * width
                opacity: pad.openFolder >= 0 ? 0.25 : 1
                Behavior on x { enabled: pad.visible; NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 160 } }
                property int target: -1    // the cell under a dragged app
                function cellAt(px, py) {
                    const col = Math.floor((px - body.width * 0.08) / body.cellW), line = Math.floor((py - body.topSpace) / body.cellH);
                    if (col < 0 || col >= pad.columns || line < 0 || line >= pad.rows) return -1;
                    const i = pad.page * pad.perPage + line * pad.columns + col;
                    return i < pad.cells.length ? i : -1;
                }
                Repeater {
                    model: pad.cells
                    Item {
                        id: cell
                        required property int index
                        required property var modelData
                        readonly property bool folder: modelData.folder >= 0
                        readonly property int spot: index % pad.perPage
                        x: Math.floor(index / pad.perPage) * strip.width + body.width * 0.08 + (spot % pad.columns) * body.cellW
                        y: body.topSpace + Math.floor(spot / pad.columns) * body.cellH
                        z: press.drag.active ? 10 : 0
                        width: body.cellW; height: body.cellH
                        visible: Math.abs(x + strip.x) < strip.width * 1.5
                        Rectangle {
                            visible: cell.index === pad.current || strip.target === cell.index
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: -2; width: body.iconSize + 20; height: width; radius: 14
                            color: "#38ffffff"
                        }
                        Item {
                            id: body1
                            width: parent.width; height: parent.height
                            opacity: press.pressed ? 0.7 : 1
                            App { visible: !cell.folder; anchors.fill: parent; row: cell.folder ? -1 : cell.modelData.row; size: body.iconSize }
                            Rectangle {
                                visible: cell.folder
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 8; width: body.iconSize; height: width; radius: width * 0.18
                                color: "#66505866"; border { width: 1; color: "#a0ffffff" }
                                Grid {
                                    anchors.centerIn: parent
                                    columns: 3; spacing: parent.width * 0.06
                                    Repeater {
                                        model: cell.folder ? cell.modelData.rows.slice(0, 9) : []
                                        Kirigami.Icon {
                                            required property int modelData
                                            width: body.iconSize * 0.23; height: width
                                            source: pad.apps ? pad.apps.data(pad.apps.index(modelData, 0), Qt.DecorationRole) : ""
                                        }
                                    }
                                }
                            }
                            Title { y: 16 + body.iconSize; anchors.horizontalCenter: parent.horizontalCenter; width: parent.width - 12; text: cell.modelData.name }
                        }
                        MouseArea {
                            id: press
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 8; width: body.iconSize + 24; height: body.iconSize + 30
                            preventStealing: true
                            drag.target: cell.folder || search.text || pad.openFolder >= 0 ? undefined : body1
                            drag.threshold: 12
                            onPositionChanged: mouse => {
                                if (!drag.active) return;
                                const p = mapToItem(body, mouse.x, mouse.y), i = strip.cellAt(p.x, p.y);
                                strip.target = i === cell.index ? -1 : i;
                            }
                            onReleased: {
                                const goal = strip.target;
                                strip.target = -1;
                                body1.x = 0; body1.y = 0;
                                if (drag.active && goal >= 0) { const app = cell.modelData.name, to = pad.cells[goal]; Qt.callLater(() => pad.join(app, to)); }
                            }
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) { if (!cell.folder) choice.show(cell.modelData.row, press); }
                                else if (pad.openFolder >= 0) pad.openFolder = -1;
                                else pad.use(cell.modelData);
                            }
                        }
                    }
                }
            }
            Text {
                visible: pad.cells.length === 0
                anchors.centerIn: parent
                text: "No Results"; color: "white"; font.pixelSize: 26
            }
            Row {
                visible: pad.pages > 1 && pad.openFolder < 0
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 36 }
                spacing: 14
                Repeater {
                    model: pad.pages
                    Rectangle {
                        required property int index
                        width: 9; height: 9; radius: 4.5
                        color: index === pad.page ? "white" : "#60ffffff"
                        MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: pad.page = parent.index }
                    }
                }
            }

            // The open folder
            Rectangle {
                id: drawer
                readonly property var rows: pad.openCell ? pad.openCell.rows : []
                readonly property int lines: Math.min(3, Math.max(1, Math.ceil(rows.length / pad.columns)))
                visible: opacity > 0
                opacity: pad.openCell ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 160 } }
                anchors.centerIn: parent
                width: parent.width * 0.88; height: 66 + lines * body.cellH + 14
                radius: 12; color: "#e0303640"; border { width: 1; color: "#70ffffff" }
                MouseArea { anchors.fill: parent }
                TextInput {
                    id: title
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 16
                    text: pad.openCell ? pad.openCell.name : ""
                    color: "white"; font.pixelSize: 22; font.weight: Font.Medium
                    selectByMouse: true; selectionColor: "#5a8ff0"
                    onAccepted: { pad.rename(pad.openFolder, text); search.forceActiveFocus(); }
                }
                Flickable {
                    x: 0; y: 60; width: parent.width; height: parent.height - y - 10
                    contentHeight: Math.ceil(drawer.rows.length / pad.columns) * body.cellH
                    clip: contentHeight > height + 1
                    interactive: contentHeight > height + 1
                    Repeater {
                        model: drawer.rows
                        Item {
                            id: inner
                            required property int index
                            required property int modelData
                            readonly property real w: drawer.width / pad.columns
                            x: (index % pad.columns) * w; y: Math.floor(index / pad.columns) * body.cellH
                            width: w; height: body.cellH
                            Item {
                                id: held
                                width: parent.width; height: parent.height
                                opacity: grab.pressed ? 0.7 : 1
                                App { anchors.fill: parent; row: inner.modelData; size: body.iconSize }
                                Title { y: 16 + body.iconSize; anchors.horizontalCenter: parent.horizontalCenter; width: parent.width - 12; text: pad.names[inner.modelData] || "" }
                            }
                            MouseArea {
                                id: grab
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 8; width: body.iconSize + 24; height: body.iconSize + 30
                                preventStealing: true
                                drag.target: held; drag.threshold: 12
                                onReleased: mouse => {
                                    const p = mapToItem(drawer, mouse.x, mouse.y), out = p.x < 0 || p.y < 0 || p.x > drawer.width || p.y > drawer.height;
                                    held.x = 0; held.y = 0;
                                    if (drag.active && out) { const app = pad.names[inner.modelData]; Qt.callLater(() => pad.takeOut(app)); }
                                }
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: mouse => mouse.button === Qt.RightButton ? choice.show(inner.modelData, grab) : pad.launchRow(inner.modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
