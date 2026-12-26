// "Starting Windows": black, four lights that fly together into a flag, a line of text.
import QtQuick

Rectangle {
    id: root
    property int stage
    color: "black"
    Item {
        id: flag
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -parent.height * .06
        width: 150; height: 150
        readonly property var colors: ["#f2652a", "#8fc43f", "#2f9be0", "#fdc82f"]
        property real t: 0
        NumberAnimation on t { from: 0; to: 1; duration: 2400; easing.type: Easing.InOutCubic }
        SequentialAnimation on opacity { loops: Animation.Infinite; PauseAnimation { duration: 2400 } NumberAnimation { to: .72; duration: 900; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine } }
        Repeater {
            model: 4
            delegate: Item {
                id: light
                required property int index
                readonly property real side: index % 2 ? 1 : -1
                readonly property real level: index < 2 ? -1 : 1
                readonly property real far: 1 - flag.t
                x: 75 + side * 26 + side * far * 190 * Math.cos(far * 5 + index) - 24
                y: 75 + level * 26 + level * far * 150 * Math.sin(far * 5 + index + 1) - 24
                width: 48; height: 48
                Rectangle { anchors.centerIn: parent; width: 110; height: 110; radius: 55; opacity: .20 + .25 * light.far; color: "transparent"
                    gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: .5; color: flag.colors[light.index] } GradientStop { position: 1; color: "transparent" } } }
                Rectangle { anchors.fill: parent; radius: 24 - 20 * flag.t; antialiasing: true; rotation: -4 * flag.t; opacity: .35 + .65 * flag.t
                    gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(flag.colors[light.index], 1.35) } GradientStop { position: 1; color: flag.colors[light.index] } } }
            }
        }
    }
    Text { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: parent.height * .2 } text: "Starting your desktop"; color: "#e8e8e8"; font { family: "Segoe UI"; pixelSize: 22 } }
}
