// The Downloads stack, opened: the newest files fan out from the dock in a curve
import QtQuick
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell

Window {
    id: fan
    required property var dock
    property Item visualParent
    property real center: width / 2    // of the stack in the dock
    property real open: 0
    property int chosen: -1
    property var files: []
    readonly property int size: Math.round(dock.base * 0.95)
    readonly property int step: size + 12
    readonly property int rows: files.length + 1    // the last one opens the folder
    transientParent: null
    flags: Qt.FramelessWindowHint
    color: "transparent"
    screen: Application.screens.find(s => s.name === dock.Screen.name) || Application.screens[0]
    width: screen.width; height: screen.height
    LayerShell.Window.scope: "dock"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive

    Behavior on open { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    Timer { id: gone; interval: 270; onTriggered: fan.visible = false }
    function toggle(at) {
        if (visible) return leave();
        gone.stop();
        center = width / 2 + at;
        files = dock.downloads.slice(0, Math.max(1, Math.min(9, Math.floor((height * 0.85 - dock.panelHeight) / step) - 1)));
        chosen = -1; visible = true;
        Qt.callLater(() => { open = 1; keys.forceActiveFocus(); });
    }
    function leave() { open = 0; gone.restart(); }
    function use(i) {
        if (i >= 0 && i < files.length) Qt.openUrlExternally(files[i].url); else if (i === files.length) dock.openDownloads(); else return;
        leave();
    }
    Item {
        id: keys
        focus: true
        Keys.onEscapePressed: fan.leave()
        Keys.onUpPressed: fan.chosen = Math.min(fan.rows - 1, fan.chosen + 1)
        Keys.onDownPressed: fan.chosen = Math.max(0, fan.chosen - 1)
        Keys.onReturnPressed: fan.use(fan.chosen)
        Keys.onEnterPressed: fan.use(fan.chosen)
    }
    onActiveChanged: if (!active && visible && open === 1) leave()
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: fan.leave() }

    Repeater {
        model: fan.visible ? fan.rows : 0
        Item {
            id: entry
            required property int index
            readonly property bool folder: index === fan.files.length
            readonly property var file: folder ? null : fan.files[index]
            readonly property real bend: Math.pow((index + 0.6) / 10, 2)
            width: fan.size; height: fan.size
            x: fan.center - width / 2 + bend * fan.size * 1.9 * fan.open
            y: fan.height - fan.dock.panelHeight * 0.9 - height - (fan.step * index + 14) * fan.open + (1 - fan.open) * height * 0.8
            z: fan.rows - index
            rotation: 11 * bend * 1.6 * fan.open
            scale: 0.8 + 0.2 * fan.open
            opacity: Math.min(1, fan.open * 2.5)
            FileIcon { anchors.fill: parent; visible: !entry.folder; file: entry.file ?? { url: "", type: "" } }
            Rectangle {
                visible: entry.folder
                anchors.centerIn: parent; width: parent.width * 0.72; height: width; radius: width / 2
                color: "#c0202020"; border { width: 2; color: "#e0ffffff" }
                Kirigami.Icon { anchors.centerIn: parent; width: parent.width * 0.5; height: width; source: "go-next"; isMask: true; color: "white" }
            }
            Rectangle {
                anchors { right: parent.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                width: Math.min(label.implicitWidth, 300) + 22; height: 25; radius: 12.5
                color: fan.chosen === entry.index ? "#2f6fdb" : "#d0202020"
                Text {
                    id: label
                    anchors.centerIn: parent; width: Math.min(implicitWidth, 300)
                    text: entry.folder ? "Open in Finder" : entry.file.name
                    textFormat: Text.PlainText; elide: Text.ElideMiddle
                    color: "white"; font { pixelSize: 13; weight: Font.Medium }
                }
            }
            MouseArea {
                x: -Math.min(label.implicitWidth, 300) - 34; width: parent.width - x; height: parent.height
                hoverEnabled: true
                onEntered: fan.chosen = entry.index
                onClicked: fan.use(entry.index)
            }
            Accessible.role: Accessible.Button
            Accessible.name: label.text
        }
    }
}
