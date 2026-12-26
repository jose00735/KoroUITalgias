// Round dials like the CPU Meter gadget of Windows 7.
import QtQuick
import QtQuick.Shapes

Item {
    id: face
    property var meters: []
    implicitWidth: 250; implicitHeight: 146
    component Dial: Item {
        id: dial
        property var meter
        property real size: 100
        width: size; height: size
        readonly property real r: size / 2
        // Rim, dark face and its shine
        Rectangle { anchors.fill: parent; radius: dial.r; border { width: 1; color: "#303840" }
            gradient: Gradient { GradientStop { position: 0; color: "#fdfdfe" } GradientStop { position: .5; color: "#8c98a4" } GradientStop { position: 1; color: "#e3e8ec" } } }
        Rectangle { anchors { fill: parent; margins: dial.size * .055 } radius: width / 2; border { width: 1; color: "#10161c" }
            gradient: Gradient { GradientStop { position: 0; color: "#39434e" } GradientStop { position: 1; color: "#0c1116" } } }
        Repeater {      // 0 to 100 over 270 degrees
            model: 41
            delegate: Item {
                required property int index
                anchors.fill: parent
                rotation: -135 + index * 270 / 40
                Rectangle {
                    readonly property bool main: parent.index % 4 === 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: dial.size * .095
                    width: main ? 1.6 : .8; height: dial.size * (main ? .085 : .045); antialiasing: true
                    color: parent.index > 33 ? "#ff5a3c" : parent.index > 27 ? "#ffc43a" : "#e8eef4"
                }
            }
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: dial.meter.load > .85 ? "#ff5a3c" : "#46b4f0"; strokeWidth: dial.size * .03; fillColor: "transparent"; capStyle: ShapePath.FlatCap
                PathAngleArc { centerX: dial.r; centerY: dial.r; radiusX: dial.r * .60; radiusY: dial.r * .60; startAngle: 135; sweepAngle: 270 * needle.value }
            }
        }
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: dial.size * .60; text: dial.meter.shown; color: "white"; font.pixelSize: dial.size * .15; font.weight: Font.DemiBold }
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: dial.size * .775; text: dial.meter.name; color: "#b8c6d4"; font.pixelSize: dial.size * .11 }
        Item {
            id: needle
            property real value: dial.meter.load
            Behavior on value { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
            anchors.fill: parent
            rotation: -135 + 270 * value
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: dial.size * .15; width: dial.size * .022; height: dial.size * .42; radius: width / 2; antialiasing: true; color: "#ff7b2e" }
        }
        Rectangle { anchors.centerIn: parent; width: dial.size * .13; height: width; radius: width / 2; border { width: 1; color: "#20262c" }
            gradient: Gradient { GradientStop { position: 0; color: "#dfe5ea" } GradientStop { position: 1; color: "#6b7681" } } }
        Rectangle { x: dial.size * .17; y: dial.size * .075; width: dial.size * .66; height: dial.size * .36; radius: height / 2
            gradient: Gradient { GradientStop { position: 0; color: "#48ffffff" } GradientStop { position: 1; color: "#04ffffff" } } }
    }
    Dial { meter: face.meters[1]; size: 88; x: 0; y: 50 }
    Dial { meter: face.meters[2]; size: 88; x: 162; y: 50 }
    Dial { meter: face.meters[0]; size: 124; x: 63; y: 0 }
}
