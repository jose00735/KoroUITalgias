import QtQuick

Rectangle {
    id: root
    property int stage
    color: "#dfdfdf"
    Column {
        anchors.centerIn: parent
        spacing: 48
        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            source: "images/apple.svg"
            height: 96; width: 96
            sourceSize: Qt.size(384, 384)
            fillMode: Image.PreserveAspectFit
            smooth: true
            opacity: 0.62
        }
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 32; height: 32
            property int step: 0
            id: spinner
            Repeater {
                model: 12
                Rectangle {
                    required property int index
                    x: 14.5; y: 0; width: 3; height: 9; radius: 1.5
                    color: "#555"
                    opacity: 0.15 + 0.7 * (((index - spinner.step + 24) % 12) / 12)
                    transform: Rotation { origin.x: 1.5; origin.y: 16; angle: index * 30 }
                }
            }
            Timer { interval: 80; running: true; repeat: true; onTriggered: spinner.step = (spinner.step + 1) % 12 }
        }
    }
}
