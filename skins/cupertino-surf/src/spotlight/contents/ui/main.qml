// Spotlight: a magnifier in the menu bar that opens a search field and a list of results by kind.
// The search itself is KRunner's, so it finds the same apps, files, settings and sums.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import org.kde.milou as Milou

PlasmoidItem {
    id: root
    preferredRepresentation: compactRepresentation
    readonly property bool dark: Kirigami.Theme.backgroundColor.hslLightness < 0.5
    toolTipMainText: ""
    toolTipSubText: ""
    hideOnWindowDeactivate: true
    Plasmoid.status: expanded ? PlasmaCore.Types.AcceptingInputStatus : PlasmaCore.Types.PassiveStatus

    P5Support.DataSource {
        id: shell
        engine: "executable"
        onNewData: (source, data) => { disconnectSource(source); if (source.startsWith(root.tool)) root.wobbly = String(data.stdout).trim() === "on"; }
    }
    property bool wobbly: false
    readonly property string tool: "sh -c '\"${XDG_DATA_HOME:-$HOME/.local/share}/cupertino-surf/wobbly.sh\" "
    function run(command) { root.expanded = false; shell.connectSource(command); }

    component Aqua: Gradient {
        GradientStop { position: 0; color: "#6483f8" }
        GradientStop { position: 1; color: "#254df0" }
    }

    compactRepresentation: Item {
        Layout.minimumWidth: 30
        Layout.preferredWidth: 30
        Rectangle { anchors.fill: parent; visible: root.expanded; gradient: Aqua {} }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: 16; height: 16
            source: root.expanded ? "cupertino-search-white" : "cupertino-search"
        }
        MouseArea {
            property bool was: false
            anchors.fill: parent
            onPressed: was = root.expanded
            onClicked: root.expanded = !was
        }
        Accessible.role: Accessible.Button
        Accessible.name: "Spotlight"
    }

    fullRepresentation: Item {
        id: panel
        readonly property int rowHeight: 24
        readonly property int side: 134
        readonly property bool typed: field.text.trim() !== ""
        readonly property int wanted: head.height + (typed ? list.contentHeight + (list.count ? 4 : 0) + foot.height : 0)
        Layout.preferredWidth: 470; Layout.minimumWidth: 470; Layout.maximumWidth: 470
        Layout.preferredHeight: wanted; Layout.minimumHeight: wanted; Layout.maximumHeight: wanted

        // list rows first, then the lines at the bottom
        property int footer: -1
        readonly property var wobblyWord: /^(wob|comp|jel|gel)/i
        readonly property bool asksWobbly: wobblyWord.test(field.text.trim())
        readonly property var lines: (asksWobbly ? ["wobbly"] : []).concat(["finder", "preferences"])
        function choose(step) {
            if (!typed) return;
            const total = list.count + lines.length;
            const now = footer < 0 ? list.currentIndex : list.count + footer;
            const next = (now + step + total) % total;
            if (next < list.count) { footer = -1; list.currentIndex = next; } else { footer = next - list.count; }
        }
        function category(step) {
            let i = list.currentIndex;
            const kind = r => r === 0 ? "" : list.kindAt(r);
            const from = kind(i);
            do { i += step; } while (i > 0 && i < list.count && kind(i) === from);
            while (step < 0 && i > 1 && kind(i - 1) === kind(i)) --i;
            if (i >= 0 && i < list.count) { footer = -1; list.currentIndex = i; }
        }
        function open(reveal) {
            if (lines[footer] === "wobbly") return shell.connectSource(root.tool + "toggle'");
            if (lines[footer] === "finder") return showAll();
            if (lines[footer] === "preferences") return root.run("kcmshell6 kcm_plasmasearch");
            if (list.count === 0 || results.querying && list.currentIndex < 0) { pending = true; return; }
            const index = results.index(Math.max(0, list.currentIndex), 0);
            if (reveal && list.currentItem && list.currentItem.actions && list.currentItem.actions.length) results.runAction(index, 0);
            else if (!results.run(index)) return;
            root.expanded = false;
        }
        function showAll() {
            const query = JSON.stringify({ searchString: field.text.trim() });
            root.run("dolphin 'baloosearch:/?json=" + encodeURIComponent(query).replace(/'/g, "%27") + "'");
        }
        property bool pending: false      // Return was pressed before the first result came in

        Connections {
            target: root
            function onExpandedChanged() {
                if (root.expanded) { shell.connectSource(root.tool + "show'"); field.forceActiveFocus(); field.selectAll(); } else { field.text = ""; panel.footer = -1; panel.pending = false; }
            }
        }
        Component.onCompleted: field.forceActiveFocus()

        Rectangle {
            id: head
            width: parent.width; height: 36; radius: 4
            gradient: Aqua {}
            Text {
                x: 12; anchors.verticalCenter: parent.verticalCenter
                text: "Spotlight"
                color: "white"; font.pixelSize: 14; font.weight: Font.DemiBold
            }
            Rectangle {
                anchors { left: parent.left; leftMargin: 100; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                height: 23; radius: height / 2
                color: "white"; border { width: 1; color: "#5a2a4a9a" }
                Rectangle { x: 10; y: 1; width: parent.width - 20; height: 1; color: "#33000000" }
                TextInput {
                    id: field
                    anchors { fill: parent; leftMargin: 12; rightMargin: 26 }
                    verticalAlignment: TextInput.AlignVCenter
                    color: "#111"; font.pixelSize: 13; selectByMouse: true; clip: true
                    selectionColor: "#b5d5ff"; selectedTextColor: "#111"
                    focus: true
                    Accessible.name: "Spotlight search"
                    onTextChanged: { panel.footer = panel.wobblyWord.test(text.trim()) ? 0 : -1; panel.pending = false; list.currentIndex = 0; }
                    Keys.onPressed: event => {
                        const jump = event.modifiers & (Qt.ControlModifier | Qt.MetaModifier);
                        event.accepted = true;
                        if (event.key === Qt.Key_Down) jump ? panel.category(1) : panel.choose(1);
                        else if (event.key === Qt.Key_Up) jump ? panel.category(-1) : panel.choose(-1);
                        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) panel.open(jump);
                        else if (event.key === Qt.Key_Escape) { if (text) text = ""; else root.expanded = false; }
                        else event.accepted = false;
                    }
                }
                Rectangle {
                    visible: panel.typed && !results.querying
                    anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
                    width: 14; height: 14; radius: 7
                    color: clear.pressed ? "#6b6b6b" : "#9b9b9b"
                    Text { anchors.centerIn: parent; text: "×"; color: "white"; font { pixelSize: 13; bold: true } }
                    MouseArea { id: clear; anchors { fill: parent; margins: -4 } onClicked: { field.text = ""; field.forceActiveFocus(); } }
                }
                Item {
                    // Twelve gray spokes while it is still looking
                    visible: panel.typed && results.querying
                    anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
                    width: 14; height: 14
                    Repeater {
                        model: 12
                        Rectangle { required property int index; x: 6.4; y: 0; width: 1.4; height: 4; radius: 0.7; color: "#444"; opacity: 0.15 + 0.7 * index / 12
                            transform: Rotation { origin.x: 0.7; origin.y: 7; angle: index * 30 } }
                    }
                    RotationAnimator on rotation { running: root.expanded && results.querying; from: 0; to: 360; duration: 900; loops: Animation.Infinite }
                }
            }
        }

        ListView {
            id: list
            function kindAt(row) { return results.data(results.index(row, 0), list.kindRole) || ""; }
            property int kindRole: 0
            y: head.height + 4
            width: parent.width; height: contentHeight
            visible: panel.typed
            interactive: false
            highlightFollowsCurrentItem: false
            section.property: "category"
            section.criteria: ViewSection.FullString
            model: Milou.ResultsModel {
                id: results
                queryString: field.text.trim()
                limit: 16
                onQueryStringChangeRequested: (text, position) => { field.text = text; field.cursorPosition = position; }
            }
            onCountChanged: {
                if (currentIndex < 0 && count) currentIndex = 0;
                if (panel.pending && count) { panel.pending = false; Qt.callLater(panel.open, false); }
            }
            Component.onCompleted: { const names = results.roleNames ? results.roleNames() : {}; for (const r in names) if (String(names[r]) === "category") kindRole = Number(r); }
            delegate: Item {
                id: row
                required property int index
                required property var model
                required property var actions
                readonly property bool chosen: ListView.isCurrentItem && panel.footer < 0
                readonly property string kind: index === 0 ? "Top Hit" : (index === 1 || ListView.section !== ListView.previousSection) ? row.rename(ListView.section) : ""
                function rename(name) { return ({ "System Settings": "System Preferences", "Files": "Documents", "Command Line": "Commands", "System Information": "Computer", "Global Shortcuts": "Shortcuts", "Software Center": "App Store" })[name] || name; }
                width: list.width; height: panel.rowHeight
                Rectangle { visible: row.kind !== "" && row.index > 0; width: parent.width; height: 1; color: root.dark ? "#24ffffff" : "#1f000000" }
                Rectangle { anchors.fill: parent; visible: row.chosen; gradient: Aqua {} }
                Text {
                    width: panel.side - 12; height: parent.height
                    horizontalAlignment: Text.AlignRight; verticalAlignment: Text.AlignVCenter
                    text: row.kind; elide: Text.ElideRight
                    font.pixelSize: 12
                    color: row.chosen ? "white" : root.dark ? "#a6a6a8" : "#6e6e6e"
                }
                Kirigami.Icon { x: panel.side; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; source: row.model.decoration }
                Text {
                    id: name
                    x: panel.side + 25; height: parent.height
                    width: Math.min(implicitWidth, parent.width - x - 10)
                    verticalAlignment: Text.AlignVCenter
                    text: String(row.model.display).replace(/\n/g, " "); textFormat: Text.PlainText; elide: Text.ElideMiddle
                    font.pixelSize: 13; font.weight: row.index === 0 ? Font.DemiBold : Font.Normal
                    color: row.chosen ? "white" : root.dark ? "#f0f0f0" : "#141414"
                }
                Text {
                    x: name.x + name.width + 8; height: parent.height
                    width: parent.width - x - 10
                    visible: width > 60
                    verticalAlignment: Text.AlignVCenter
                    text: String(row.model.subtext || "").replace(/\n/g, " "); textFormat: Text.PlainText; elide: Text.ElideMiddle
                    font.pixelSize: 11
                    color: row.chosen ? "#dfe7ff" : "#8a8a8a"
                }
                MouseArea {
                    anchors.fill: parent; hoverEnabled: true
                    // Only a real movement selects, so results that appear under a resting pointer do not
                    property point last: Qt.point(-1, -1)
                    onPositionChanged: event => { const p = mapToGlobal(event.x, event.y); if (last.x >= 0 && (p.x !== last.x || p.y !== last.y)) { panel.footer = -1; list.currentIndex = row.index; } last = p; }
                    onClicked: event => { panel.footer = -1; list.currentIndex = row.index; panel.open(event.modifiers & (Qt.ControlModifier | Qt.MetaModifier)); }
                }
                Accessible.role: Accessible.ListItem
                Accessible.name: name.text
            }
        }
        Column {
            id: foot
            anchors { top: list.bottom; topMargin: list.count ? 4 : 0 }
            width: parent.width
            visible: panel.typed
            Repeater {
                model: panel.lines
                Item {
                    id: line
                    required property int index
                    required property string modelData
                    readonly property bool chosen: panel.footer === index
                    width: foot.width; height: panel.rowHeight + 2
                    Rectangle { width: parent.width; height: 1; color: root.dark ? "#24ffffff" : "#1f000000" }
                    Rectangle { anchors { fill: parent; topMargin: 1 } visible: line.chosen; gradient: Aqua {} }
                    Text { x: panel.side; height: parent.height; verticalAlignment: Text.AlignVCenter; text: ({ wobbly: "Wobbly Windows", finder: list.count || results.querying ? "Show All in Finder…" : "No Results. Search in Finder…", preferences: "Spotlight Preferences…" })[line.modelData]; font.pixelSize: 13; color: line.chosen ? "white" : root.dark ? "#f0f0f0" : "#141414" }
                    // The switch of a Mac: green, with a round knob
                    Rectangle {
                        visible: line.modelData === "wobbly"
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        width: 34; height: 18; radius: 9
                        color: root.wobbly ? "#4cd564" : root.dark ? "#5a5a5c" : "#d4d4d4"; border { width: 1; color: "#30000000" }
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Rectangle { x: root.wobbly ? 17 : 1; y: 1; width: 16; height: 16; radius: 8; color: "white"; border { width: 1; color: "#30000000" } Behavior on x { NumberAnimation { duration: 120 } } }
                        Accessible.role: Accessible.CheckBox
                        Accessible.name: "Wobbly Windows"
                    }
                    MouseArea { anchors.fill: parent; hoverEnabled: true; onPositionChanged: panel.footer = line.index; onClicked: { panel.footer = line.index; panel.open(false); } }
                }
            }
        }
    }
}
