/*
 Window switcher with previews on glass, like Windows 7. Based on KWin's own layouts,
 SPDX-FileCopyrightText: 2011 Martin Gräßlin <mgraesslin@kde.org>
 SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.kwin as KWin

KWin.TabBoxSwitcher {
    id: tabBox
    currentIndex: (instantiator.object as Switcher)?.currentIndex ?? currentIndex
    Instantiator { id: instantiator; active: tabBox.visible; delegate: Switcher { } }

    component Switcher: PlasmaCore.Dialog {
        property alias currentIndex: grid.currentIndex
        location: PlasmaCore.Types.Floating
        backgroundHints: PlasmaCore.Dialog.SolidBackground
        visible: tabBox.visible
        flags: Qt.ToolTip | Qt.X11BypassWindowManagerHint
        x: tabBox.screenGeometry.x + (tabBox.screenGeometry.width - box.width) / 2
        y: tabBox.screenGeometry.y + (tabBox.screenGeometry.height - box.height) / 2
        mainItem: Item {
            id: box
            readonly property int columns: Math.max(1, Math.min(7, grid.count, Math.floor(tabBox.screenGeometry.width * .85 / grid.cellWidth)))
            readonly property int rows: Math.ceil(Math.max(1, grid.count) / columns)
            width: Math.max(columns * grid.cellWidth, 240) + 16
            height: Math.min(rows, 4) * grid.cellHeight + 44
            Text {
                y: 8; x: 12; width: parent.width - 24
                horizontalAlignment: Text.AlignHCenter
                text: grid.currentItem ? grid.currentItem.caption : ""
                textFormat: Text.PlainText; elide: Text.ElideMiddle
                color: "black"; style: Text.Outline; styleColor: "#d8ffffff"
                font.pixelSize: 14
            }
            GridView {
                id: grid
                anchors.horizontalCenter: parent.horizontalCenter
                y: 36
                width: box.columns * cellWidth; height: Math.min(box.rows, 4) * cellHeight
                cellWidth: 170; cellHeight: 128
                clip: true; interactive: false; focus: true
                keyNavigationWraps: true
                highlightMoveDuration: 0
                model: tabBox.model
                currentIndex: tabBox.currentIndex
                highlight: Rectangle {
                    radius: 3; border { width: 1; color: "#6f98c9" }
                    gradient: Gradient { GradientStop { position: 0; color: "#a8dcebfd" } GradientStop { position: 1; color: "#a87199ca" } }
                    Rectangle { anchors { fill: parent; margins: 1 } radius: 2; color: "transparent"; border { width: 1; color: "#c0ffffff" } }
                }
                delegate: Item {
                    id: cell
                    required property int index
                    required property var model
                    readonly property string caption: model.caption
                    width: grid.cellWidth; height: grid.cellHeight
                    Accessible.name: caption
                    KWin.WindowThumbnail { anchors { fill: parent; margins: 12 } wId: cell.model.windowId }
                    Kirigami.Icon { anchors { right: parent.right; bottom: parent.bottom; margins: 8 } width: 32; height: 32; source: cell.model.icon }
                    TapHandler { onSingleTapped: { if (cell.index === grid.currentIndex) grid.model.activate(cell.index); else grid.currentIndex = cell.index; } }
                }
            }
            Connections { target: tabBox; function onCurrentIndexChanged() { grid.currentIndex = tabBox.currentIndex; } }
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Left) grid.moveCurrentIndexLeft();
                else if (event.key === Qt.Key_Right) grid.moveCurrentIndexRight();
                else if (event.key === Qt.Key_Up) grid.moveCurrentIndexUp();
                else if (event.key === Qt.Key_Down) grid.moveCurrentIndexDown();
            }
        }
        // Left empty on purpose, otherwise Qt may abort KWin when the graphics driver resets
        onSceneGraphError: () => { }
    }
}
