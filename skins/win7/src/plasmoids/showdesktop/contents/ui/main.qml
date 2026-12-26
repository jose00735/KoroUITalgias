// The strip at the very end of the taskbar.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    toolTipMainText: "Show desktop"
    toolTipSubText: ""
    P5Support.DataSource { id: shell; engine: "executable"; onNewData: (source, data) => disconnectSource(source) }
    function toggle() { shell.connectSource("busctl --user call org.kde.kglobalaccel /component/kwin org.kde.kglobalaccel.Component invokeShortcut s 'Show Desktop'"); }
    Connections { target: Plasmoid; function onActivated() { root.toggle(); } }
    fullRepresentation: Item {
        Layout.minimumWidth: 14; Layout.preferredWidth: 14; Layout.maximumWidth: 14
        Rectangle {
            id: strip
            anchors { fill: parent; topMargin: 1 }
            border { width: 1; color: "#80101c30" }
            readonly property real glow: touch.pressed ? 0.10 : touch.containsMouse ? 0.62 : 0.26
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.9 * strip.glow + 0.1) }
                GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.5 * strip.glow) }
                GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0.8 * strip.glow) }
            }
            Rectangle { anchors { fill: parent; margins: 1 } color: "transparent"; border { width: 1; color: "#70ffffff" } }
        }
        MouseArea { id: touch; anchors.fill: parent; hoverEnabled: true; onClicked: root.toggle() }
        Accessible.role: Accessible.Button
        Accessible.name: "Show desktop"
        Accessible.onPressAction: root.toggle()
    }
}
