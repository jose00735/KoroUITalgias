// The two halves of "Desktop & Screen Saver"
import QtQuick

Rectangle {
    id: win
    SystemPalette { id: scheme }
    readonly property bool dark: scheme.window.hslLightness < 0.5
    function tone(light, night) { return dark ? night : light; }
    color: tone("#ededed", "#29292a")
    Row {
        anchors.centerIn: parent
        spacing: -1
        Repeater {
            model: [["Desktop", "kcm_wallpaper"], ["Screen Saver", "saver"]]
            Rectangle {
                id: tab
                required property var modelData
                readonly property bool chosen: prefs.page === modelData[1]
                width: 120; height: 22; radius: 4
                border { width: 1; color: win.tone("#8c8c8c", "#161617") }
                gradient: Gradient {
                    GradientStop { position: 0; color: tab.chosen ? win.tone("#7d7d7d", "#8f8f92") : hit.pressed ? win.tone("#c4c4c4", "#3c3c3e") : win.tone("#fdfdfd", "#6a6a6c") }
                    GradientStop { position: 1; color: tab.chosen ? win.tone("#686868", "#7c7c80") : hit.pressed ? win.tone("#b2b2b2", "#343436") : win.tone("#dcdcdc", "#525254") }
                }
                Text { anchors.centerIn: parent; text: tab.modelData[0]; font.pixelSize: 12; color: tab.chosen ? "white" : win.tone("#333", "#ececec") }
                // Later: this strip goes away with the page
                MouseArea { id: hit; anchors.fill: parent; onClicked: if (!tab.chosen) Qt.callLater(prefs.open, tab.modelData[1]) }
                Accessible.role: Accessible.PageTab
                Accessible.name: modelData[0]
            }
        }
    }
}
