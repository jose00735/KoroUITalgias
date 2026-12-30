// What Spotlight is on the Mac skin, as Windows 7 would have made it: one sheet of Aero glass in the middle of the screen.
// The search itself is KRunner's. Opens with Meta+Space or the magnifier on the taskbar.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import org.kde.milou as Milou

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    toolTipMainText: ""
    toolTipSubText: ""
    property bool open: false
    property bool wobbly: false
    readonly property string tool: "sh -c '\"${XDG_DATA_HOME:-$HOME/.local/share}/koroui-seven/wobbly.sh\" "

    P5Support.DataSource {
        id: shell
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            if (source.startsWith(root.tool)) root.wobbly = String(data.stdout).trim() === "on";
        }
    }
    function run(command) { open = false; shell.connectSource(command); }
    Connections {
        target: Plasmoid
        function onActivated() { root.open = !root.open; }
    }

    // Black on glass, readable over anything, as in title bars
    component Words: Text {
        color: "#0a1626"; style: Text.Outline; styleColor: "#50ffffff"
        textFormat: Text.PlainText; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
        font { family: "Segoe UI"; pixelSize: 13 }
    }
    // The selected row of Explorer, on glass
    component Chosen: Rectangle {
        radius: 3; border { width: 1; color: "#c06f98c9" }
        gradient: Gradient { GradientStop { position: 0; color: "#b0f0f8ff" } GradientStop { position: 1; color: "#a094c4ee" } }
        Rectangle { anchors { fill: parent; margins: 1 } radius: 2; color: "transparent"; border { width: 1; color: "#a0ffffff" } }
    }

    fullRepresentation: Item {
        id: button
        Layout.minimumWidth: 34; Layout.preferredWidth: 34; Layout.maximumWidth: 34
        Rectangle {
            anchors { fill: parent; margins: 3 }
            visible: touch.containsMouse || root.open
            radius: 3; color: root.open ? "#30000000" : "#30ffffff"; border { width: 1; color: "#70ffffff" }
        }
        Canvas { // a white magnifier with a dark rim, like the other symbols of the taskbar
            anchors.centerIn: parent
            width: 18; height: 18
            onPaint: {
                const c = getContext("2d");
                c.reset(); c.lineCap = "round";
                for (const [ink, wide] of [["rgba(20,40,63,0.75)", 4.4], ["#ffffff", 2.2]]) {
                    c.strokeStyle = ink; c.lineWidth = wide;
                    c.beginPath(); c.arc(7.5, 7.5, 4.6, 0, 7); c.stroke();
                    c.beginPath(); c.moveTo(11, 11); c.lineTo(15.2, 15.2); c.stroke();
                }
            }
        }
        MouseArea {
            id: touch
            anchors.fill: parent; hoverEnabled: true
            onPressed: if (Date.now() - sheet.closedAt > 250) root.open = !root.open
        }
        Accessible.role: Accessible.Button
        Accessible.name: "Search"
        Accessible.onPressAction: root.open = !root.open

        PlasmaCore.Dialog {
            id: sheet
            property double closedAt: 0
            readonly property rect area: Plasmoid.containment ? Plasmoid.containment.screenGeometry : Qt.rect(0, 0, 1280, 800)
            location: PlasmaCore.Types.Floating
            flags: Qt.WindowStaysOnTopHint
            hideOnWindowDeactivate: true
            backgroundHints: PlasmaCore.Dialog.SolidBackground
            // In the middle, and at a fixed height, so the field stays where it is while results come in
            x: area.x + Math.round((area.width - width) / 2)
            y: area.y + Math.round(area.height * 0.2)
            visible: root.open
            onVisibleChanged: {
                if (visible) { panel.begin(); requestActivate(); shell.connectSource(root.tool + "show'"); } else { closedAt = Date.now(); root.open = false; }
                Plasmoid.status = visible ? PlasmaCore.Types.RequiresAttentionStatus : PlasmaCore.Types.PassiveStatus;
            }
            mainItem: FocusScope {
                id: panel
                readonly property bool typed: field.text.trim() !== ""
                readonly property var wobblyWord: /^(wob|comp|jel|gel)/i
                readonly property bool asksWobbly: wobblyWord.test(field.text.trim())
                readonly property var lines: (asksWobbly ? ["wobbly"] : []).concat(typed ? ["files"] : [])
                property int line: -1               // which of these is selected; -1: one of the results
                property bool pending: false        // Return was pressed before the first result came in
                width: 560
                height: 52 + (typed ? list.contentHeight + lines.length * 34 + 14 : 0)

                function begin() { field.text = ""; line = -1; pending = false; field.forceActiveFocus(); }
                function choose(step) {
                    const total = list.count + lines.length;
                    if (!total) return;
                    const next = ((line < 0 ? list.currentIndex : list.count + line) + step + total) % total;
                    if (next < list.count) { line = -1; list.currentIndex = next; } else line = next - list.count;
                }
                function start() {
                    if (line >= 0) {
                        if (lines[line] === "wobbly") shell.connectSource(root.tool + "toggle'");
                        else root.run("dolphin 'baloosearch:/?json=" + encodeURIComponent(JSON.stringify({ searchString: field.text.trim() })).replace(/'/g, "%27") + "'");
                        return;
                    }
                    if (list.count === 0) { pending = true; return; }
                    if (results.run(results.index(Math.max(0, list.currentIndex), 0))) root.open = false;
                }

                // The field: white glass with an inner shadow
                Rectangle {
                    x: 4; y: 6; width: parent.width - 8; height: 40; radius: 4
                    border { width: 1; color: field.activeFocus ? "#c05c9bd6" : "#90455a70" }
                    gradient: Gradient { GradientStop { position: 0; color: "#a8ffffff" } GradientStop { position: 1; color: "#70e6f2fd" } }
                    Rectangle { x: 2; y: 1; width: parent.width - 4; height: 1; color: "#40000000" }
                    Kirigami.Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; source: "system-search" }
                    TextInput {
                        id: field
                        anchors { fill: parent; leftMargin: 42; rightMargin: 12 }
                        verticalAlignment: TextInput.AlignVCenter
                        color: "#0a1626"; selectionColor: "#3399ff"; selectedTextColor: "white"
                        font { family: "Segoe UI"; pixelSize: 19 }
                        selectByMouse: true; clip: true; focus: true
                        Accessible.name: "Search programs and files"
                        onTextChanged: { panel.pending = false; list.currentIndex = 0; panel.line = panel.wobblyWord.test(text.trim()) ? 0 : -1; }
                        Keys.onPressed: event => {
                            event.accepted = true;
                            if (event.key === Qt.Key_Down) panel.choose(1);
                            else if (event.key === Qt.Key_Up) panel.choose(-1);
                            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) panel.start();
                            else if (event.key === Qt.Key_Escape) { if (text) text = ""; else root.open = false; }
                            else event.accepted = false;
                        }
                        Text {
                            anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                            visible: !field.text; text: "Search programs and files"
                            color: "#a0304256"; font { family: "Segoe UI"; pixelSize: 17; italic: true }
                        }
                    }
                }
                // The white breath that Aero puts behind words on glass
                Rectangle {
                    visible: panel.typed
                    x: 4; y: 50; width: parent.width - 8; height: parent.height - 54; radius: 4
                    gradient: Gradient { GradientStop { position: 0; color: "#a8ffffff" } GradientStop { position: 1; color: "#80eaf4ff" } }
                    border { width: 1; color: "#60ffffff" }
                }
                ListView {
                    id: list
                    x: 4; y: 52; width: parent.width - 8; height: contentHeight
                    visible: panel.typed
                    interactive: false; highlightFollowsCurrentItem: false
                    section.property: "category"
                    model: Milou.ResultsModel {
                        id: results
                        queryString: field.text.trim()
                        limit: 12
                        onQueryStringChangeRequested: (text, position) => { field.text = text; field.cursorPosition = position; }
                    }
                    onCountChanged: {
                        if (currentIndex < 0 && count) currentIndex = 0;
                        if (panel.pending && count) { panel.pending = false; Qt.callLater(panel.start); }
                    }
                    delegate: Item {
                        id: row
                        required property int index
                        required property var model
                        readonly property string heading: ListView.section !== ListView.previousSection || index === 0 ? ListView.section : ""
                        width: list.width; height: (heading ? 22 : 0) + 34
                        Words { visible: row.heading !== ""; x: 8; height: 22; text: row.heading; color: "#003a7a"; font.pixelSize: 12 }
                        Rectangle { visible: row.heading !== ""; x: 14 + row.children[0].implicitWidth; y: 11; width: Math.max(0, parent.width - x - 8); height: 1; color: "#50ffffff" }
                        Item {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 34
                            Chosen { anchors { fill: parent; margins: 1 } visible: row.ListView.isCurrentItem && panel.line < 0 }
                            Kirigami.Icon { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 24; height: 24; source: row.model.decoration }
                            Words { id: name; x: 42; height: parent.height; width: Math.min(implicitWidth, parent.width - x - 10); text: String(row.model.display).replace(/\n/g, " "); font.pixelSize: 14 }
                            Words { x: name.x + name.width + 10; height: parent.height; width: parent.width - x - 10; visible: width > 60; text: String(row.model.subtext || "").replace(/\n/g, " "); font.pixelSize: 12; color: "#33475e" }
                            MouseArea {
                                anchors.fill: parent; hoverEnabled: true
                                // Only a real movement selects, so results that appear under a resting pointer do not
                                property point last: Qt.point(-1, -1)
                                onPositionChanged: event => { const p = mapToGlobal(event.x, event.y); if (last.x >= 0 && (p.x !== last.x || p.y !== last.y)) { panel.line = -1; list.currentIndex = row.index; } last = p; }
                                onClicked: { panel.line = -1; list.currentIndex = row.index; panel.start(); }
                            }
                        }
                        Accessible.role: Accessible.ListItem
                        Accessible.name: name.text
                    }
                }
                Column {
                    x: 4; y: 52 + list.contentHeight + 6; width: parent.width - 8
                    visible: panel.typed
                    Rectangle { width: parent.width; height: 1; color: "#60ffffff" }
                    Repeater {
                        model: panel.lines
                        Item {
                            id: extra
                            required property int index
                            required property string modelData
                            width: parent.width; height: 34
                            Chosen { anchors { fill: parent; margins: 1 } visible: panel.line === extra.index }
                            Kirigami.Icon { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 24; height: 24; source: extra.modelData === "wobbly" ? "preferences-system-windows" : "system-search" }
                            Words { x: 42; height: parent.height; text: extra.modelData === "wobbly" ? "Wobbly windows" : "See more results in Explorer"; font.pixelSize: 14 }
                            Rectangle {
                                visible: extra.modelData === "wobbly"
                                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                width: 46; height: 20; radius: 3; border { width: 1; color: "#80304860" }
                                gradient: Gradient { GradientStop { position: 0; color: root.wobbly ? "#79e07f" : "#d8e2ea" } GradientStop { position: 0.5; color: root.wobbly ? "#06b025" : "#b4c2ce" } GradientStop { position: 1; color: root.wobbly ? "#4fd967" : "#d0dbe4" } }
                                Text { anchors.centerIn: parent; text: root.wobbly ? "On" : "Off"; color: root.wobbly ? "white" : "#26384a"; font { family: "Segoe UI"; pixelSize: 12; weight: Font.DemiBold } }
                            }
                            MouseArea { anchors.fill: parent; hoverEnabled: true; onPositionChanged: panel.line = extra.index; onClicked: { panel.line = extra.index; panel.start(); } }
                            Accessible.role: extra.modelData === "wobbly" ? Accessible.CheckBox : Accessible.Button
                            Accessible.name: extra.modelData === "wobbly" ? "Wobbly windows, " + (root.wobbly ? "on" : "off") : "See more results in Explorer"
                        }
                    }
                }
            }
        }
    }
}
