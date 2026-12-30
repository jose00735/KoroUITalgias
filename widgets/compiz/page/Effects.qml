// The effects of the desktop: a list to switch them on and off, a small desktop that plays the chosen one, and its options.
// Both skins use this page; the controls take the look of the skin that is on.
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.plasma.plasma5support as P5Support
import org.kde.kquickcontrols as KQC
import org.koroui.effects

Rectangle {
    id: win
    // The window it is in: System Preferences or the Control Panel
    readonly property bool seven: typeof panel !== "undefined"
    readonly property var app: seven ? panel : typeof prefs !== "undefined" ? prefs : null
    SystemPalette { id: scheme }
    readonly property bool dark: !seven && scheme.window.hslLightness < 0.5
    readonly property string look: seven ? "win7" : dark ? "mac-dark" : "mac"
    readonly property color ink: seven ? "#1e1e1e" : dark ? "#e8e8e8" : "#222222"
    readonly property color pale: seven ? "#5a6f8a" : dark ? "#a9a9ac" : "#666666"
    readonly property color line: seven ? "#d9d9d9" : dark ? "#161617" : "#b4b4b4"
    readonly property string face: seven ? "Segoe UI" : Qt.application.font.family
    color: seven ? "white" : dark ? "#29292a" : "#ededed"

    // ---- What there is, and what is on
    readonly property string tool: "'" + decodeURIComponent(Qt.resolvedUrl("fx.py").toString().replace("file://", "")).replace(/'/g, "'\\''") + "' "
    property var groups: []
    property var known: ({})                 // by name, as "fx.py state" tells
    property int blur: 8
    // The page "Screen Saver" is this one without the list
    readonly property bool single: app !== null && app.page === "saver"
    property string chosen: single ? "saver" : "cube"
    property var rows: []
    property string problem
    readonly property var effect: find(chosen)
    readonly property var now: known[chosen] || ({ on: false, there: "yes", options: {} })
    readonly property var shown: Object.assign({ _blur: blur }, now.options)
    function fill(all) {
        const r = [];
        for (const g of all) { r.push({ title: g.name }); for (const e of g.effects) r.push({ id: e.id, name: e.name }); }
        groups = all; rows = r;
    }
    function find(id) { for (const g of groups) for (const e of g.effects) if (e.id === id) return e; return null; }
    function quote(v) { return "'" + String(v).replace(/'/g, "'\\''") + "'"; }

    // One command after the other. Of the changes of one option only the last is kept
    property var queue: []
    property string running
    function send(key, command) { queue = queue.filter(q => q.key !== key).concat([{ key: key, command: command }]); next(); }
    function next() {
        if (running !== "" || !queue.length) return;
        const q = queue[0]; queue = queue.slice(1);
        running = "python3 " + tool + q.command + " #" + (++count);
        shell.connectSource(running);
    }
    property int count: 0
    function change(id, more) { const all = Object.assign({}, known); all[id] = Object.assign({}, all[id], more); known = all; }
    function toggle(id, on) { change(id, { on: on }); send("on" + id, (on ? "on " : "off ") + id); send("state", "state"); }
    function option(key, v) {
        change(chosen, { options: Object.assign({}, now.options, { [key]: v }) });
        send(chosen + key, "set " + chosen + " " + key + " " + quote(v));
    }
    function reset() {
        const o = {}; for (const x of effect.options) o[x.key] = x.default;
        change(chosen, { options: o }); send("reset" + chosen, "reset " + chosen); send("state", "state");
    }
    function attempt(part) { send("try", "try " + chosen + (part ? " " + part : "")); trying = true; }
    property bool trying: false
    P5Support.DataSource {
        id: shell
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            const failed = data["exit code"] !== 0;
            if (source.indexOf("' state #") > 0) {
                // Not while more changes wait: they are newer than this
                if (!failed && !win.queue.length) try { const s = JSON.parse(data.stdout); win.known = s.effects; win.blur = s.blur; if (!win.rows.length) win.fill(s.groups); } catch (e) {}
            } else {
                if (source.indexOf("' state #") < 0) win.problem = failed ? (data.stderr.trim().split("\n").pop() || "That did not work.") : "";
            }
            if (source.indexOf("' try ") > 0) win.trying = false;
            win.running = "";
            win.next();
        }
    }
    onChosenChanged: problem = ""
    Component.onCompleted: {
        send("state", "state");
    }

    // "{Grab}" in a line is the keys that are chosen for it
    function told(line) { return (line || "").replace(/\{(\w+)\}/g, (all, key) => { const v = now.options && now.options[key] || ""; return v === "none" ? "(no keys chosen)" : v; }); }
    function setKey(id, keys) {
        change(chosen, { keys: Object.assign({}, now.keys, { [id]: keys }) });
        send("key" + id, "key " + chosen + " " + id + " " + quote(keys || "none")); send("state", "state");
    }
    component Words: Text { color: win.ink; font { family: win.face; pixelSize: win.seven ? 12 : 13 } }

    // ---- The list
    Rectangle {
        id: side
        visible: !win.single
        x: win.seven ? 14 : 20; y: 16; width: 208; height: parent.height - 32
        color: win.seven ? "white" : win.dark ? "#1e1e1f" : "white"
        border { width: 1; color: win.seven ? "#828790" : win.line }
        ListView {
            id: list
            anchors { fill: parent; margins: 1 }
            clip: true; model: win.rows; focus: true; keyNavigationEnabled: false; boundsBehavior: Flickable.StopAtBounds
            QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
            function step(way) {
                let i = win.rows.findIndex(r => r.id === win.chosen) + way;
                while (win.rows[i] && !win.rows[i].id) i += way;
                if (win.rows[i]) { win.chosen = win.rows[i].id; positionViewAtIndex(i, ListView.Contain); }
            }
            Keys.onUpPressed: step(-1)
            Keys.onDownPressed: step(1)
            Keys.onSpacePressed: if (win.now.there !== "missing") win.toggle(win.chosen, !win.now.on)
            delegate: Item {
                id: row
                required property var modelData
                readonly property bool head: !modelData.id
                readonly property bool mine: modelData.id === win.chosen
                width: list.width; height: head ? 28 : 24
                Rectangle {
                    anchors.fill: parent; visible: row.mine
                    radius: win.seven ? 2 : 0
                    border { width: win.seven ? 1 : 0; color: "#7da2ce" }
                    gradient: Gradient {
                        GradientStop { position: 0; color: win.seven ? "#dcebfc" : "#5b9bea" }
                        GradientStop { position: 1; color: win.seven ? "#c1dbfc" : "#2f73d0" }
                    }
                }
                Text {
                    visible: row.head; x: 8; anchors { bottom: parent.bottom; bottomMargin: 4 }
                    text: row.head ? (win.seven ? row.modelData.title : row.modelData.title.toUpperCase()) : ""
                    color: win.seven ? "#003399" : win.pale; font { family: win.face; pixelSize: win.seven ? 13 : 11; bold: !win.seven }
                }
                MouseArea { anchors.fill: parent; enabled: !row.head; onClicked: { list.forceActiveFocus(); win.chosen = row.modelData.id; } }
                QQC2.CheckBox {
                    id: tick
                    visible: !row.head; x: 10; anchors.verticalCenter: parent.verticalCenter
                    focusPolicy: Qt.NoFocus
                    enabled: !row.head && (win.known[row.modelData.id] || {}).there !== "missing" && win.known[row.modelData.id] !== undefined
                    Binding on checked { value: !row.head && (win.known[row.modelData.id] || {}).on === true }
                    onToggled: { win.chosen = row.modelData.id; win.toggle(row.modelData.id, checked); }
                    Accessible.name: row.modelData.name || ""
                }
                Words { visible: !row.head; x: 36; width: parent.width - 44; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: row.modelData.name || ""; color: row.mine && !win.seven ? "white" : win.ink }
            }
        }
    }

    // ---- The chosen one
    QQC2.ScrollView {
        id: scroll
        anchors { left: win.single ? parent.left : side.right; leftMargin: win.single ? 30 : 18; right: parent.right; rightMargin: 6; top: parent.top; topMargin: 16; bottom: parent.bottom; bottomMargin: 8 }
        contentWidth: availableWidth; clip: true
        Column {
            id: page
            width: scroll.availableWidth - 14
            spacing: 10
            Rectangle {
                width: parent.width; height: Math.round(Math.min(width * 0.6, Math.max(200, scroll.height * (win.single ? 0.44 : 0.56))))
                color: "black"; border { width: 1; color: win.seven ? "#828790" : win.dark ? "#0c0c0c" : "#8c8c8c" }
                EffectPreview {
                    id: preview
                    anchors { fill: parent; margins: 1 }
                    effect: win.chosen !== "saver" ? win.chosen : ["rain", "snow", "water", "fire", "cube"][win.shown.SaverKind] || "rain"; options: win.shown; look: win.look
                    playing: visible && win.visible
                    Accessible.role: Accessible.Animation
                    Accessible.name: win.effect ? "Preview of " + win.effect.name : "Preview"
                }
            }
            Item {
                width: parent.width; height: Math.max(words.height, tryIt.height)
                Column {
                    id: words
                    width: parent.width - tryIt.width - 16; spacing: 3
                    Text { text: win.effect ? win.effect.name : ""; color: win.seven ? "#003399" : win.ink; font { family: win.face; pixelSize: win.seven ? 16 : 15; bold: !win.seven } }
                    Words { width: parent.width; wrapMode: Text.Wrap; text: win.effect ? win.effect.about : "" }
                    Words { width: parent.width; wrapMode: Text.Wrap; color: win.pale; visible: text !== ""; text: win.effect ? win.told(win.effect.use) : "" }
                }
                QQC2.Button {
                    id: tryIt
                    anchors.right: parent.right
                    // Some only answer to your own hand; their line says how
                    readonly property bool can: !!win.effect && (!!win.effect.test || win.effect.plugin.startsWith("koroui_") && ["wobbly", "dodge"].indexOf(win.effect.id) < 0)
                    visible: can; text: win.trying ? "Playing…" : "Try It"
                    enabled: !win.trying && win.now.there === "yes"
                    onClicked: win.attempt("")
                }
            }
            Words {
                width: parent.width; wrapMode: Text.Wrap; visible: text !== ""
                color: win.seven || !win.dark ? "#a33a00" : "#ffb37a"
                text: win.problem || (win.now.there === "login" ? "New on this computer: it starts with your next login." : win.now.there === "missing" ? "Not compiled for this version of KWin yet. Open KoroUITalgias and finish the system part." : "")
            }
            Rectangle { width: parent.width; height: 1; color: win.line; visible: options.count + keys.count > 0 }
            QQC2.CheckBox {
                visible: win.single
                text: "Show a screen saver when nobody is there"
                enabled: win.known.saver !== undefined && win.now.there !== "missing"
                Binding on checked { value: win.now.on === true }
                onToggled: win.toggle("saver", checked)
            }
            Repeater {
                id: options
                model: win.effect && win.effect.options || []
                Item {
                    id: one
                    required property var modelData
                    readonly property var held: win.now.options && win.now.options[modelData.key] !== undefined ? win.now.options[modelData.key] : modelData.default
                    width: page.width; height: 28
                    Words { visible: one.modelData.type !== "bool"; width: 150; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: one.modelData.name + ":" }
                    Loader {
                        x: 158; width: parent.width - x; anchors.verticalCenter: parent.verticalCenter
                        sourceComponent: ({ bool: tickbox, number: slider, choice: menu })[one.modelData.type]
                    }
                    Component {
                        id: tickbox
                        QQC2.CheckBox { text: one.modelData.name; Binding on checked { value: one.held === true } onToggled: win.option(one.modelData.key, checked) }
                    }
                    Component {
                        id: slider
                        Row {
                            spacing: 10
                            QQC2.Slider {
                                id: knob
                                width: parent.width - 74
                                from: one.modelData.min; to: one.modelData.max; stepSize: one.modelData.step; snapMode: QQC2.Slider.SnapAlways
                                Binding on value { value: one.held; when: !knob.pressed }
                                onMoved: win.option(one.modelData.key, value)
                                Accessible.name: one.modelData.name
                            }
                            Words { anchors.verticalCenter: parent.verticalCenter; text: one.modelData.zero && one.held === 0 ? one.modelData.zero : one.held + one.modelData.unit }
                        }
                    }
                    Component {
                        id: menu
                        Row {
                            QQC2.ComboBox {
                                width: Math.min(220, parent.width)
                                model: one.modelData.choices; textRole: "name"; valueRole: "value"
                                Binding on currentIndex { value: one.modelData.choices.findIndex(c => c.value === one.held) }
                                onActivated: win.option(one.modelData.key, currentValue)
                                Accessible.name: one.modelData.name
                            }
                        }
                    }
                }
            }
            Words { visible: keys.count > 0; topPadding: 4; text: win.seven ? "Keyboard shortcuts" : "Shortcuts"; font.bold: !win.seven; color: win.seven ? "#003399" : win.ink }
            Repeater {
                id: keys
                model: win.effect && win.effect.keys || []
                Item {
                    id: press
                    required property var modelData
                    readonly property string held: win.now.keys && win.now.keys[modelData.id] || ""
                    width: page.width; height: 30
                    Words { width: 150; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: press.modelData.name + ":" }
                    KQC.KeySequenceItem {
                        id: catcher
                        x: 158; anchors.verticalCenter: parent.verticalCenter
                        multiKeyShortcutsAllowed: false
                        // "fx.py key" looks for others with the same keys and says so on this page
                        checkForConflictsAgainst: KQC.ShortcutType.None
                        Binding on keySequence { value: preview.keys(press.held) }
                        onKeySequenceModified: win.setKey(press.modelData.id, preview.spelled(keySequence))
                        Accessible.name: press.modelData.name
                    }
                }
            }
            Item {
                width: parent.width; height: 34
                QQC2.Button { visible: options.count + keys.count > 0; text: win.seven ? "Restore defaults" : "Use Defaults"; anchors.bottom: parent.bottom; onClicked: win.reset() }
                QQC2.Button { visible: win.app !== null; text: "All Effects…"; anchors { bottom: parent.bottom; right: parent.right } onClicked: win.app.effects() }
            }
        }
    }
}
