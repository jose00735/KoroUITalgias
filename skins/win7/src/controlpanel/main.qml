// Control Panel: eight categories with their tasks. Everything opens the matching page of KDE's settings.
import QtQuick
import QtQuick.Window
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

QQC2.ApplicationWindow {
    id: win
    visible: true
    width: 880; height: 600; minimumWidth: 620; minimumHeight: 420
    title: "Control Panel"
    color: "white"
    Component.onCompleted: Qt.application.desktopFileName = "org.koroui.seven.controlpanel"
    P5Support.DataSource { id: shell; engine: "executable"; onNewData: (source, data) => disconnectSource(source) }
    function run(what) { shell.connectSource(what.startsWith("!") ? what.slice(1) : "systemsettings " + what); }

    readonly property var pages: [
        { name: "System and Security", icon: "preferences-security", go: "kcm_about-distro", tasks: [["Review your computer's status", "kcm_about-distro"], ["Install updates", "!plasma-discover --mode update"], ["Change power-saving settings", "kcm_powerdevilprofilesconfig"], ["Watch the computer's performance", "!plasma-systemmonitor"]] },
        { name: "Network and Internet", icon: "preferences-system-network", go: "kcm_networkmanagement", tasks: [["View network status and tasks", "kcm_networkmanagement"], ["Bluetooth devices", "kcm_bluetooth"], ["Change proxy settings", "kcm_proxy"]] },
        { name: "Hardware and Sound", icon: "printer", go: "kcm_pulseaudio", tasks: [["View devices and printers", "kcm_printer_manager"], ["Adjust the volume", "kcm_pulseaudio"], ["Mouse", "kcm_mouse"], ["Keyboard", "kcm_keyboard"]] },
        { name: "Programs", icon: "plasmadiscover", go: "!plasma-discover --mode installed", tasks: [["Uninstall a program", "!plasma-discover --mode installed"], ["Set your default programs", "kcm_componentchooser"], ["Choose which programs start with the computer", "kcm_autostart"]] },
        { name: "User Accounts", icon: "system-users", go: "kcm_users", tasks: [["Change your picture or password", "kcm_users"], ["Lock screen settings", "kcm_screenlocker"]] },
        { name: "Appearance and Personalization", icon: "preferences-desktop-theme", go: "kcm_colors", tasks: [["Change the skin", "!korouitalgias"], ["Change the desktop background", "!plasma-open-settings kcm_wallpaper"], ["Adjust the screen resolution", "kcm_kscreen"], ["Fonts", "kcm_fonts"]] },
        { name: "Clock, Language, and Region", icon: "preferences-desktop-locale", go: "kcm_clock", tasks: [["Set the time and date", "kcm_clock"], ["Change the language and formats", "kcm_regionandlang"], ["Change keyboards", "kcm_keyboard"]] },
        { name: "Ease of Access", icon: "preferences-desktop-accessibility", go: "kcm_access", tasks: [["Optimize the display and sounds", "kcm_access"], ["On-screen keyboard", "kcm_virtualkeyboard"]] }
    ]
    readonly property string wanted: search.text.trim().toLowerCase()
    readonly property var shown: wanted === "" ? pages : pages.map(p => ({ name: p.name, icon: p.icon, go: p.go, tasks: p.tasks.filter(t => (p.name + " " + t[0]).toLowerCase().includes(wanted)) })).filter(p => p.tasks.length)

    header: Rectangle {
        height: 38
        gradient: Gradient { GradientStop { position: 0; color: "#c6daf0" } GradientStop { position: 1; color: "#a9c6e4" } }
        // Address and search, like Explorer
        Rectangle {
            id: address
            anchors { left: parent.left; leftMargin: 10; right: find.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
            height: 24; color: "#f4f8fd"; border { width: 1; color: "#6c87a6" }
            Kirigami.Icon { x: 5; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; source: "preferences-system" }
            Text { x: 28; anchors.verticalCenter: parent.verticalCenter; text: "▸  Control Panel  ▸"; color: "black"; font.pixelSize: 12 }
        }
        Rectangle {
            id: find
            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
            width: 210; height: 24; color: search.activeFocus ? "white" : "#f4f8fd"; border { width: 1; color: "#6c87a6" }
            Text { visible: search.text === ""; x: 7; anchors.verticalCenter: parent.verticalCenter; text: "Search Control Panel"; color: "#6d6d6d"; font { pixelSize: 12; italic: true } }
            TextInput { id: search; anchors { fill: parent; leftMargin: 7; rightMargin: 7 } verticalAlignment: TextInput.AlignVCenter; clip: true; font.pixelSize: 12; color: "black"; selectByMouse: true; Keys.onEscapePressed: text = ""; Accessible.name: "Search Control Panel" }
        }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#8ba3bf" }
    }
    Flickable {
        id: scroll
        anchors.fill: parent
        contentHeight: Math.max(height, body.y + body.height + 24)
        boundsBehavior: Flickable.StopAtBounds
        QQC2.ScrollBar.vertical: QQC2.ScrollBar { }
        Text { x: 34; y: 20; text: "Adjust your computer's settings"; color: "#003399"; font.pixelSize: 17 }
        Text { visible: win.shown.length === 0; x: 34; y: 70; text: "No items match your search."; color: "#6d6d6d"; font.pixelSize: 13 }
        Flow {
            id: body
            readonly property int columns: width > 700 ? 2 : 1
            x: 34; y: 62; width: scroll.width - 60
            Repeater {
                model: win.shown
                delegate: Item {
                    id: entry
                    required property var modelData
                    width: Math.floor(body.width / body.columns); height: Math.max(74, words.height + 26)
                    Kirigami.Icon { width: 48; height: 48; source: entry.modelData.icon; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.run(entry.modelData.go) } }
                    Column {
                        id: words
                        x: 62; width: parent.width - 74; spacing: 2
                        Link { id: heading; text: entry.modelData.name; color: heading.hot ? "#2a9a3a" : "#00731f"; font.pixelSize: 16; go: entry.modelData.go }
                        Repeater { model: entry.modelData.tasks; delegate: Link { required property var modelData; text: modelData[0]; go: modelData[1] } }
                    }
                }
            }
        }
    }
    component Link: Text {
        id: link
        property string go
        readonly property bool hot: over.hovered || activeFocus
        width: Math.min(implicitWidth, parent ? parent.width : implicitWidth)
        elide: Text.ElideRight
        color: hot ? "#3399ff" : "#0066cc"
        font { pixelSize: 12; underline: hot }
        activeFocusOnTab: true
        Keys.onReturnPressed: win.run(go)
        HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: win.run(link.go) }
        Accessible.role: Accessible.Link
        Accessible.name: text
        Accessible.onPressAction: win.run(go)
    }
}
