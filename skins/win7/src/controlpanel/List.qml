// Everything that is a list of links: the first page by category or as icons, one category, and what was searched for.
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

Rectangle {
    id: root
    readonly property string wanted: panel.search.trim().toLowerCase()
    readonly property bool searching: wanted !== ""
    readonly property bool first: panel.category < 0
    function matches(item) { return (item.name + " " + (item.words || "") + " " + (item.about || "") + " " + item.tasks.map(t => t[0]).join(" ")).toLowerCase().includes(wanted); }
    readonly property var found: searching ? panel.all.filter(matches) : panel.category >= 0 ? panel.categories[panel.category].items : []
    color: "white"
    Flickable {
        id: scroll
        anchors.fill: parent
        contentHeight: body.y + body.childrenRect.height + 24
        boundsBehavior: Flickable.StopAtBounds
        QQC2.ScrollBar.vertical: QQC2.ScrollBar { }
        Connections { target: panel; function onMoved() { scroll.contentY = 0; } }

        // First page: heading and "View by"
        Item {
            visible: root.first && !root.searching
            width: parent.width; height: 58
            Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: "#f0f6fc" } GradientStop { position: 1; color: "white" } } }
            Text { x: 26; y: 17; text: "Adjust your computer's settings"; color: "#003399"; font { family: "Segoe UI"; pixelSize: 16 } }
            Row {
                anchors { right: parent.right; rightMargin: 26 } y: 20; spacing: 6
                Text { text: "View by:"; color: "#5a6f8a"; font { family: "Segoe UI"; pixelSize: 12 } }
                Link { text: panel.icons ? "Large icons ▾" : "Category ▾"; lines: false; onClicked: views.popup(this, 0, height + 3) }
            }
            QQC2.Menu {
                id: views
                QQC2.MenuItem { text: "Category"; checkable: true; checked: !panel.icons; onTriggered: panel.viewBy(false) }
                QQC2.MenuItem { text: "Large icons"; checkable: true; checked: panel.icons; onTriggered: panel.viewBy(true) }
            }
        }
        Text { visible: root.searching && root.found.length === 0; x: 26; y: 22; text: "No items match your search."; color: "#5a6f8a"; font { family: "Segoe UI"; pixelSize: 13 } }

        Item {
            id: body
            x: root.first && !root.searching ? 44 : 22; y: root.first && !root.searching ? 72 : 20; width: scroll.width - x - 22
            // The eight categories
            Flow {
                visible: root.first && !panel.icons && !root.searching
                width: parent.width; height: visible ? implicitHeight : 0
                Repeater {
                    model: panel.categories
                    delegate: Item {
                        id: entry
                        required property var modelData
                        required property int index
                        width: Math.floor(body.width / (body.width > 620 ? 2 : 1)); height: Math.max(80, words.height + 24)
                        Kirigami.Icon { width: 48; height: 48; source: entry.modelData.icon; TapHandler { onTapped: panel.open(entry.index) } HoverHandler { cursorShape: Qt.PointingHandCursor } }
                        Column {
                            id: words
                            x: 60; width: parent.width - 70; spacing: 2
                            Link { width: parent.width; wrapMode: Text.WordWrap; text: entry.modelData.name; tint: "#00731f"; lit: "#2a9a3a"; font.pixelSize: 16; onClicked: panel.open(entry.index) }
                            Repeater { model: entry.modelData.links; delegate: Link { required property var modelData; width: Math.min(implicitWidth, words.width); elide: Text.ElideRight; text: modelData[0]; go: modelData[1] } }
                        }
                    }
                }
            }
            // All items as icons
            Grid {
                visible: root.first && panel.icons && !root.searching
                height: visible ? implicitHeight : 0
                columns: Math.max(1, Math.floor(body.width / 250)); rowSpacing: 6
                Repeater {
                    model: panel.icons ? panel.all : []
                    delegate: Item {
                        id: cell
                        required property var modelData
                        width: Math.floor(body.width / Math.max(1, Math.floor(body.width / 250))); height: 42
                        Kirigami.Icon { width: 32; height: 32; anchors.verticalCenter: parent.verticalCenter; source: cell.modelData.icon }
                        Link { x: 40; width: Math.min(implicitWidth, parent.width - 46); elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: cell.modelData.name; go: cell.modelData.go; tint: "#00731f"; lit: "#2a9a3a" }
                    }
                }
            }
            // One category, or what was found
            Column {
                visible: !root.first || root.searching
                width: parent.width; height: visible ? implicitHeight : 0; spacing: 13
                Repeater {
                    model: root.found
                    delegate: Item {
                        id: item
                        required property var modelData
                        width: body.width; height: Math.max(38, lines.height)
                        Kirigami.Icon { y: 2; width: 32; height: 32; source: item.modelData.icon; TapHandler { onTapped: panel.run(item.modelData.go) } }
                        Column {
                            id: lines
                            x: 44; width: parent.width - 44; spacing: 1
                            Link { width: Math.min(implicitWidth, parent.width); elide: Text.ElideRight; text: item.modelData.name; go: item.modelData.go; tint: "#00731f"; lit: "#2a9a3a"; font.pixelSize: 16 }
                            Text { visible: item.modelData.tasks.length === 0 && !!item.modelData.about; width: parent.width; wrapMode: Text.WordWrap; text: item.modelData.about || ""; color: "#5a6f8a"; font { family: "Segoe UI"; pixelSize: 12 } }
                            Flow {
                                width: parent.width; spacing: 10
                                Repeater {
                                    model: item.modelData.tasks
                                    delegate: Row {
                                        id: task
                                        required property var modelData
                                        required property int index
                                        spacing: 10
                                        Link { text: task.modelData[0]; go: task.modelData[1] }
                                        Rectangle { visible: task.index < item.modelData.tasks.length - 1; width: 1; height: 14; y: 2; color: "#c5d2e0" }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
