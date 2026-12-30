// KoroUITalgias: a player for skins. The skins are the playlist, the parts each one changes are the scenes.
import QtQuick
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

Window {
    id: win
    title: "KoroUITalgias"
    width: 1120; height: 700
    minimumWidth: 900; minimumHeight: 580
    color: "#101214"

    readonly property string koroui: decodeURIComponent(Qt.resolvedUrl("../tools/koroui").toString().replace("file://", ""))
    property var skins: []
    property bool speakerShown: false
    property int current: 0
    property string variant: ""
    property int scene: 0
    property bool playing: true
    property real progress: 0
    property var job: null
    property bool waiting: false        // a change was asked for and has not finished
    property string notice: ""
    property bool matrixOn: false
    property bool keepWallpaper: false
    readonly property var skin: skins[current] ?? null
    readonly property var parts: skin?.parts ?? []
    readonly property var part: parts[scene] ?? null
    readonly property color accent: "#f4a94a"
    readonly property int sceneTime: 4500

    Component.onCompleted: { Qt.application.domain = "koroui.org"; Qt.application.name = "KoroUITalgias"; visible = true; look(); }

    // ---- Talking to the koroui command
    P5Support.DataSource {
        id: shell
        engine: "executable"
        property var then: ({})
        onNewData: (source, data) => {
            const f = then[source];
            delete then[source];
            disconnectSource(source);
            if (f) f(data);
        }
        function run(args, f) { const c = "'" + win.koroui + "' " + args; then[c] = f; connectSource(c); }
    }
    function look(keep) {
        shell.run("list --json", data => {
            let o;
            try { o = JSON.parse(data.stdout); } catch (e) { win.notice = "The skins could not be read. " + data.stderr; return; }
            const first = win.skins.length === 0;
            win.skins = o.skins;
            win.speakerShown = o.speaker;
            win.matrixOn = o.matrix;
            win.keepWallpaper = o.keepWallpaper;
            if (first) {
                const used = o.skins.findIndex(s => s.active && s.id !== "original");
                win.choose(Math.max(0, used));
            }
            if (o.job && o.job.result === null) { win.job = o.job; win.waiting = true; }
        });
    }
    function choose(i) {
        if (!skins[i] || skins[i].status !== "ready") return;
        current = i;
        scene = 0; progress = 0;
        const s = skins[i];
        variant = s.active && s.variant ? s.variant : s.variants.length ? s.variants[0].id : "";
        playing = s.parts.length > 1;
    }
    function go(to) { if (parts.length) { scene = (to + parts.length) % parts.length; progress = 0; } }
    function applySkin() {
        if (!skin || waiting) return;
        notice = ""; waiting = true; job = null; playing = false;
        shell.run("start " + skin.id + (variant ? " " + variant : ""), () => {});
    }
    Timer {
        interval: 700; repeat: true; running: win.waiting
        onTriggered: shell.run("job", data => {
            if (!win.waiting) return;
            try { win.job = JSON.parse(data.stdout); } catch (e) { return; }
            if (!win.job || win.job.result === null) return;
            win.waiting = false;
            const name = (win.skins.find(s => s.id === win.job.skin) ?? { name: "The skin" }).name;
            win.notice = win.job.result === 0 ? name + " is in use now. Apps that were open may need to be opened again." : "It did not work: " + win.job.last;
            win.look();
        })
    }
    NumberAnimation on progress {
        id: clock
        running: win.playing && !win.waiting && win.parts.length > 1
        from: 0; to: 1; duration: win.sceneTime
        onFinished: { win.go(win.scene + 1); clock.restart(); }
    }
    onSceneChanged: if (playing) clock.restart()

    // ---- Pieces
    component Glyph: Canvas {
        property string kind
        property color ink: "white"
        onKindChanged: requestPaint(); onInkChanged: requestPaint()
        width: 24; height: 24
        onPaint: {
            const c = getContext("2d"), k = width / 24;
            c.reset(); c.scale(k, k); c.fillStyle = ink; c.strokeStyle = ink;
            const tri = (x, d) => { c.beginPath(); c.moveTo(x, 5); c.lineTo(x + 11 * d, 12); c.lineTo(x, 19); c.closePath(); c.fill(); };
            if (kind === "play") tri(7.5, 1);
            else if (kind === "pause") { c.fillRect(6.5, 5, 3.8, 14); c.fillRect(13.7, 5, 3.8, 14); }
            else if (kind === "next") { tri(5, 1); c.fillRect(16.5, 5, 2.5, 14); }
            else if (kind === "previous") { tri(19, -1); c.fillRect(5, 5, 2.5, 14); }
        }
    }
    component Round: Rectangle {
        id: round
        property string kind
        property string label
        signal clicked()
        width: 40; height: width; radius: width / 2
        color: area.pressed ? "#4a5058" : area.containsMouse ? "#373c43" : "#262a2f"
        opacity: enabled ? 1 : 0.4
        activeFocusOnTab: true
        border { width: activeFocus ? 2 : 0; color: win.accent }
        Glyph { anchors.centerIn: parent; width: parent.width * 0.5; height: width; kind: round.kind }
        Accessible.role: Accessible.Button
        Accessible.name: label
        Keys.onReturnPressed: clicked()
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: round.clicked() }
    }
    component Push: Rectangle {
        id: push
        property alias text: words.text
        property bool strong: false
        signal clicked()
        implicitWidth: words.implicitWidth + 32; implicitHeight: 38; radius: 19
        color: strong ? (hit.pressed ? "#d98f34" : hit.containsMouse ? "#ffbe6b" : win.accent) : (hit.pressed ? "#4a5058" : hit.containsMouse ? "#373c43" : "#262a2f")
        opacity: enabled ? 1 : 0.4
        activeFocusOnTab: true
        border { width: activeFocus ? 2 : 0; color: strong ? "white" : win.accent }
        Text { id: words; anchors.centerIn: parent; font { pixelSize: 14; weight: Font.DemiBold } color: push.strong ? "#1b1206" : "#eceff2" }
        Accessible.role: Accessible.Button
        Accessible.name: text
        Keys.onReturnPressed: clicked()
        MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; onClicked: push.clicked() }
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onSpacePressed: win.playing = !win.playing && win.parts.length > 1
        Keys.onRightPressed: win.go(win.scene + 1)
        Keys.onLeftPressed: win.go(win.scene - 1)

        // ---- The screen
        Rectangle {
            id: stage
            // As big as fits, in the proportions of the pictures
            readonly property real room: caption.y - 32
            width: Math.min(parent.width - side.width - 40, room * 1.6); height: width / 1.6
            x: 20 + (parent.width - side.width - 40 - width) / 2; y: 20 + Math.max(0, (room - height) / 2)
            radius: 8; color: "black"; clip: true
            gradient: Gradient {
                GradientStop { position: 0; color: win.skin?.colors[0] ?? "#222" }
                GradientStop { position: 1; color: win.skin?.colors[1] ?? "#111" }
            }
            readonly property string wanted: win.part ? (win.part.images[win.variant] ?? win.part.images[""] ?? "") : ""
            property bool front: false
            onWantedChanged: { (front ? one : two).source = wanted; front = !front; }
            Image { id: two; anchors.fill: parent; asynchronous: true; fillMode: Image.PreserveAspectCrop; opacity: stage.front && status === Image.Ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 350 } } }
            Image { id: one; anchors.fill: parent; asynchronous: true; fillMode: Image.PreserveAspectCrop; opacity: !stage.front && status === Image.Ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 350 } } }
            // No picture of this part on this computer
            Column {
                anchors.centerIn: parent
                visible: stage.wanted === "" && win.part
                spacing: 14
                Kirigami.Icon { anchors.horizontalCenter: parent.horizontalCenter; width: 140; height: 140; source: Qt.resolvedUrl("../icons/korouitalgias.svg") }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: win.part?.name ?? ""; color: "white"; font { pixelSize: 30; weight: Font.Bold } }
            }
            // While a change is being made
            Rectangle {
                anchors.fill: parent; radius: 8; color: "#d9101214"
                visible: win.waiting
                MouseArea { anchors.fill: parent; hoverEnabled: true }
                Column {
                    anchors.centerIn: parent; width: parent.width - 80; spacing: 16
                    Kirigami.Icon {
                        anchors.horizontalCenter: parent.horizontalCenter; width: 96; height: 96; source: Qt.resolvedUrl("../icons/korouitalgias.svg")
                        SequentialAnimation on rotation { running: win.waiting; loops: Animation.Infinite; NumberAnimation { to: 7; duration: 450; easing.type: Easing.InOutSine } NumberAnimation { to: -7; duration: 900; easing.type: Easing.InOutSine } NumberAnimation { to: 0; duration: 450; easing.type: Easing.InOutSine } }
                    }
                    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Changing your desktop"; color: "white"; font { pixelSize: 21; weight: Font.Bold } }
                    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: win.job?.last ?? ""; textFormat: Text.PlainText; color: "#aab1b8"; font.pixelSize: 13; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.Wrap }
                    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Panels disappear for a moment. This takes about half a minute."; color: "#aab1b8"; font.pixelSize: 13; wrapMode: Text.Wrap }
                }
            }
        }

        Column {
            id: caption
            anchors { left: controls.left; right: controls.right; bottom: controls.top; bottomMargin: 10 }
            spacing: 3
            Row {
                spacing: 10
                Text { text: win.part?.name ?? ""; color: "white"; font { pixelSize: 19; weight: Font.Bold } }
                Rectangle {
                    visible: win.part?.system ?? false
                    anchors.verticalCenter: parent.verticalCenter
                    width: note.implicitWidth + 16; height: 20; radius: 10; color: "#343a41"
                    Text { id: note; anchors.centerIn: parent; text: "needs your password"; color: "#dde1e5"; font.pixelSize: 11 }
                }
            }
            Text { width: parent.width; text: win.part?.text ?? ""; color: "#aab1b8"; font.pixelSize: 13; elide: Text.ElideRight }
        }

        // ---- Timeline and buttons
        Item {
            id: controls
            anchors { left: parent.left; right: side.left; bottom: parent.bottom; leftMargin: 20; rightMargin: 20; bottomMargin: 18 }
            height: 34 + (bar.wrapped ? 92 : 46)
            Row {
                id: timeline
                width: parent.width; height: 20; spacing: 4
                Repeater {
                    model: win.parts
                    Item {
                        id: piece
                        required property var modelData
                        required property int index
                        width: (timeline.width - 4 * (win.parts.length - 1)) / win.parts.length; height: 20
                        Rectangle {
                            width: parent.width; height: over.containsMouse ? 8 : 5; radius: height / 2; anchors.verticalCenter: parent.verticalCenter; color: "#343a41"
                            Rectangle { height: parent.height; radius: height / 2; color: win.accent; width: parent.width * (piece.index < win.scene ? 1 : piece.index > win.scene ? 0 : win.playing ? win.progress : 1) }
                        }
                        MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; onClicked: win.go(piece.index) }
                        Rectangle {
                            visible: over.containsMouse; z: 5
                            anchors { bottom: parent.top; horizontalCenter: parent.horizontalCenter }
                            width: tip.implicitWidth + 16; height: 24; radius: 6; color: "#000000"
                            Text { id: tip; anchors.centerIn: parent; text: piece.modelData.name; color: "white"; font.pixelSize: 12 }
                        }
                    }
                }
            }
            Item {
                id: bar
                readonly property bool wrapped: width < 640
                anchors { top: timeline.bottom; topMargin: 12; left: parent.left; right: parent.right; bottom: parent.bottom }
                Row {
                    id: transport
                    spacing: 10
                    Round { kind: "previous"; label: "Previous"; enabled: win.parts.length > 1; onClicked: win.go(win.scene - 1) }
                    Round { kind: win.playing ? "pause" : "play"; label: win.playing ? "Pause" : "Play"; enabled: win.parts.length > 1; onClicked: win.playing = !win.playing }
                    Round { kind: "next"; label: "Next"; enabled: win.parts.length > 1; onClicked: win.go(win.scene + 1) }
                    Text { anchors.verticalCenter: parent.verticalCenter; visible: win.parts.length > 1; leftPadding: 6; text: (win.scene + 1) + " / " + win.parts.length; color: "#aab1b8"; font { pixelSize: 13; features: { "tnum": 1 } } }
                }
                Row {
                    anchors { right: parent.right; top: bar.wrapped ? transport.bottom : parent.top; topMargin: bar.wrapped ? 10 : 0 }
                    spacing: 14
                    Rectangle {
                        visible: (win.skin?.variants.length ?? 0) > 1
                        width: options.width + 6; height: 38; radius: 19; color: "#1c2024"
                        Row {
                            id: options
                            x: 3; y: 3
                            Repeater {
                                model: win.skin?.variants ?? []
                                Rectangle {
                                    id: option
                                    required property var modelData
                                    readonly property bool on: win.variant === modelData.id
                                    width: 72; height: 32; radius: 16; color: on ? "#474d55" : "transparent"
                                    activeFocusOnTab: true
                                    border { width: activeFocus ? 2 : 0; color: win.accent }
                                    Text { anchors.centerIn: parent; text: option.modelData.name; color: option.on ? "white" : "#aab1b8"; font { pixelSize: 13; weight: Font.Medium } }
                                    function use() { win.variant = modelData.id; }
                                    Accessible.role: Accessible.RadioButton
                                    Accessible.name: modelData.name
                                    Accessible.checked: on
                                    Keys.onReturnPressed: use()
                                    MouseArea { anchors.fill: parent; onClicked: option.use() }
                                }
                            }
                        }
                    }
                    Push {
                        strong: true
                        readonly property bool same: win.skin && win.skin.active && (!win.variant || win.skin.variant === win.variant)
                        enabled: win.skin && !win.waiting && !win.skin.needs && !(same && win.skin.id === "original")
                        text: !win.skin ? "Apply" : win.skin.needs ? "Needs your disk" : win.skin.id === "original" ? (same ? "In use" : "Apply") : same ? "Apply again" : "Apply"
                        onClicked: win.applySkin()
                    }
                }
            }
        }

        // ---- The playlist
        Rectangle {
            id: side
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
            width: 300; color: "#171a1d"
            Text { id: heading; x: 18; y: 22; text: "Skins"; color: "white"; font { pixelSize: 18; weight: Font.Bold } }
            Column {
                id: list
                anchors { top: heading.bottom; topMargin: 12; left: parent.left; right: parent.right; margins: 10 }
                spacing: 6
                Repeater {
                    model: win.skins
                    Rectangle {
                        id: card
                        required property var modelData
                        required property int index
                        readonly property bool ready: modelData.status === "ready"
                        readonly property bool chosen: win.current === index
                        readonly property string picture: { const i = modelData.parts[0]?.images ?? {}; return i[modelData.active ? modelData.variant : "light"] ?? i[""] ?? i["light"] ?? ""; }
                        width: list.width; height: 74; radius: 10
                        color: chosen ? "#2c3137" : mouse.containsMouse && ready ? "#21252a" : "transparent"
                        activeFocusOnTab: ready
                        border { width: activeFocus ? 2 : 0; color: win.accent }
                        Rectangle {
                            id: cover
                            x: 9; anchors.verticalCenter: parent.verticalCenter; width: 86; height: 54; radius: 6; clip: true
                            opacity: card.ready ? 1 : 0.45
                            gradient: Gradient { GradientStop { position: 0; color: card.modelData.colors[0] } GradientStop { position: 1; color: card.modelData.colors[1] } }
                            Kirigami.ShadowedImage { anchors.fill: parent; radius: 6; source: card.picture; sourceSize.width: 260; fillMode: Image.PreserveAspectCrop; visible: card.picture !== ""; color: "transparent" }
                        }
                        Column {
                            anchors { left: cover.right; leftMargin: 11; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                            spacing: 2
                            Text { width: parent.width; text: card.modelData.name; color: card.ready ? "white" : "#8b929a"; font { pixelSize: 14; weight: Font.DemiBold } elide: Text.ElideRight }
                            Text { width: parent.width; text: card.modelData.subtitle; color: "#8b929a"; font.pixelSize: 11; elide: Text.ElideRight }
                            Text { visible: text !== ""; text: !card.ready ? "Upcoming, in development" : card.modelData.active ? "In use" : card.modelData.needs ? "Needs your Windows 7 disk" : ""; color: card.ready ? win.accent : "#8b929a"; font { pixelSize: 11; weight: Font.DemiBold } }
                        }
                        Accessible.role: Accessible.ListItem
                        Accessible.name: modelData.name + (ready ? "" : ", upcoming")
                        Keys.onReturnPressed: win.choose(index)
                        MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: win.choose(card.index) }
                    }
                }
            }
            Column {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 18 }
                spacing: 12
                // What needs the password is a separate step, in a terminal that shows what it does
                Column {
                    id: more
                    readonly property var used: win.skins.find(s => s.active && s.id !== "original") ?? null
                    readonly property var behind: win.skins.find(s => !s.active && s.system) ?? null
                    width: parent.width; spacing: 8
                    visible: !win.waiting && (used?.pending || (!used && behind))
                    Text { width: parent.width; wrapMode: Text.Wrap; color: "#aab1b8"; font.pixelSize: 12
                        text: more.used ? "Login screen, lock screen and compiled apps are not up to date with " + more.used.name + "." : "The login screen and compiled apps of " + (more.behind?.name ?? "") + " are still in place." }
                    Push { text: more.used ? "Update them (password)" : "Put them back (password)"; onClicked: shell.run("terminal " + (more.used ? "system" : "system-remove"), () => {}) }
                }
                Text { visible: win.notice !== ""; width: parent.width; wrapMode: Text.Wrap; text: win.notice; textFormat: Text.PlainText; color: "white"; font.pixelSize: 12; maximumLineCount: 5; elide: Text.ElideRight }
                Push {
                    text: win.speakerShown ? "Remove the Sound widget" : "Add the Sound widget"
                    enabled: !win.waiting
                    onClicked: shell.run("speaker " + (win.speakerShown ? "remove" : "add"), () => win.look())
                }
                // Installing it needs the password, so that happens in a terminal
                Push {
                    text: win.matrixOn ? "Remove the Matrix terminal" : "Add the Matrix terminal"
                    enabled: !win.waiting
                    onClicked: shell.run(win.matrixOn ? "matrix remove" : "terminal matrix", () => win.look())
                }
                Item {
                    id: keep
                    width: parent.width; height: 24
                    activeFocusOnTab: true
                    function toggle() { shell.run("wallpaper " + (win.keepWallpaper ? "skin" : "keep"), () => win.look()); }
                    Keys.onReturnPressed: toggle()
                    Rectangle {
                        id: box
                        anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; radius: 5
                        color: win.keepWallpaper ? win.accent : "transparent"; border { width: keep.activeFocus ? 2 : 1; color: win.keepWallpaper || keep.activeFocus ? win.accent : "#8b929a" }
                        Text { anchors.centerIn: parent; visible: win.keepWallpaper; text: "✓"; color: "#1b1e22"; font { pixelSize: 13; bold: true } }
                    }
                    Text { anchors { left: box.right; leftMargin: 9; verticalCenter: parent.verticalCenter } text: "Keep my wallpaper"; color: "#d5dade"; font.pixelSize: 13 }
                    MouseArea { anchors.fill: parent; onClicked: keep.toggle() }
                    Accessible.role: Accessible.CheckBox
                    Accessible.name: "Keep my wallpaper when the skin changes"
                    Accessible.checked: win.keepWallpaper
                    Accessible.onToggleAction: toggle()
                }
            }
        }
    }
    // Coming back from the terminal: what is left to do may have changed
    onActiveChanged: if (active && skins.length && !waiting) look()
}
