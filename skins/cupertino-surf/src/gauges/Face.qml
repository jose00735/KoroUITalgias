// Black glass with white rim, like a 2013 Dashboard widget: a bar and the last minute for each.
import QtQuick

Item {
    id: face
    property var meters: []
    implicitWidth: 236; implicitHeight: 168
    Rectangle {
        anchors.fill: parent
        radius: 14
        border { width: 2; color: "#d0ffffff" }
        gradient: Gradient { GradientStop { position: 0; color: "#d83a3d42" } GradientStop { position: .5; color: "#d8202226" } GradientStop { position: 1; color: "#d8101113" } }
        Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top; margins: 3 } height: 34; radius: 11
            gradient: Gradient { GradientStop { position: 0; color: "#50ffffff" } GradientStop { position: 1; color: "#08ffffff" } } }
    }
    Column {
        anchors { fill: parent; margins: 13 }
        spacing: 8
        Repeater {
            model: face.meters
            delegate: Item {
                id: row
                required property var modelData
                width: parent.width; height: 42
                Text { text: row.modelData.name; color: "white"; font { pixelSize: 12; weight: Font.DemiBold } style: Text.Raised; styleColor: "#a0000000" }
                Text { x: 38; y: 1; text: row.modelData.more; color: "#a8adb5"; font.pixelSize: 11 }
                Text { anchors.right: parent.right; text: row.modelData.shown; color: "white"; font { pixelSize: 12; weight: Font.DemiBold } style: Text.Raised; styleColor: "#a0000000" }
                // The bar: blue gel in a dark groove
                Rectangle {
                    y: 19; width: 128; height: 14; radius: 7; color: "#a0000000"; border { width: 1; color: "#70ffffff" }
                    Rectangle {
                        x: 2; y: 2; height: 10; radius: 5; visible: row.modelData.load > .004
                        width: Math.max(10, 124 * row.modelData.load)
                        Behavior on width { NumberAnimation { duration: 500 } }
                        id: gel
                        readonly property bool hot: row.modelData.load > .85
                        gradient: Gradient {
                            GradientStop { position: 0; color: gel.hot ? "#ffc0b4" : "#c4e4fd" } GradientStop { position: .48; color: gel.hot ? "#f2654e" : "#5fb0f6" }
                            GradientStop { position: .5; color: gel.hot ? "#e03a20" : "#2b86e6" } GradientStop { position: 1; color: gel.hot ? "#ff9a7c" : "#86d0fb" }
                        }
                    }
                }
                Canvas {
                    x: 138; y: 16; width: 72; height: 20
                    readonly property var past: row.modelData.past
                    onPastChanged: requestPaint()
                    onPaint: {
                        const c = getContext("2d");
                        c.reset();
                        c.strokeStyle = "rgba(255,255,255,0.25)"; c.lineWidth = 1; c.strokeRect(.5, .5, width - 1, height - 1);
                        if (past.length < 2) return;
                        const at = i => [width - 1 - (past.length - 1 - i) * (width - 2) / 59, height - 1 - past[i] * (height - 3)];
                        c.beginPath(); c.moveTo(at(0)[0], height - 1);
                        for (let i = 0; i < past.length; ++i) c.lineTo(...at(i));
                        c.lineTo(width - 1, height - 1); c.fillStyle = "rgba(95,176,246,0.40)"; c.fill();
                        c.beginPath(); for (let i = 0; i < past.length; ++i) c.lineTo(...at(i));
                        c.strokeStyle = "#8fd0ff"; c.lineWidth = 1.3; c.stroke();
                    }
                }
            }
        }
    }
}
