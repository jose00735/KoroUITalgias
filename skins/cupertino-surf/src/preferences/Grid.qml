// The icons of System Preferences
import QtQuick
import org.kde.kirigami as Kirigami

Rectangle {
    id: win
    SystemPalette { id: scheme }
    readonly property bool active: prefs.front
    readonly property bool dark: scheme.window.hslLightness < 0.5
    function tone(light, night) { return dark ? night : light; }
    color: tone("#ededed", "#29292a")

    readonly property string filter: prefs.search.trim().toLowerCase()
    readonly property var rows: [
        { title: "Personal", items: [["General","kcm_workspace","cupertino-general"],["Desktop &\nScreen Saver","kcm_wallpaper","cupertino-desktop"],["Appearance","kcm_lookandfeel","cupertino-appearance"],["Mission\nControl","kcm_kwin_virtualdesktops","mission-control"],["Language\n& Region","kcm_regionandlang","cupertino-language"],["Security\n& Privacy","kcm_screenlocker","cupertino-lock"],["Spotlight","kcm_plasmasearch","cupertino-spotlight"],["Notifications","kcm_notifications","cupertino-notifications"]] },
        { title: "Hardware", items: [["Displays","kcm_kscreen","cupertino-displays"],["Energy\nSaver","kcm_powerdevilprofilesconfig","cupertino-energy"],["Keyboard","kcm_keyboard","cupertino-keyboard"],["Mouse","kcm_mouse","cupertino-mouse"],["Trackpad","kcm_touchpad","cupertino-trackpad"],["Printers &\nScanners","kcm_printer_manager","cupertino-printers"],["Sound","kcm_pulseaudio","cupertino-sound"],["Game\nController","kcm_gamecontroller","cupertino-game"]] },
        { title: "Internet & Wireless", items: [["Internet\nAccounts","kcm_kaccounts","cupertino-accounts"],["Network","kcm_networkmanagement","cupertino-network"],["Bluetooth","kcm_bluetooth","cupertino-bluetooth"],["Sharing","kcm_krdpserver","cupertino-sharing"],["Firewall","kcm_firewall","cupertino-firewall"]] },
        { title: "System", items: [["Users &\nGroups","kcm_users","cupertino-users"],["App Store","kcm_updates","plasmadiscover"],["Date & Time","kcm_clock","cupertino-clock"],["Accessibility","kcm_access","cupertino-accessibility"],["Default\nApps","kcm_componentchooser","cupertino-defaults"],["Startup\nItems","kcm_autostart","cupertino-startup"],["Login\nScreen","kcm_plasmalogin","cupertino-login"],["All\nSettings","","cupertino-all"]] },
        { title: "Theme", items: [["Icons","kcm_icons","cupertino-icons"],["Pointer","kcm_cursortheme","cupertino-pointer"],["Fonts","kcm_fonts","cupertino-fonts"],["Window\nFrames","kcm_kwindecoration","cupertino-frames"],["Effects","effects","cupertino-effects"],["Blur","blur","cupertino-blur"],["Window\nSwitcher","kcm_kwintabbox","cupertino-switcher"],["Shortcuts","kcm_keys","cupertino-shortcuts"]] }
    ]
    Component.onCompleted: {
        const names = {blur: "Blur", effects: "Effects"};
        for (const row of rows) for (const i of row.items) if (i[1] !== "") names[i[1]] = i[0].replace("\n", " ");
        prefs.setNames(names);
    }
    function fits(item) { return filter === "" || item[0].replace("\n", " ").toLowerCase().includes(filter) || filter.length > 2 && prefs.words(item[1]).includes(filter); }
    // Pages without an icon of their own appear here while one searches, and in "All Settings"
    readonly property var more: prefs.all && filter === "" ? prefs.others : filter === "" ? [] : prefs.others.filter(o => (o.name + " " + (filter.length > 2 ? o.words : "")).toLowerCase().includes(filter))
    Connections {
        target: prefs
        function onEntered() {
            if (win.filter === "") return;
            for (const row of win.rows) for (const i of row.items) if (prefs.exists(i[1]) && win.fits(i)) { prefs.open(i[1]); return; }
            if (win.more.length) prefs.open(win.more[0].go);
        }
        function onMoved() { flick.contentY = 0; }
    }

    // An icon with its name
    component Cell: Item {
        id: cell
        property string name
        property string go
        property string picture
        property bool match: true
        width: 82; height: 84
        opacity: match ? 1 : 0.18
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: name.replace("\n", " ")
        Accessible.onPressAction: prefs.open(go)
        Keys.onReturnPressed: prefs.open(go)
        Rectangle { anchors.fill: parent; radius: 6; color: "transparent"; border.width: cell.activeFocus ? 2 : 0; border.color: "#6aa5ee" }
        Kirigami.Icon { anchors.horizontalCenter: parent.horizontalCenter; y: 4; width: 40; height: 40; source: cell.picture; selected: false; opacity: area.pressed ? 0.6 : 1 }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 48; width: parent.width - 2; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; lineHeight: 0.95
            text: cell.name; font.pixelSize: 12; color: win.tone("#222", "#e8e8e8")
        }
        MouseArea { id: area; anchors.fill: parent; onClicked: prefs.open(cell.go) }
    }

    Flickable {
        id: flick
        anchors.fill: parent; contentHeight: column.height; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: column
            width: flick.width
            Rectangle {
                visible: win.more.length > 0
                width: column.width; height: 28 + extra.height
                color: win.tone("#f6f6f6", "#303032")
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: win.tone("#d2d2d2", "#39393b") }
                Flow {
                    id: extra
                    x: 6; y: 16; width: 82 * 8
                    Repeater { model: win.more; Cell { required property var modelData; name: modelData.name; go: modelData.go; picture: modelData.icon } }
                }
            }
            Repeater {
                model: prefs.all ? [] : win.rows
                Rectangle {
                    id: section
                    required property var modelData
                    required property int index
                    width: column.width; height: 112
                    color: index % 2 ? win.tone("#e3e3e3", "#232324") : win.tone("#ededed", "#29292a")
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: win.tone("#d2d2d2", "#39393b") }
                    Row {
                        x: 6; y: 16
                        Repeater { model: section.modelData.items.filter(i => prefs.exists(i[1])); Cell { required property var modelData; name: modelData[0]; go: modelData[1]; picture: modelData[2]; match: win.fits(modelData) } }
                    }
                }
            }
        }
    }
}
