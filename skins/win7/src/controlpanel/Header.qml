// The row on glass: Back, Forward, the address and the search field.
import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: bar
    // The same glass as the window frame around it (see aurorae() in build.py): its shades and the light on its left run on from the title
    Rectangle {
        anchors.fill: parent; opacity: panel.front ? 0.62 : 0.50
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.tint(panel.glass, "#69ffffff") }
            GradientStop { position: Math.min(0.9, 12 / Math.max(1, bar.height)); color: Qt.tint(panel.glass, "#52ffffff") }
            GradientStop { position: 1; color: Qt.tint(panel.glass, "#54ffffff") }
        }
    }
    Rectangle {
        width: 34; height: parent.height; opacity: panel.front ? 0.62 : 0.50
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#7effffff" }
            GradientStop { position: 6 / 34; color: "#6bffffff" }
            GradientStop { position: 1; color: "#00ffffff" }
        }
    }
    Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: "#70304a68" }

    component Turn: Item {
        id: turn
        property bool ready: true
        property bool mirrored: false
        property string label
        signal clicked()
        width: 30; height: 30
        Kirigami.Icon {
            anchors.fill: parent
            source: "koroseven-" + (turn.mirrored ? "forward" : "back") + (!turn.ready ? "-disabled" : touch.pressed ? "-pressed" : touch.containsMouse ? "-hover" : "")
            animated: false
        }
        MouseArea { id: touch; anchors.fill: parent; hoverEnabled: true; enabled: turn.ready; onClicked: turn.clicked() }
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: if (ready) clicked()
    }
    Turn { id: back; x: 2; anchors.verticalCenter: parent.verticalCenter; label: "Back"; ready: panel.canBack; onClicked: panel.back() }
    Turn { id: forward; x: 32; anchors.verticalCenter: parent.verticalCenter; mirrored: true; label: "Forward"; ready: panel.canForward; onClicked: panel.forward() }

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
