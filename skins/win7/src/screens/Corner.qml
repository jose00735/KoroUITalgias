// The red button at the bottom right, with a small list next to it. entries: [{name, on}], the first one is the button
import QtQuick
import QtQuick.Shapes
Item {
    id: corner
    property var entries: []
    readonly property var usable: entries.map((e, i) => ({ name: e.name, slot: i, on: e.on })).filter(e => e.on)
    property bool open: false
    signal chosen(int slot)
    visible: usable.length > 0
    width: 66; height: 38
    component Part: Rectangle {
        id: part
        property bool first: false
        property bool hot: hit.containsMouse
        signal clicked()
        height: 38
        topLeftRadius: first ? 5 : 0; bottomLeftRadius: first ? 5 : 0; topRightRadius: first ? 0 : 5; bottomRightRadius: first ? 0 : 5
        border { width: 1; color: "#4c0a04" }
        gradient: Gradient { GradientStop { position: 0; color: part.hot ? "#ffb39c" : "#e8998a" } GradientStop { position: .49; color: part.hot ? "#ee5a3a" : "#c84a36" } GradientStop { position: .5; color: hit.pressed ? "#7a1004" : "#a81c0c" } GradientStop { position: 1; color: part.hot ? "#ff8a50" : "#d8583c" } }
        MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; onClicked: part.clicked() }
    }
    Part { first: true; width: 44; onClicked: corner.chosen(corner.usable[0].slot)
        Accessible.role: Accessible.Button; Accessible.name: corner.usable.length ? corner.usable[0].name : ""
        Shape { anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeColor: "white"; strokeWidth: 2.6; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathAngleArc { centerX: 22; centerY: 20; radiusX: 8; radiusY: 8; startAngle: -55; sweepAngle: 290 } }
            ShapePath { strokeColor: "white"; strokeWidth: 2.6; fillColor: "transparent"; capStyle: ShapePath.RoundCap; startX: 22; startY: 9.5; PathLine { x: 22; y: 18 } } } }
    Part { x: 43; width: 23; onClicked: corner.open = !corner.open
        Accessible.role: Accessible.Button; Accessible.name: "More"
        Text { anchors.centerIn: parent; text: "▴"; color: "white"; font.pixelSize: 15 } }
    Rectangle {
        visible: corner.open
        anchors { right: parent.right; bottom: parent.top; bottomMargin: 5 }
        width: 168; height: rows.height + 6
        color: "#f0f0f0"; border { width: 1; color: "#979797" }
        Column {
            id: rows
            x: 3; y: 3; width: parent.width - 6
            Repeater {
                model: corner.usable
                delegate: Rectangle {
                    required property var modelData
                    width: rows.width; height: 25; radius: 3
                    color: pick.containsMouse ? "#dfebfb" : "transparent"; border { width: pick.containsMouse ? 1 : 0; color: "#aecff7" }
                    Text { x: 26; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData.name; font.pixelSize: 13; color: "black" }
                    MouseArea { id: pick; anchors.fill: parent; hoverEnabled: true; onClicked: { corner.open = false; corner.chosen(parent.modelData.slot); } }
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.name
                }
            }
        }
    }
}
