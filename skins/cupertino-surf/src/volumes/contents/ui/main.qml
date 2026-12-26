// Disks on the desktop, below each other in the upper right corner. New ones appear when they are connected.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root
    property var disks: []
    property int chosen: -1
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    toolTipMainText: ""; toolTipSubText: ""
    function quote(s) { return "'" + s.replace(/'/g, "'\\''") + "'"; }

    P5Support.DataSource { id: shell; engine: "executable"; onNewData: (source, data) => disconnectSource(source) }
    P5Support.DataSource {
        id: list
        engine: "executable"
        readonly property string now: "LC_ALL=C findmnt -J -l --real -o TARGET,SOURCE,FSTYPE,LABEL"
        // Sleeps until something is mounted or removed (ten minutes at most, so nothing is left behind for long)
        readonly property string next: "LC_ALL=C findmnt --poll --first-only --timeout 600000 >/dev/null; sleep 0.4; " + now
        Component.onCompleted: connectSource(now)
        onNewData: (source, data) => {
            disconnectSource(source);
            try { root.show(JSON.parse(data.stdout).filesystems); } catch (e) { }
            if (data["exit code"] > 1) pause.start(); else Qt.callLater(() => connectSource(next));
        }
    }
    Timer { id: pause; interval: 30000; onTriggered: list.connectSource(list.next) }
    function show(all) {
        const seen = {}, found = [];
        for (const m of all) {
            const at = m.target, system = at === "/";
            if (!system && !/^\/(run\/media|media|mnt|home)\//.test(at)) continue;
            if (/\/\.|^\/run\/media\/[^\/]+$/.test(at) || /portal|gvfsd|squashfs|overlay/.test(m.fstype)) continue;
            const from = m.source.replace(/\[.*/, "");
            if (seen[from]) continue;      // the same disk in a second place
            seen[from] = true;
            const removable = /^\/(run\/media|media)\//.test(at);
            found.push({ at: at, from: from, name: system ? "Macintosh HD" : m.label || at.slice(at.lastIndexOf("/") + 1), icon: /iso9660|udf/.test(m.fstype) ? "media-optical" : removable ? "drive-removable-media" : "drive-harddisk", eject: !system && from.startsWith("/dev/"), order: system ? 0 : removable ? 2 : 1 });
        }
        disks = found.sort((a, b) => a.order - b.order || a.name.localeCompare(b.name));
    }

    fullRepresentation: Item {
        Layout.minimumWidth: 90; Layout.minimumHeight: 90
        Column {
            anchors { top: parent.top; horizontalCenter: parent.horizontalCenter }
            spacing: 6
            Repeater {
                model: root.disks
                Item {
                    id: disk
                    required property var modelData
                    required property int index
                    readonly property bool on: root.chosen === index
                    width: 104; height: 90
                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 68; height: 64; radius: 5; color: "#50000000"; border { width: 1; color: "#70ffffff" } visible: disk.on }
                    Kirigami.Icon { anchors.horizontalCenter: parent.horizontalCenter; y: 2; width: 60; height: 60; source: disk.modelData.icon }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter; y: 67
                        width: label.width + 12; height: 18; radius: 9; color: disk.on ? "#2f6fdb" : "transparent"
                        Text {
                            id: label
                            anchors.centerIn: parent; width: Math.min(implicitWidth, 92)
                            text: disk.modelData.name; textFormat: Text.PlainText; elide: Text.ElideMiddle
                            color: "white"; style: disk.on ? Text.Normal : Text.Outline; styleColor: "#90000000"
                            font { pixelSize: 12; weight: Font.DemiBold }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onPressed: event => { root.chosen = disk.index; if (event.button === Qt.RightButton) { menu.disk = disk.modelData; menu.visualParent = disk; menu.openRelative(); } }
                        onDoubleClicked: event => { if (event.button === Qt.LeftButton) root.open(disk.modelData); }
                    }
                    Accessible.role: Accessible.Button
                    Accessible.name: disk.modelData.name
                }
            }
        }
        PlasmaExtras.Menu {
            id: menu
            property var disk: null
            placement: PlasmaExtras.Menu.BottomPosedLeftAlignedPopup
            onStatusChanged: if (status === PlasmaExtras.Menu.Closed) root.chosen = -1
            PlasmaExtras.MenuItem { text: "Open"; onClicked: root.open(menu.disk) }
            PlasmaExtras.MenuItem { visible: menu.disk?.eject ?? false; text: "Eject"; onClicked: shell.connectSource("udisksctl unmount -b " + root.quote(menu.disk.from)) }
        }
        Timer { interval: 2500; running: root.chosen >= 0 && !menu.visualParent; onTriggered: root.chosen = -1 }
    }
    function open(disk) { Qt.openUrlExternally("file://" + disk.at.split("/").map(encodeURIComponent).join("/")); }
}
