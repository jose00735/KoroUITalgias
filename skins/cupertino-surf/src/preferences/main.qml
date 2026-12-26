// System Preferences: rows of icons; each one opens its settings page in its own window.
import QtQuick
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

Window {
    id: win
    title: "System Preferences"
    width: 668
    height: 38 + 112 * rows.length
    minimumWidth: width; maximumWidth: width
    minimumHeight: height; maximumHeight: height
    visible: true
    color: tone("#ededed", "#29292a")

    SystemPalette { id: scheme }
    readonly property bool dark: scheme.window.hslLightness < 0.5
    function tone(light, night) { return dark ? night : light; }

    property string filter: search.text.trim().toLowerCase()
    readonly property var rows: [
        { title: "Personal", items: [["General","kcm_workspace","cupertino-general"],["Desktop &\nScreen Saver","kcm_wallpaper","cupertino-desktop"],["Appearance","kcm_lookandfeel","cupertino-appearance"],["Mission\nControl","kcm_kwin_virtualdesktops","mission-control"],["Language\n& Region","kcm_regionandlang","cupertino-language"],["Security\n& Privacy","kcm_screenlocker","cupertino-lock"],["Spotlight","kcm_plasmasearch","cupertino-spotlight"],["Notifications","kcm_notifications","cupertino-notifications"]] },
        { title: "Hardware", items: [["Displays","kcm_kscreen","cupertino-displays"],["Energy\nSaver","kcm_powerdevilprofilesconfig","cupertino-energy"],["Keyboard","kcm_keyboard","cupertino-keyboard"],["Mouse","kcm_mouse","cupertino-mouse"],["Trackpad","kcm_touchpad","cupertino-trackpad"],["Printers &\nScanners","kcm_printer_manager","cupertino-printers"],["Sound","kcm_pulseaudio","cupertino-sound"],["Game\nController","kcm_gamecontroller","cupertino-game"]] },
        { title: "Internet & Wireless", items: [["Internet\nAccounts","kcm_kaccounts","cupertino-accounts"],["Network","kcm_networkmanagement","cupertino-network"],["Bluetooth","kcm_bluetooth","cupertino-bluetooth"],["Sharing","kcm_krdpserver","cupertino-sharing"],["Firewall","kcm_firewall","cupertino-firewall"]] },
        { title: "System", items: [["Users &\nGroups","kcm_users","cupertino-users"],["App Store","kcm_updates","plasmadiscover"],["Date & Time","kcm_clock","cupertino-clock"],["Accessibility","kcm_access","cupertino-accessibility"],["Default\nApps","kcm_componentchooser","cupertino-defaults"],["Startup\nItems","kcm_autostart","cupertino-startup"],["Login\nScreen","kcm_plasmalogin","cupertino-login"],["All\nSettings","","cupertino-all"]] },
        { title: "Theme", items: [["Icons","kcm_icons","cupertino-icons"],["Pointer","kcm_cursortheme","cupertino-pointer"],["Fonts","kcm_fonts","cupertino-fonts"],["Window\nFrames","kcm_kwindecoration","cupertino-frames"],["Effects","kcm_kwin_effects","cupertino-effects"],["Blur","blur","cupertino-blur"],["Window\nSwitcher","kcm_kwintabbox","cupertino-switcher"],["Shortcuts","kcm_keys","cupertino-shortcuts"]] }
    ]
    function mode(name) { shell.connectSource("'@DIR@/../mode.sh' " + name); }
    function open(page) { shell.connectSource(page === "blur" ? "env QT_QUICK_CONTROLS_STYLE=org.kde.desktop qml6 --apptype widget '@DIR@/blur.qml'" : page ? "kcmshell6 " + page : "systemsettings"); }
    P5Support.DataSource {
        id: shell
        engine: "executable"
        onNewData: (source, data) => disconnectSource(source)
    }

    // The small bevelled buttons and the pill-shaped search field of 2013 toolbars
    component Bevel: Rectangle {
        id: bevel
        property alias text: label.text
        property bool usable: true
        signal clicked()
        height: 22; radius: 4
        border { width: 1; color: win.tone("#8c8c8c", "#161617") }
        property bool chosen: false
        gradient: Gradient {
            GradientStop { position: 0; color: bevel.chosen ? win.tone("#7d7d7d", "#8f8f92") : hit.pressed && bevel.usable ? win.tone("#c4c4c4", "#3c3c3e") : win.tone("#fdfdfd", "#6a6a6c") }
            GradientStop { position: 1; color: bevel.chosen ? win.tone("#686868", "#7c7c80") : hit.pressed && bevel.usable ? win.tone("#b2b2b2", "#343436") : win.tone("#dcdcdc", "#525254") }
        }
        Text { id: label; anchors.centerIn: parent; font.pixelSize: 12; color: bevel.chosen ? "white" : bevel.usable ? win.tone("#333", "#ececec") : win.tone("#a4a4a4", "#8a8a8c") }
        MouseArea { id: hit; anchors.fill: parent; enabled: bevel.usable; onClicked: bevel.clicked() }
        Accessible.role: Accessible.Button
        Accessible.name: text
    }
    Rectangle {
        id: bar
        width: parent.width
        height: 38
        // Carries on the title bar's gradient
        gradient: Gradient {
            GradientStop { position: 0; color: win.active ? win.tone("#d0d0d0", "#323232") : win.tone("#f0f0f0", "#3b3b3b") }
            GradientStop { position: 1; color: win.active ? win.tone("#b0b0b0", "#292929") : win.tone("#e8e8e8", "#393939") }
        }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: win.active ? win.tone("#6e6e6e", "#101010") : win.tone("#b4b4b4", "#1a1a1a") }
        Bevel { x: 9; y: 6; width: 72; text: "Show All"; usable: search.text !== ""; onClicked: search.clear() }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 6; spacing: -1
            Bevel { width: 64; text: "Light"; chosen: !win.dark; onClicked: win.mode("light"); Accessible.description: "Light appearance" }
            Bevel { width: 64; text: "Dark"; chosen: win.dark; onClicked: win.mode("dark"); Accessible.description: "Dark appearance" }
        }
        Rectangle {
            color: win.tone("white", "#1e1e1f")
            anchors { right: parent.right; rightMargin: 9 }
            y: 6; width: 164; height: 22; radius: 11
            border { width: search.activeFocus ? 2 : 1; color: search.activeFocus ? "#76a7e6" : win.tone("#8c8c8c", "#5a5a5c") }
            Kirigami.Icon { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; source: "cupertino-search" }
            TextInput {
                id: search
                anchors { fill: parent; leftMargin: 25; rightMargin: 22 }
                verticalAlignment: TextInput.AlignVCenter
                font.pixelSize: 12; color: win.tone("#222", "#e8e8e8"); clip: true; selectByMouse: true
                focus: true
                Keys.onEscapePressed: clear()
                Accessible.name: "Search"
            }
            Rectangle {
                visible: search.text !== ""
                anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
                width: 13; height: 13; radius: 7; color: "#9b9b9b"
                Text { anchors.centerIn: parent; text: "×"; color: "white"; font { pixelSize: 12; bold: true } }
                MouseArea { anchors.fill: parent; onClicked: search.clear() }
            }
        }
    }
    Column {
        id: column
        anchors.top: bar.bottom
        width: parent.width
        Repeater {
            model: win.rows
            Rectangle {
                id: section
                required property var modelData
                required property int index
                width: column.width
                height: 112
                color: index % 2 ? win.tone("#e3e3e3", "#232324") : win.tone("#ededed", "#29292a")
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: win.tone("#d2d2d2", "#39393b") }
                Row {
                    x: 6; y: 16
                    Repeater {
                        model: section.modelData.items
                        Item {
                            id: cell
                            required property var modelData
                            readonly property bool match: win.filter === "" || modelData[0].replace("\n", " ").toLowerCase().includes(win.filter)
                            width: 82; height: 84
                            opacity: match ? 1 : 0.18
                            activeFocusOnTab: true
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData[0].replace("\n", " ")
                            Keys.onReturnPressed: win.open(modelData[1])
                            Rectangle { anchors.fill: parent; radius: 6; color: "transparent"; border.width: cell.activeFocus ? 2 : 0; border.color: "#6aa5ee" }
                            Kirigami.Icon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 4; width: 40; height: 40
                                source: cell.modelData[2]
                                selected: false
                                opacity: area.pressed ? 0.6 : 1
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 48; width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.NoWrap
                                text: cell.modelData[0]
                                font.pixelSize: 12
                                color: win.tone("#222", "#e8e8e8")
                            }
                            MouseArea { id: area; anchors.fill: parent; onClicked: win.open(cell.modelData[1]) }
                        }
                    }
                }
            }
        }
    }
}
