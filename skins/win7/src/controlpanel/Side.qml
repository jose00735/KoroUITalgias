// The pale blue pane at the left: the first page, and the other categories.
import QtQuick

Rectangle {
    gradient: Gradient { GradientStop { position: 0; color: "#f3f8fd" } GradientStop { position: 0.5; color: "#dfebf8" } GradientStop { position: 1; color: "#d9e7f6" } }
    Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: "#c3d4e8" }
    Column {
        x: 24; y: 18; width: parent.width - 36; spacing: 9
        Link { text: "Control Panel Home"; tint: "#1e395b"; onClicked: panel.home() }
        Item { width: 1; height: 4 }
        Repeater {
            model: panel.categories
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool here: panel.category === index
                width: parent.width; height: name.height
                Rectangle { visible: row.here; x: -14; y: 6; width: 5; height: 5; radius: 3; color: "#1e395b" }
                Link { id: name; width: parent.width; wrapMode: Text.WordWrap; text: row.modelData.name; tint: row.here ? "black" : "#1e395b"; font.bold: row.here; onClicked: panel.open(row.index) }
            }
        }
        // What else is in this category, while one of its pages is open
        Text { visible: panel.page !== ""; topPadding: 14; text: "See also"; color: "#5a6f8a"; font { family: "Segoe UI"; pixelSize: 12 } }
        Repeater {
            model: panel.page !== "" && panel.category >= 0 ? panel.categories[panel.category].items.filter(i => i.go !== panel.page).slice(0, 7) : []
            delegate: Link { required property var modelData; width: parent.width; elide: Text.ElideRight; text: modelData.name; go: modelData.go; tint: "#1e395b" }
        }
    }
}
