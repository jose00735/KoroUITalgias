// Round blue button with a white arrow
import QtQuick
import QtQuick.Shapes
Item {
    id: go
    signal clicked()
    width: 31; height: 31
    Rectangle { anchors.fill: parent; radius: 16; border { width: 1; color: "#0b2f5a" }
        gradient: Gradient { GradientStop { position: 0; color: "#f2f8fd" } GradientStop { position: 1; color: "#9fc3e4" } } }
    Rectangle { anchors { fill: parent; margins: 3 } radius: 13; border { width: 1; color: "#123f73" }
        gradient: Gradient { GradientStop { position: 0; color: tap.containsMouse ? "#a8e2ff" : "#8fbfe8" } GradientStop { position: .49; color: tap.containsMouse ? "#3da9ee" : "#3b7fc4" } GradientStop { position: .5; color: tap.pressed ? "#0a3a70" : "#145a9e" } GradientStop { position: 1; color: "#3fb6f5" } } }
    Shape { anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
        ShapePath { fillColor: "white"; strokeColor: "#50001838"; strokeWidth: .8
            PathSvg { path: "M8 13.700H15.600L12.900 10.700L14.900 8.800L21.900 15.500L14.900 22.200L12.900 20.300L15.600 17.300H8Z" } } }
    MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; onClicked: go.clicked() }
    Accessible.role: Accessible.Button
    Accessible.name: "Log on"
}
