// The row on glass: Back, Forward, the address and the search field.
import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: bar
    // The same glass as the window frame around it
    Rectangle { anchors.fill: parent; color: Qt.tint(panel.glass, "#52ffffff"); opacity: panel.front ? 0.64 : 0.52 }
    Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: "#30ffffff" } GradientStop { position: 1; color: "#10ffffff" } } }
    Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: "#70304a68" }

    component Turn: Item {
        id: turn
        property bool ready: true
        property bool mirrored: false
        property string label
        signal clicked()
        width: 27; height: 27
        Canvas {
            anchors.fill: parent
            readonly property int state: !turn.ready ? 0 : touch.pressed ? 3 : touch.containsMouse ? 2 : 1
            onStateChanged: requestPaint()
            onPaint: {
                const c = getContext("2d"), m = width / 2; c.reset(); c.translate(m, m); if (turn.mirrored) c.scale(-1, 1);
                const looks = [["#e8eef5", "#b9c7d6", "#d6e0ea", "#7b8ea3"], ["#8fc0ee", "#2b66ac", "#4fa3e8", "#1c3f6e"], ["#b9dcfb", "#3a80d0", "#6fc4ff", "#1c3f6e"], ["#5e93c8", "#1c4d88", "#3a80bf", "#132e52"]][state];
                let g = c.createLinearGradient(0, -m, 0, m); g.addColorStop(0, looks[0]); g.addColorStop(0.5, looks[1]); g.addColorStop(0.52, looks[1]); g.addColorStop(1, looks[2]);
                c.globalAlpha = state === 0 ? 0.6 : 1;
                c.fillStyle = g; c.beginPath(); c.arc(0, 0, m - 1.5, 0, 7); c.fill();
                c.strokeStyle = looks[3]; c.lineWidth = 1.2; c.stroke();
                c.strokeStyle = "rgba(255,255,255,0.65)"; c.lineWidth = 1; c.beginPath(); c.arc(0, 0, m - 2.8, 0, 7); c.stroke();
                c.strokeStyle = "white"; c.lineWidth = 2.6; c.lineCap = "round"; c.lineJoin = "round";
                c.beginPath(); c.moveTo(5.5, 0); c.lineTo(-5, 0); c.moveTo(-0.5, -4.8); c.lineTo(-5.4, 0); c.lineTo(-0.5, 4.8); c.stroke();
            }
        }
        MouseArea { id: touch; anchors.fill: parent; hoverEnabled: true; enabled: turn.ready; onClicked: turn.clicked() }
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: if (ready) clicked()
    }
    Turn { id: back; x: 4; anchors.verticalCenter: parent.verticalCenter; label: "Back"; ready: panel.canBack; onClicked: panel.back() }
    Turn { id: forward; x: 33; anchors.verticalCenter: parent.verticalCenter; mirrored: true; label: "Forward"; ready: panel.canForward; onClicked: panel.forward() }

    component Field: Rectangle {
        height: 24; y: 6
        color: hovered ? "white" : "#e6f5f9fd"
        property bool hovered: false
        border { width: 1; color: "#a03c546f" }
    }
    Field {
        id: address
        anchors { left: forward.right; leftMargin: 10; right: find.left; rightMargin: 8 }
        clip: true
        Kirigami.Icon { id: sign; x: 5; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; source: "preferences-system" }
        Row {
            anchors { left: sign.right; leftMargin: 2; verticalCenter: parent.verticalCenter }
            Crumb { text: "Control Panel"; onPicked: panel.home() }
            Crumb { visible: panel.icons; text: "All Control Panel Items"; onPicked: panel.viewBy(true) }
            Crumb { visible: panel.category >= 0; text: panel.category >= 0 ? panel.categories[panel.category].name : ""; onPicked: panel.open(panel.category) }
            Crumb { visible: panel.page !== ""; text: panel.pageName }
        }
    }
    component Crumb: Row {
        id: crumb
        property string text
        signal picked()
        height: 22
        Text { width: 16; height: 22; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "▸"; font.pixelSize: 10; color: "black" }
        Rectangle {
            width: word.implicitWidth + 8; height: 20; y: 1; radius: 2
            color: over.hovered ? "#dcf0fc" : "transparent"; border { width: over.hovered ? 1 : 0; color: "#7ab8e0" }
            Text { id: word; anchors.centerIn: parent; text: crumb.text; color: "black"; font { family: "Segoe UI"; pixelSize: 12 } }
            HoverHandler { id: over }
            TapHandler { onTapped: crumb.picked() }
            Accessible.role: Accessible.Link
            Accessible.name: crumb.text
            Accessible.onPressAction: crumb.picked()
        }
    }
    Field {
        id: find
        anchors { right: parent.right; rightMargin: 6 }
        width: Math.min(230, bar.width * 0.28)
        hovered: words.activeFocus
        Text { visible: words.text === "" && !words.activeFocus; x: 7; anchors.verticalCenter: parent.verticalCenter; text: "Search Control Panel"; color: "#6d6d6d"; font { family: "Segoe UI"; pixelSize: 12; italic: true } }
        TextInput {
            id: words
            anchors { fill: parent; leftMargin: 7; rightMargin: 24 }
            verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true
            color: "black"; selectionColor: "#3399ff"; font { family: "Segoe UI"; pixelSize: 12 }
            onTextEdited: { const wanted = text; if (panel.page !== "" && wanted !== "") { panel.home(); text = wanted; } panel.search = text; }
            Keys.onEscapePressed: { text = ""; panel.search = ""; }
            Accessible.name: "Search Control Panel"
            Connections { target: panel; function onSearched() { if (words.text !== panel.search) words.text = panel.search; } }
        }
        Kirigami.Icon { anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter } width: 14; height: 14; source: "search" }
    }
}
