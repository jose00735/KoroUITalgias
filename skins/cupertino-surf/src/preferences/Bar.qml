// The toolbar of System Preferences: Back, Forward, Show All, light or dark, search. It carries on the title bar's gradient.
import QtQuick
import org.kde.kirigami as Kirigami

Rectangle {
    id: win
    SystemPalette { id: scheme }
    readonly property bool active: prefs.front
    readonly property bool dark: scheme.window.hslLightness < 0.5
    function tone(light, night) { return dark ? night : light; }

    // The small bevelled buttons and the pill-shaped search field of 2013 toolbars
    component Bevel: Rectangle {
        id: bevel
        property alias text: label.text
        property bool usable: true
        property bool small: false
        signal clicked()
        height: 22; radius: 4
        border { width: 1; color: win.tone("#8c8c8c", "#161617") }
        property bool chosen: false
        gradient: Gradient {
            GradientStop { position: 0; color: bevel.chosen ? win.tone("#7d7d7d", "#8f8f92") : hit.pressed && bevel.usable ? win.tone("#c4c4c4", "#3c3c3e") : win.tone("#fdfdfd", "#6a6a6c") }
            GradientStop { position: 1; color: bevel.chosen ? win.tone("#686868", "#7c7c80") : hit.pressed && bevel.usable ? win.tone("#b2b2b2", "#343436") : win.tone("#dcdcdc", "#525254") }
        }
        Text { id: label; anchors.centerIn: parent; font.pixelSize: bevel.small ? 9 : 12; color: bevel.chosen ? "white" : bevel.usable ? win.tone("#333", "#ececec") : win.tone("#a4a4a4", "#8a8a8c") }
        MouseArea { id: hit; anchors.fill: parent; enabled: bevel.usable; onClicked: bevel.clicked() }
        Accessible.role: Accessible.Button
        Accessible.name: text
    }
    Rectangle {
        id: bar
        width: parent.width
        height: 38
        // Carries on the title bar's gradient
        gradient: Gradient {
            GradientStop { position: 0; color: win.active ? win.tone("#d0d0d0", "#323232") : win.tone("#f0f0f0", "#3b3b3b") }
            GradientStop { position: 1; color: win.active ? win.tone("#b0b0b0", "#292929") : win.tone("#e8e8e8", "#393939") }
        }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: win.active ? win.tone("#6e6e6e", "#101010") : win.tone("#b4b4b4", "#1a1a1a") }
        Row {
            x: 9; y: 6; spacing: -1
            Bevel { width: 27; text: "◀"; small: true; usable: prefs.canBack; onClicked: prefs.back(); Accessible.name: "Back" }
            Bevel { width: 27; text: "▶"; small: true; usable: prefs.canForward; onClicked: prefs.forward(); Accessible.name: "Forward" }
        }
        Bevel { x: 71; y: 6; width: 72; text: "Show All"; usable: prefs.page !== "" || prefs.all || search.text !== ""; onClicked: { search.clear(); prefs.search = ""; prefs.home(); } }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 6; spacing: -1; visible: prefs.page === ""
            Bevel { width: 64; text: "Light"; chosen: !win.dark; onClicked: prefs.mode("light"); Accessible.description: "Light appearance" }
            Bevel { width: 64; text: "Dark"; chosen: win.dark; onClicked: prefs.mode("dark"); Accessible.description: "Dark appearance" }
        }
        Rectangle {
            color: win.tone("white", "#1e1e1f")
            anchors { right: parent.right; rightMargin: 9 }
            y: 6; width: 164; height: 22; radius: 11
            border { width: search.activeFocus ? 2 : 1; color: search.activeFocus ? "#76a7e6" : win.tone("#8c8c8c", "#5a5a5c") }
            Kirigami.Icon { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; source: "cupertino-search" }
            TextInput {
                id: search
                anchors { fill: parent; leftMargin: 25; rightMargin: 22 }
                verticalAlignment: TextInput.AlignVCenter
                font.pixelSize: 12; color: win.tone("#222", "#e8e8e8"); clip: true; selectByMouse: true
                focus: true
                Keys.onEscapePressed: clear()
                Keys.onReturnPressed: prefs.enter()
                onTextEdited: { if (prefs.page !== "") { const t = text; prefs.home(); text = t; } prefs.search = text; }
                Connections { target: prefs; function onSearched() { if (search.text !== prefs.search) search.text = prefs.search; } }
                Accessible.name: "Search"
            }
            Rectangle {
                visible: search.text !== ""
                anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
                width: 13; height: 13; radius: 7; color: "#9b9b9b"
                Text { anchors.centerIn: parent; text: "×"; color: "white"; font { pixelSize: 12; bold: true } }
                MouseArea { anchors.fill: parent; onClicked: { search.clear(); prefs.search = ""; } }
            }
        }
    }
}
