// User picture in a glass frame
import QtQuick
import QtQuick.Window
Item {
    id: tile
    property url source
    width: 156; height: 156
    Rectangle { anchors { fill: parent; margins: -3 } radius: 15; color: "transparent"; border { width: 3; color: "#30001840" } }
    Rectangle {
        anchors.fill: parent; radius: 12
        border { width: 1; color: "#b0102a4c" }
        gradient: Gradient { GradientStop { position: 0; color: "#c8ffffff" } GradientStop { position: .45; color: "#70cfe6fa" } GradientStop { position: .5; color: "#4098c4ee" } GradientStop { position: 1; color: "#90d5ecff" } }
        Rectangle { anchors { fill: parent; margins: 1 } radius: 11; color: "transparent"; border { width: 1; color: "#d0ffffff" } }
    }
    Rectangle {
        anchors { fill: parent; margins: 13 } color: "#26476e"; border { width: 1; color: "#a0102a4c" }
        Image {
            anchors { fill: parent; margins: 1 }
            fillMode: Image.PreserveAspectCrop; mipmap: true
            sourceSize: Qt.size(160 * Screen.devicePixelRatio, 160 * Screen.devicePixelRatio)
            source: tile.source
            onStatusChanged: if (status === Image.Error && source != Qt.resolvedUrl("user.png")) source = Qt.resolvedUrl("user.png")
        }
    }
}
