/*
 Dark icon-row window switcher. Based on KWin's "Large Icons" layout,
 SPDX-FileCopyrightText: 2011 Martin Gräßlin <mgraesslin@kde.org>
 SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.kwin as KWin

KWin.TabBoxSwitcher {
    id: tabBox
    currentIndex: (instantiator.object as SwitcherDialog)?.currentIndex ?? currentIndex

    Instantiator {
        id: instantiator
        active: tabBox.visible
        delegate: SwitcherDialog { }
    }

    component SwitcherDialog: PlasmaCore.Dialog {
        property alias currentIndex: icons.currentIndex
        location: PlasmaCore.Types.Floating
        backgroundHints: PlasmaCore.Dialog.NoBackground
        visible: tabBox.visible
        flags: Qt.ToolTip | Qt.X11BypassWindowManagerHint
        x: tabBox.screenGeometry.x + (tabBox.screenGeometry.width - box.width) / 2
        y: tabBox.screenGeometry.y + (tabBox.screenGeometry.height - box.height) / 2

        mainItem: Rectangle {
            id: box
            readonly property int pad: 22
            readonly property int count: Math.max(1, icons.count)
            readonly property real room: tabBox.screenGeometry.width * 0.92 - 2 * pad
            // Icons shrink so every window fits in one row
            readonly property int cell: Math.max(48, Math.min(148, Math.floor(room / count)))
            width: Math.max(cell * count, 220) + 2 * pad
            height: cell + 2 * pad + 22
            radius: 22
            color: Qt.rgba(0.09, 0.09, 0.10, 0.74)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.16)

            ListView {
                id: icons
                anchors.horizontalCenter: parent.horizontalCenter
                y: box.pad - 4
                width: box.cell * count
                height: box.cell
                orientation: ListView.Horizontal
                interactive: false
                focus: true
                keyNavigationWraps: true
                highlightMoveDuration: 0
                currentIndex: tabBox.currentIndex
                model: tabBox.model
                highlight: Rectangle {
                    radius: 14
                    color: Qt.rgba(0, 0, 0, 0.38)
                    border.width: 3
                    border.color: Qt.rgba(1, 1, 1, 0.92)
                }
                delegate: Item {
                    required property int index
                    required property var model
                    readonly property string caption: model.caption
                    width: box.cell
                    height: box.cell
                    Accessible.name: caption
                    Kirigami.Icon {
                        anchors.fill: parent
                        anchors.margins: Math.round(box.cell * 0.09)
                        source: parent.model.icon
                    }
                    TapHandler {
                        onSingleTapped: {
                            if (index === icons.currentIndex) icons.model.activate(index);
                            else icons.currentIndex = index;
                        }
                    }
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                width: Math.min(implicitWidth, box.width - 2 * box.pad)
                text: icons.currentItem ? icons.currentItem.caption : ""
                textFormat: Text.PlainText
                elide: Text.ElideMiddle
                color: "white"
                font.family: Kirigami.Theme.defaultFont.family
                font.pixelSize: 15
                font.weight: Font.DemiBold
            }
            Connections {
                target: tabBox
                function onCurrentIndexChanged() { icons.currentIndex = tabBox.currentIndex; }
            }
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Left) icons.decrementCurrentIndex();
                else if (event.key === Qt.Key_Right) icons.incrementCurrentIndex();
            }
        }
        // Left empty on purpose, otherwise Qt may abort KWin when the graphics driver resets
        onSceneGraphError: () => { }
    }
}
