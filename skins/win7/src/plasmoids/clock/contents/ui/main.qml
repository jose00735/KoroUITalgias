// Time above date, in white. A click shows a calendar next to a clock with hands.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root
    preferredRepresentation: compactRepresentation
    property date now: new Date()
    readonly property string time: now.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
    readonly property string day: now.toLocaleDateString(Qt.locale(), Qt.locale().dateFormat(Locale.ShortFormat).replace(/y+/, "yyyy"))
    toolTipMainText: now.toLocaleDateString(Qt.locale(), Locale.LongFormat)
    toolTipSubText: ""
    Timer {
        // Every second only while the hands are visible
        interval: root.expanded ? 1000 : 60000 - (Date.now() % 60000) + 50
        running: true; repeat: true; triggeredOnStart: true
        onTriggered: root.now = new Date()
    }
    onExpandedChanged: now = new Date()
    // The arrow of the notification area belongs at its left end. Its row can be turned around; nothing happens if Plasma changes it
    Timer {
        property int tries: 0
        interval: 1500; running: true; repeat: true
        function look(item, depth) {
            if (!item || depth > 14) return false;
            if (String(item).startsWith("ExpanderArrow") && item.parent && item.parent.layoutDirection !== undefined) { item.parent.layoutDirection = Qt.RightToLeft; return true; }
            for (let i = 0; i < item.children.length; ++i) if (look(item.children[i], depth + 1)) return true;
            return false;
        }
        onTriggered: { let top = root; while (top.parent) top = top.parent; if (look(top, 0) || ++tries > 12) running = false; }
    }
    P5Support.DataSource { id: shell; engine: "executable"; onNewData: (source, data) => disconnectSource(source) }

    compactRepresentation: Item {
        Layout.minimumWidth: lines.implicitWidth + 14
        Layout.preferredWidth: lines.implicitWidth + 14
        Rectangle { anchors { fill: parent; margins: 2 } radius: 3; visible: touch.containsMouse || root.expanded; color: "#30ffffff"; border { width: 1; color: "#60ffffff" } }
        Column {
            id: lines
            anchors.centerIn: parent
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.time; color: "white"; font { family: "Segoe UI"; pixelSize: 12 } style: Text.Raised; styleColor: "#b0000000" }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.day; color: "white"; font { family: "Segoe UI"; pixelSize: 12 } style: Text.Raised; styleColor: "#b0000000" }
        }
        MouseArea {
            id: touch
            property bool was: false
            anchors.fill: parent
            hoverEnabled: true
            onPressed: was = root.expanded
            onClicked: root.expanded = !was
        }
        Accessible.role: Accessible.Button
        Accessible.name: root.time + ", " + root.day
    }
    fullRepresentation: Item {
        id: flyout
        property date shown: new Date()
        Layout.preferredWidth: 334; Layout.preferredHeight: 262
        Layout.minimumWidth: 334; Layout.minimumHeight: 262
        Layout.maximumWidth: 334; Layout.maximumHeight: 262
        function move(step) { shown = new Date(shown.getFullYear(), shown.getMonth() + step, 1); }
        Connections { target: root; function onExpandedChanged() { flyout.shown = new Date(); } }
        Text { anchors { top: parent.top; topMargin: 10; horizontalCenter: parent.horizontalCenter }
            text: root.now.toLocaleDateString(Qt.locale(), Locale.LongFormat); color: "#003399"; font.pixelSize: 13 }
        // Calendar
        Item {
            x: 12; y: 44; width: 154; height: 160
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: flyout.shown.toLocaleDateString(Qt.locale(), "MMMM, yyyy"); font.pixelSize: 12; color: "black" }
            Repeater {
                model: [["◂", -1], ["▸", 1]]
                delegate: Text {
                    required property var modelData
                    x: modelData[1] < 0 ? 2 : 142
                    text: modelData[0]; font.pixelSize: 13; color: turn.containsMouse ? "#0066cc" : "black"
                    MouseArea { id: turn; anchors { fill: parent; margins: -5 } hoverEnabled: true; onClicked: flyout.move(parent.modelData[1]) }
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData[1] < 0 ? "Previous month" : "Next month"
                }
            }
            Grid {
                y: 22; columns: 7
                readonly property int first: Qt.locale().firstDayOfWeek
                readonly property date start: { const a = new Date(flyout.shown.getFullYear(), flyout.shown.getMonth(), 1); return new Date(a.getFullYear(), a.getMonth(), 1 - (a.getDay() - first + 7) % 7); }
                id: grid
                Repeater {
                    model: 7
                    delegate: Text { required property int index; width: 22; height: 18; horizontalAlignment: Text.AlignHCenter
                        text: Qt.locale().dayName((grid.first + index) % 7, Locale.ShortFormat).slice(0, 2); font.pixelSize: 11; color: "black" }
                }
                Repeater {
                    model: 42
                    delegate: Rectangle {
                        required property int index
                        readonly property date day: new Date(grid.start.getFullYear(), grid.start.getMonth(), grid.start.getDate() + index)
                        readonly property bool today: day.toDateString() === root.now.toDateString()
                        width: 22; height: 19; radius: 2
                        color: today ? "#dcebfc" : "transparent"
                        border { width: today ? 1 : 0; color: "#66a7e8" }
                        Text { anchors.centerIn: parent; text: parent.day.getDate(); font.pixelSize: 11; color: parent.day.getMonth() === flyout.shown.getMonth() ? "black" : "#a0a0a0" }
                    }
                }
            }
        }
        // Clock
        Canvas {
            id: face
            x: 192; y: 42; width: 124; height: 124
            readonly property date now: root.now
            onNowChanged: requestPaint()
            onPaint: {
                const c = getContext("2d"), m = 62;
                c.reset(); c.translate(m, m);
                let g = c.createLinearGradient(-m, -m, m, m);
                g.addColorStop(0, "#f7f9fc"); g.addColorStop(0.5, "#aebfd2"); g.addColorStop(1, "#e9eef5");
                c.fillStyle = g; c.beginPath(); c.arc(0, 0, 61, 0, 7); c.fill();
                c.strokeStyle = "#7f93aa"; c.lineWidth = 1; c.stroke();
                g = c.createRadialGradient(0, -20, 5, 0, 0, 54); g.addColorStop(0, "#ffffff"); g.addColorStop(1, "#dfe9f5");
                c.fillStyle = g; c.beginPath(); c.arc(0, 0, 54, 0, 7); c.fill(); c.strokeStyle = "#93a6bd"; c.stroke();
                for (let i = 0; i < 60; ++i) {
                    c.save(); c.rotate(i * Math.PI / 30); c.fillStyle = i % 5 ? "#9fb0c4" : "#2c4a6e";
                    c.fillRect(i % 5 ? -0.4 : -1, -51, i % 5 ? 0.8 : 2, i % 5 ? 3 : i % 15 ? 6 : 9); c.restore();
                }
                const hand = (turn, length, width, color) => { c.save(); c.rotate(turn * 2 * Math.PI); c.fillStyle = color; c.beginPath(); c.moveTo(-width, 7); c.lineTo(-width * 0.6, -length); c.lineTo(width * 0.6, -length); c.lineTo(width, 7); c.fill(); c.restore(); };
                const h = now.getHours(), n = now.getMinutes(), s = now.getSeconds();
                hand((h % 12 + n / 60) / 12, 28, 2.4, "#1f3a5c"); hand((n + s / 60) / 60, 42, 1.8, "#1f3a5c"); hand(s / 60, 46, 0.7, "#3a9ad9");
                c.fillStyle = "#1f3a5c"; c.beginPath(); c.arc(0, 0, 3, 0, 7); c.fill();
            }
        }
        Text { anchors.horizontalCenter: face.horizontalCenter; y: 176; text: root.now.toLocaleTimeString(Qt.locale(), Qt.locale().timeFormat(Locale.ShortFormat).replace("mm", "mm:ss")); font.pixelSize: 13; color: "black" }
        Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 40; color: "#f1f5fb"
            Rectangle { width: parent.width; height: 1; color: "#ccd9ea" }
            Text {
                anchors.centerIn: parent
                text: "Change date and time settings..."; font { pixelSize: 12; underline: link.containsMouse } color: link.containsMouse ? "#3399ff" : "#0066cc"
                MouseArea { id: link; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.expanded = false; shell.connectSource("sh \"${XDG_DATA_HOME:-$HOME/.local/share}/koroui-seven/controlpanel/run.sh\" kcm_clock"); } }
                Accessible.role: Accessible.Link
                Accessible.name: text
            }
        }
    }
}
