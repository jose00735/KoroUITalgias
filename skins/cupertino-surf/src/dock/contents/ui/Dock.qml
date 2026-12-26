// Shelf, icons, labels and lights. Slot 0 is Launchpad, then the apps, the Downloads stack, minimized windows and the Trash.
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg

Item {
    id: view
    required property var dock
    property bool live: false          // reacts to the pointer (the overlay copy)
    property real progress: 0          // 0 at rest, 1 fully magnified
    property real mouse: width / 2
    property int hovered: -1
    property bool inside: false
    signal launchpad()
    signal stack()
    signal menuRequested(int slot, Item item)

    readonly property int base: dock.base
    readonly property real cell: Math.round(base * 1.28)
    readonly property real side: Math.round(base * 0.55)
    readonly property real gap: Math.round(base * 0.45)
    readonly property int appSlots: dock.tasks.count       // apps are slots 1 to appSlots
    readonly property int stackSlot: appSlots + 1
    readonly property int trashSlot: stackSlot + dock.minis.count + 1
    readonly property real restWidth: side * 2 + cell * (trashSlot + 1) + gap
    readonly property real reach: cell * 2.6
    readonly property real maxShift: (dock.factor - 1) * reach / 2

    // Magnification: size follows a cosine bump around the pointer, and positions are its integral,
    // so the icon under the pointer stays put and neighbours never overlap.
    function bump(t) { return Math.abs(t) >= reach ? 0 : Math.pow(Math.cos(Math.PI * t / (2 * reach)), 2); }
    function spread(t) { const c = Math.max(-reach, Math.min(reach, t)); return c / 2 + reach / (2 * Math.PI) * Math.sin(Math.PI * c / reach); }
    function restCenter(slot) { return side + cell * (slot + 0.5) + (slot > appSlots ? gap : 0); }
    function place(u) { return u + progress * (dock.factor - 1) * spread(u - mouse); }
    function sizeAt(u) { return base * (1 + progress * (dock.factor - 1) * bump(u - mouse)); }
    function slotAt(x) {
        const divider = place(restCenter(appSlots + 1) - cell / 2 - gap / 2);
        if (Math.abs(x - divider) < gap / 2) return -2;
        let best = -1, distance = 1e9;
        for (let i = 0; i <= trashSlot; ++i) {
            const d = Math.abs(x - place(restCenter(i)));
            if (d < distance) { distance = d; best = i; }
        }
        return distance <= cell * dock.factor / 2 ? best : -1;
    }
    // Counted from the middle of the window; the windows of the dock are in the middle of the screen
    function stackCenter() { return mapToItem(null, place(restCenter(stackSlot)), 0).x - Window.width / 2; }
    function taskItem(row) { return apps.itemAt(row); }
    function miniItem(row) { return small.itemAt(row); }
    function itemFor(slot) { return slot === 0 ? padIcon : slot === trashSlot ? trashIcon : slot === stackSlot ? stackIcon : slot > stackSlot ? small.itemAt(slot - stackSlot - 1) : slot > 0 ? apps.itemAt(slot - 1) : divider; }

    // Frosted glass: windows keep clear of the dock, so what is behind it is the wallpaper. A tiny copy,
    // enlarged and blurred, costs almost nothing.
    Item {
        id: frost
        x: shelf.x; width: shelf.width; height: parent.height
        visible: view.dock.wallpaper !== "" && behind.status === Image.Ready
        Item {
            id: backdrop
            anchors.fill: parent
            clip: true
            visible: false
            layer.enabled: true
            Image {
                id: behind
                x: -(Screen.width / 2 - view.width / 2 + frost.x)
                y: parent.height - height
                width: Screen.width; height: Screen.height
                source: view.dock.wallpaper
                sourceSize: Qt.size(256, 256 * Screen.height / Math.max(1, Screen.width))
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
            }
        }
        Shape {
            // The outline of the shelf in the theme's panel-background picture
            id: outline
            anchors.fill: parent
            visible: false
            layer.enabled: true
            layer.samples: 4
            ShapePath {
                strokeWidth: -1; fillColor: "black"
                startX: 22; startY: 27
                PathLine { x: outline.width - 22; y: 27 }
                PathLine { x: outline.width; y: outline.height - 5 }
                PathLine { x: outline.width; y: outline.height }
                PathLine { x: 0; y: outline.height }
                PathLine { x: 0; y: outline.height - 5 }
            }
        }
        MultiEffect {
            anchors.fill: parent
            source: backdrop
            autoPaddingEnabled: false
            blurEnabled: true; blur: 1; blurMax: 32
            saturation: 0.25
            maskEnabled: true; maskSource: outline
            maskThresholdMin: 0.5; maskSpreadAtMin: 1
        }
    }
    KSvg.FrameSvgItem {
        id: shelf
        imagePath: "widgets/panel-background"
        prefix: ["south", ""]
        x: view.place(0)
        width: view.place(view.restWidth) - x
        height: parent.height
    }
    Rectangle {
        id: divider
        readonly property real at: view.restCenter(view.appSlots + 1) - view.cell / 2 - view.gap / 2
        x: view.place(at)
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 7
        width: 1; height: view.height * 0.42
        color: "#80ffffff"
        Rectangle { x: -1; width: 1; height: parent.height; color: "#40000000" }
    }

    component DockIcon: Item {
        id: icon
        property int slot: 0
        property var source
        property string label
        property bool running: false
        property bool mini: false          // drawn as a small window with the app icon in its corner
        property bool bouncing: false
        property var pile: []              // a stack: the newest files on top of each other
        property real lift: 0
        readonly property real u: view.restCenter(slot)
        width: view.sizeAt(u); height: width
        x: view.place(u) - width / 2
        y: view.height - height - Math.round(view.height * 0.13) - lift
        opacity: view.live && area.pressed && view.hovered === slot ? 0.65 : 1
        Item {
            visible: icon.mini
            width: view.base; height: view.base
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
            transformOrigin: Item.Bottom
            scale: icon.width / width
            Rectangle {
                y: parent.height * 0.14
                width: parent.width; height: parent.height * 0.74; radius: 3
                color: "#fbfbfb"; border { width: 1; color: "#77000000" }
                Rectangle {
                    x: 1; y: 1; width: parent.width - 2; height: 9; radius: 2
                    gradient: Gradient { GradientStop { position: 0; color: "#ececec" } GradientStop { position: 1; color: "#bdbdbd" } }
                    Row { x: 3; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        Repeater { model: ["#f4574d", "#f8b62b", "#43b649"]; Rectangle { required property string modelData; width: 4; height: 4; radius: 2; color: modelData } } }
                }
                Column {
                    x: 5; y: 15; spacing: 4
                    Repeater { model: [0.72, 0.55, 0.66]; Rectangle { required property real modelData; width: view.base * modelData; height: 2; color: "#c9ccd1" } }
                }
            }
        }
        Item {
            visible: icon.pile.length > 0
            width: view.base; height: view.base
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
            transformOrigin: Item.Bottom
            scale: icon.width / width
            Repeater {
                model: icon.pile
                FileIcon {
                    required property var modelData
                    required property int index
                    readonly property int depth: icon.pile.length - 1 - index
                    file: modelData
                    width: view.base * 0.84; height: width
                    x: (view.base - width) / 2; y: view.base * (0.16 - 0.075 * depth)
                    scale: 1 - 0.07 * depth; transformOrigin: Item.Top
                }
            }
        }
        Kirigami.Icon {
            visible: icon.pile.length === 0
            // Drawn once at full size and scaled, so magnifying stays smooth
            readonly property real full: view.live ? Math.round(view.base * view.dock.factor) : view.base
            width: full; height: full
            anchors.right: parent.right
            anchors.rightMargin: icon.mini ? 0 : (parent.width - width) / 2
            anchors.bottom: parent.bottom
            transformOrigin: icon.mini ? Item.BottomRight : Item.Bottom
            scale: icon.width / full * (icon.mini ? 0.5 : 1)
            smooth: true
            source: icon.source
        }
        SequentialAnimation on lift {
            running: icon.bouncing
            loops: Animation.Infinite
            alwaysRunToEnd: true
            NumberAnimation { to: view.base * 0.45; duration: 260; easing.type: Easing.OutQuad }
            NumberAnimation { to: 0; duration: 260; easing.type: Easing.InQuad }
        }
        Rectangle {
            visible: icon.running
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height + icon.lift + Math.round(view.height * 0.13) - 4
            width: 16; height: 6; radius: 3
            color: "#409fdcff"
            Rectangle { anchors.centerIn: parent; width: 10; height: 3; radius: 1.5; color: "#f4fcff" }
        }
        Item {
            visible: view.live && view.hovered === icon.slot && !view.dock.menuOpen && !area.dragging
            anchors.horizontalCenter: parent.horizontalCenter
            y: -height - 10
            width: name.implicitWidth + 24; height: 25
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 6; width: 9; height: 9; rotation: 45; color: "#2b2b2b" }
            Rectangle { anchors.fill: parent; radius: height / 2; color: "#2b2b2b" }
            Text { id: name; anchors.centerIn: parent; text: icon.label; color: "white"; font.pixelSize: 13; font.weight: Font.Medium }
        }
        Accessible.role: Accessible.Button
        Accessible.name: label
    }

    DockIcon { id: padIcon; slot: 0; source: "launchpad"; label: "Launchpad" }
    Repeater {
        id: apps
        model: view.dock.tasks
        DockIcon {
            required property int index
            required property var model
            slot: index + 1
            source: model.decoration
            label: model.AppName || model.display || ""
            running: model.IsWindow === true || model.IsGroupParent === true
            bouncing: model.IsStartup === true || model.IsDemandingAttention === true
        }
    }
    Repeater {
        id: small
        model: view.dock.minis
        DockIcon {
            required property int index
            required property var model
            slot: view.stackSlot + 1 + index
            mini: true
            source: model.decoration
            label: model.display || ""
        }
    }
    DockIcon { id: stackIcon; slot: view.stackSlot; source: "folder-download"; label: "Downloads"; pile: view.dock.downloads.slice(0, 3).reverse() }
    DockIcon { id: trashIcon; slot: view.trashSlot; source: view.dock.trashFull ? "user-trash-full" : "user-trash"; label: "Trash" }

    MouseArea {
        id: area
        property int from: -1
        property real start: 0
        property bool dragging: false
        enabled: view.live
        visible: view.live
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        x: shelf.x; width: shelf.width
        anchors.bottom: parent.bottom
        // Only as tall as the icon under the pointer, so the space above stays out of the way
        height: Math.max(view.height, view.sizeAt(Math.max(0, Math.min(view.restWidth, view.mouse))) + view.height * 0.2)
        function track(event) {
            const px = event.x + x;
            view.mouse = Math.max(0, Math.min(view.restWidth, px));
            view.hovered = view.slotAt(px);
            return px;
        }
        onContainsMouseChanged: { view.inside = containsMouse; if (!containsMouse) view.hovered = -1; }
        onEntered: { view.mouse = Math.max(0, Math.min(view.restWidth, mouseX + x)); view.hovered = view.slotAt(mouseX + x); }
        onPressed: event => {
            start = track(event); from = view.hovered; dragging = false;
            if (event.button === Qt.RightButton && view.hovered !== -1) view.menuRequested(view.hovered, view.itemFor(view.hovered));
        }
        onPositionChanged: event => {
            const px = track(event), slot = view.hovered;
            if (!(pressedButtons & Qt.LeftButton) || from < 1 || from > view.appSlots) return;
            if (Math.abs(px - start) > 10) dragging = true;
            if (dragging && slot > 0 && slot <= view.appSlots && slot !== from) {
                if (view.dock.tasks.move(from - 1, slot - 1)) from = slot;
            }
        }
        onReleased: event => {
            const slot = view.hovered;
            if (dragging) { dragging = false; view.dock.tasks.syncLaunchers(); return; }
            if (slot !== from || slot < 0) return;
            const task = slot > 0 && slot <= view.appSlots, mini = slot > view.stackSlot && slot < view.trashSlot;
            if (event.button === Qt.MiddleButton) {
                if (task) view.dock.tasks.requestNewInstance(view.dock.tasks.makeModelIndex(slot - 1));
            } else if (event.button === Qt.LeftButton) {
                if (slot === 0) view.launchpad();
                else if (task) view.dock.activate(slot - 1);
                else if (mini) view.dock.minis.requestActivate(view.dock.minis.makeModelIndex(slot - view.stackSlot - 1));
                else if (slot === view.stackSlot) view.stack();
                else view.dock.run("kioclient exec trash:/");
            }
        }
    }
}
