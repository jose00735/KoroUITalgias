// A window to try an effect on: qml6 Sample.qml -- open|minimize|dialog|stay SECONDS
import QtQuick
import QtQuick.Window

Window {
    id: win
    readonly property var args: Qt.application.arguments.slice(Qt.application.arguments.indexOf("--") + 1)
    readonly property string kind: args[0] || "open"
    width: 460; height: 300; visible: true; title: "Sample"
    color: scheme.window
    SystemPalette { id: scheme }
    Column {
        anchors { fill: parent; margins: 24 } spacing: 12
        Text { text: "A window to try it on"; font.pixelSize: 18; color: scheme.windowText }
        Repeater { model: [0.9, 0.7, 0.82, 0.55, 0.75, 0.4]; Rectangle { required property real modelData; width: parent.width * modelData; height: 12; radius: 6; color: scheme.windowText; opacity: 0.2 } }
    }
    Loader {
        active: win.kind === "dialog" && later.passed
        sourceComponent: Window { transientParent: win; modality: Qt.WindowModal; flags: Qt.Dialog; width: 320; height: 150; visible: true; title: "Dialog"; color: scheme.window; Text { anchors.centerIn: parent; text: "A dialog"; color: scheme.windowText } }
    }
    Timer { id: later; property bool passed; interval: 700; running: true; onTriggered: passed = true }
    Timer {
        interval: 1000 * (parseFloat(win.args[1]) || 2); running: true
        onTriggered: { if (win.kind === "minimize") { win.showMinimized(); end.start(); } else { win.close(); Qt.quit(); } }
    }
    Timer { id: end; interval: 1500; onTriggered: Qt.quit() }
}
