// CPU, memory and graphics card. The measuring is here; Face.qml, the looks, comes from the skin.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.ksysguard.sensors as Sensors

PlasmoidItem {
    id: root
    readonly property bool inPanel: Plasmoid.formFactor === PlasmaCore.Types.Horizontal || Plasmoid.formFactor === PlasmaCore.Types.Vertical
    preferredRepresentation: inPanel ? compactRepresentation : fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    toolTipMainText: "CPU " + cpu.shown + ", RAM " + ram.shown + ", GPU " + gpu.shown
    toolTipSubText: ""

    component Meter: QtObject {
        id: meter
        property string name
        property alias key: sensor.sensorId
        property alias extraKey: extraSensor.sensorId
        readonly property bool known: sensor.value !== undefined && !isNaN(Number(sensor.value))
        readonly property real load: known ? Math.max(0, Math.min(1, Number(sensor.value) / 100)) : 0
        readonly property string shown: known ? Math.round(load * 100) + "%" : "–"
        readonly property string more: extraSensor.formattedValue || ""
        property var past: []            // the last minute, newest last
        readonly property Sensors.Sensor sensor: Sensors.Sensor { id: sensor; updateRateLimit: 1000 }
        readonly property Sensors.Sensor extra: Sensors.Sensor { id: extraSensor; updateRateLimit: 2000 }
        function note() { past = past.concat(load).slice(-60); }
    }
    readonly property Meter cpu: Meter { name: "CPU"; key: "cpu/all/usage"; extraKey: "cpu/all/averageTemperature" }
    readonly property Meter ram: Meter { name: "RAM"; key: "memory/physical/usedPercent"; extraKey: "memory/physical/used" }
    readonly property Meter gpu: Meter { name: "GPU"; key: "gpu/all/usage"; extraKey: "gpu/gpu0/temperature" }
    readonly property var meters: [cpu, ram, gpu]
    Timer { interval: 1000; running: root.visible; repeat: true; onTriggered: root.meters.forEach(m => m.note()) }

    P5Support.DataSource { id: shell; engine: "executable"; onNewData: (source, data) => disconnectSource(source) }
    function details() { shell.connectSource("plasma-systemmonitor"); }

    compactRepresentation: Item {
        Layout.minimumWidth: 40; Layout.preferredWidth: 40
        Row {
            anchors.centerIn: parent
            spacing: 3
            Repeater {
                model: root.meters
                delegate: Rectangle {
                    id: bar
                    required property var modelData
                    width: 8; height: Math.min(28, root.height - 8); radius: 2
                    color: "#60000000"; border { width: 1; color: "#a0ffffff" }
                    Rectangle {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 }
                        height: (parent.height - 2) * bar.modelData.load
                        color: bar.modelData.load > 0.85 ? "#ff6a4d" : "#8fe04a"
                        Behavior on height { NumberAnimation { duration: 400 } }
                    }
                }
            }
        }
        MouseArea { anchors.fill: parent; onClicked: root.expanded = !root.expanded }
    }
    fullRepresentation: Item {
        Layout.minimumWidth: face.implicitWidth; Layout.minimumHeight: face.implicitHeight
        Layout.preferredWidth: face.implicitWidth; Layout.preferredHeight: face.implicitHeight
        implicitWidth: face.implicitWidth; implicitHeight: face.implicitHeight
        Face {
            id: face
            anchors.centerIn: parent
            meters: root.meters
            scale: Math.max(0.5, Math.min(parent.width / implicitWidth, parent.height / implicitHeight))
        }
        TapHandler { onDoubleTapped: root.details() }
        Accessible.role: Accessible.Indicator
        Accessible.name: root.toolTipMainText
    }
}
