// What is in the Start menu: programs on white at the left, places on glass at the right.
import QtQuick
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.private.kicker as Kicker

FocusScope {
    id: panel
    property var plasmoid
    property var session
    property var user
    signal done()

    readonly property bool typed: field.text.trim() !== ""
    property bool all: false                // All Programs
    property string picture: ""             // icon of the place under the pointer, shown instead of the user picture
    readonly property var found: typed && plasmoid.search.count > 0 ? plasmoid.search.modelForRow(0) : null
    width: 402
    height: 486

    function open() { field.text = ""; all = false; picture = ""; field.forceActiveFocus(); list.currentIndex = -1; }
    function start(model, row) { if (model && row >= 0) { model.trigger(row, "", null); done(); } }

    // ---- Left: programs, or what was found
    Rectangle {
        id: white
        width: 252
        height: panel.height - 48
        radius: 3
        color: "white"
        border { width: 1; color: "#6b8099" }

        // Pinned, then the most used
        Column {
            id: home
            visible: !panel.typed && !panel.all
            anchors { fill: parent; margins: 5 }
            Repeater {
                id: pins
                model: panel.plasmoid.apps.favoritesModel
                delegate: App { source: pins.model; visible: index < 9 }
            }
            Line { visible: pins.count > 0 }
            Repeater {
                id: often
                model: panel.plasmoid.recent
                delegate: App {
                    source: often.model
                    readonly property bool pinned: panel.plasmoid.apps.favoritesModel.isFavorite(model.favoriteId)
                    visible: !pinned && y + height < more.y - 8
                }
            }
        }
        // Folders that open in place
        ListView {
            id: programs
            visible: !panel.typed && panel.all
            anchors { left: parent.left; right: parent.right; top: parent.top; bottom: more.top; margins: 5 }
            clip: true
            model: panel.all ? panel.plasmoid.apps : null
            boundsBehavior: Flickable.StopAtBounds
            delegate: Column {
                id: folder
                required property int index
                required property var model
                property bool open: false
                readonly property var inside: panel.plasmoid.apps.modelForRow(index)
                width: programs.width - 12
                visible: inside !== null && inside.count > 0
                height: visible ? implicitHeight : 0
                Small { icon: folder.open ? "folder-open" : "folder"; text: folder.model.display; onClicked: folder.open = !folder.open }
                Repeater {
                    model: folder.open ? folder.inside : null
                    delegate: Small {
                        required property int index
                        required property var model
                        x: 16; width: folder.width - 16
                        icon: model.decoration; text: model.display; app: model.favoriteId
                        onClicked: panel.start(folder.inside, index)
                    }
                }
            }
            Bar { view: programs }
        }
        // Search results by kind
        ListView {
            id: list
            visible: panel.typed
            anchors { fill: parent; margins: 5 }
            clip: true
            model: panel.found
            boundsBehavior: Flickable.StopAtBounds
            section.property: "group"
            section.delegate: Text {
                required property string section
                width: list.width; height: 24; leftPadding: 6; verticalAlignment: Text.AlignVCenter
                text: section; color: "#1d3287"; font.pixelSize: 12
            }
            onCountChanged: currentIndex = count > 0 ? 0 : -1
            delegate: Small {
                required property int index
                required property var model
                width: list.width - 10
                icon: model.decoration; text: model.display
                lit: ListView.isCurrentItem
                onClicked: panel.start(panel.found, index)
            }
            Bar { view: list }
            Text {
                anchors.centerIn: parent
                visible: list.count === 0 && !panel.plasmoid.search.querying
                text: "No items match your search."
                color: "#6d6d6d"; font.pixelSize: 12
            }
        }

        Item {
            id: more
            visible: !panel.typed
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 5 }
            height: 34
            Line { anchors.top: parent.top }
            Rectangle {
                anchors { fill: parent; topMargin: 9 }
                radius: 3
                visible: moreTouch.containsMouse
                color: "#eef4fc"; border { width: 1; color: "#aecff7" }
            }
            Row {
                anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter; verticalCenterOffset: 4 }
                spacing: 12
                Canvas {
                    width: 9; height: 10
                    anchors.verticalCenter: parent.verticalCenter
                    property bool back: panel.all
                    onBackChanged: requestPaint()
                    onPaint: {
                        const c = getContext("2d");
                        c.reset(); c.fillStyle = "#1a1a1a"; c.beginPath();
                        if (back) { c.moveTo(8, 0); c.lineTo(1, 5); c.lineTo(8, 10); } else { c.moveTo(1, 0); c.lineTo(8, 5); c.lineTo(1, 10); }
                        c.fill();
                    }
                }
                Text { text: panel.all ? "Back" : "All Programs"; color: "black"; font.pixelSize: 12; font.weight: Font.DemiBold }
            }
            MouseArea { id: moreTouch; anchors.fill: parent; hoverEnabled: true; onClicked: panel.all = !panel.all }
            Accessible.role: Accessible.Button
            Accessible.name: panel.all ? "Back" : "All Programs"
        }
    }

    // ---- Search field
    Rectangle {
        anchors { left: white.left; right: white.right; bottom: parent.bottom; bottomMargin: 6 }
        height: 28
        radius: 2
        color: "white"
        border { width: 1; color: field.activeFocus ? "#4f7fae" : "#6b8099" }
        Text {
            visible: field.text === ""
            anchors { left: parent.left; leftMargin: 9; verticalCenter: parent.verticalCenter }
            text: "Search programs and files"; color: "#6d6d6d"; font { pixelSize: 12; italic: true }
        }
        TextInput {
            id: field
            focus: true
            anchors { fill: parent; leftMargin: 9; rightMargin: 28 }
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            color: "black"; selectionColor: "#3399ff"; selectedTextColor: "white"
            font.pixelSize: 12
            onTextChanged: panel.plasmoid.search.query = text
            Keys.onPressed: event => {
                event.accepted = true;
                if (event.key === Qt.Key_Escape) { if (panel.typed) text = ""; else if (panel.all) panel.all = false; else panel.done(); }
                else if (event.key === Qt.Key_Down) list.currentIndex = Math.min(list.count - 1, list.currentIndex + 1);
                else if (event.key === Qt.Key_Up) list.currentIndex = Math.max(0, list.currentIndex - 1);
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) panel.start(panel.found, Math.max(0, list.currentIndex));
                else event.accepted = false;
            }
            Accessible.name: "Search programs and files"
        }
        Canvas {
            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
            width: 14; height: 14
            onPaint: {
                const c = getContext("2d");
                c.reset(); c.strokeStyle = "#4b7fb3"; c.lineWidth = 1.8;
                c.beginPath(); c.arc(8.5, 5.5, 4.2, 0, 2 * Math.PI); c.stroke();
                c.beginPath(); c.moveTo(5.4, 8.6); c.lineTo(1, 13); c.lineWidth = 2.4; c.stroke();
            }
        }
    }

    // ---- Right: user picture and places
    Item {
        id: person
        x: white.width + (panel.width - white.width - width) / 2
        width: 60; height: 60
        Rectangle { anchors.fill: parent; radius: 5; color: "#50ffffff"; border { width: 1; color: "#90102040" }
            opacity: panel.picture === "" ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 180 } }
            Rectangle { anchors { fill: parent; margins: 1 } color: "transparent"; radius: 4; border { width: 1; color: "#c0ffffff" } }
            Image {
                anchors { fill: parent; margins: 6 }
                source: panel.user.faceIconUrl.toString() !== "" ? panel.user.faceIconUrl : Qt.resolvedUrl("../images/user.png")
                sourceSize: Qt.size(128, 128)
                fillMode: Image.PreserveAspectCrop
                onStatusChanged: if (status === Image.Error) source = Qt.resolvedUrl("../images/user.png")
            }
        }
        Kirigami.Icon { anchors { fill: parent; margins: 2 } source: panel.picture || "folder"; opacity: panel.picture === "" ? 0 : 1; Behavior on opacity { NumberAnimation { duration: 180 } } }
        MouseArea { anchors.fill: parent; onClicked: panel.plasmoid.settings("kcm_users") }
    }
    Column {
        anchors { left: white.right; leftMargin: 6; right: parent.right; top: person.bottom; topMargin: 6 }
        Place { text: panel.user.fullName || panel.user.loginName; icon: "user-home"; command: "xdg-open \"$HOME\"" }
        Place { text: "Documents"; icon: "folder-documents"; command: "xdg-open \"$(xdg-user-dir DOCUMENTS)\"" }
        Place { text: "Pictures"; icon: "folder-pictures"; command: "xdg-open \"$(xdg-user-dir PICTURES)\"" }
        Place { text: "Music"; icon: "folder-music"; command: "xdg-open \"$(xdg-user-dir MUSIC)\"" }
        Groove {}
        Place { text: "Games"; icon: "folder-games"; command: "dolphin applications:/Games" }
        Place { text: "Computer"; icon: "computer"; command: "dolphin remote:/ --select / || dolphin /" }
        Groove {}
        Place { text: "Control Panel"; icon: "preferences-system"; settings: true }
        Place { text: "Devices and Printers"; icon: "preferences-devices-printer"; settings: true; command: "kcm_printer_manager" }
        Place { text: "Default Programs"; icon: "preferences-desktop-default-applications"; settings: true; command: "kcm_componentchooser" }
        Place { text: "Help and Support"; icon: "help-browser"; command: "xdg-open https://userbase.kde.org/" }
    }

    // ---- Shut down
    Row {
        anchors { left: white.right; leftMargin: 14; bottom: parent.bottom; bottomMargin: 8 }
        Power { id: off; width: 84; text: "Shut down"; first: true; onClicked: { panel.done(); panel.session.requestShutdown(); } }
        Power { id: arrow; width: 22; text: "▸"; onClicked: choices.openRelative() }
    }
    PlasmaExtras.Menu {
        id: choices
        visualParent: arrow
        placement: PlasmaExtras.Menu.RightPosedBottomAlignedPopup
        PlasmaExtras.MenuItem { text: "Switch user"; visible: panel.session.canSwitchUser; onClicked: { panel.done(); panel.session.switchUser(); } }
        PlasmaExtras.MenuItem { text: "Log off"; onClicked: { panel.done(); panel.session.requestLogout(); } }
        PlasmaExtras.MenuItem { text: "Lock"; onClicked: { panel.done(); panel.session.lock(); } }
        PlasmaExtras.MenuItem { separator: true }
        PlasmaExtras.MenuItem { text: "Restart"; onClicked: { panel.done(); panel.session.requestReboot(); } }
        PlasmaExtras.MenuItem { separator: true }
        PlasmaExtras.MenuItem { text: "Sleep"; visible: panel.session.canSuspend; onClicked: { panel.done(); panel.session.suspend(); } }
        PlasmaExtras.MenuItem { text: "Hibernate"; visible: panel.session.canHibernate; onClicked: { panel.done(); panel.session.hibernate(); } }
    }
    PlasmaExtras.Menu {
        id: pinning
        property string app
        readonly property var model: panel.plasmoid.apps.favoritesModel
        placement: PlasmaExtras.Menu.BottomPosedLeftAlignedPopup
        PlasmaExtras.MenuItem {
            readonly property bool there: pinning.app !== "" && panel.plasmoid.open && panel.plasmoid.isPinned(pinning.app)
            text: there ? "Unpin this program from taskbar" : "Pin to Taskbar"
            onClicked: panel.plasmoid.pin(pinning.app, !there)
        }
        PlasmaExtras.MenuItem {
            text: pinning.app !== "" && pinning.model.isFavorite(pinning.app) ? "Unpin from Start Menu" : "Pin to Start Menu"
            onClicked: pinning.model.isFavorite(pinning.app) ? pinning.model.removeFavorite(pinning.app) : pinning.model.addFavorite(pinning.app)
        }
    }

    component Line: Rectangle { width: parent ? parent.width - 16 : 0; x: 8; height: 1; color: "#d6e5f5" }
    component Groove: Item {
        width: parent.width; height: 7
        Rectangle { y: 3; x: 6; width: parent.width - 12; height: 1; color: "#60102038" }
        Rectangle { y: 4; x: 6; width: parent.width - 12; height: 1; color: "#50ffffff" }
    }
    component App: Item {
        id: app
        required property int index
        required property var model
        property var source
        width: parent.width
        height: visible ? 37 : 0
        Rectangle { anchors.fill: parent; radius: 3; visible: touch.containsMouse; border { width: 1; color: "#aecff7" }
            gradient: Gradient { GradientStop { position: 0; color: "#fafcff" } GradientStop { position: 1; color: "#dfebfb" } } }
        Kirigami.Icon { x: 5; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; source: app.model.decoration }
        Text { anchors { left: parent.left; leftMargin: 44; right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
            text: app.model.display; elide: Text.ElideRight; color: "black"; font.pixelSize: 12; textFormat: Text.PlainText }
        MouseArea {
            id: touch
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.LeftButton) { panel.start(app.source, app.index); return; }
                pinning.app = app.model.favoriteId; pinning.visualParent = app; pinning.openRelative();
            }
        }
        Accessible.role: Accessible.Button
        Accessible.name: model.display
    }
    component Small: Item {
        id: small
        property var icon
        property string text
        property string app: ""
        property bool lit: false
        signal clicked()
        width: parent ? parent.width : 0
        height: 22
        Rectangle { anchors.fill: parent; radius: 3; visible: small.lit || over.containsMouse; border { width: 1; color: small.lit ? "#7da2ce" : "#aecff7" }
            gradient: Gradient { GradientStop { position: 0; color: small.lit ? "#dcebfc" : "#fafcff" } GradientStop { position: 1; color: small.lit ? "#c1dbfc" : "#dfebfb" } } }
        Kirigami.Icon { x: 5; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; source: small.icon }
        Text { anchors { left: parent.left; leftMargin: 27; right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
            text: small.text; elide: Text.ElideRight; color: "black"; font.pixelSize: 12; textFormat: Text.PlainText }
        MouseArea {
            id: over
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.LeftButton) small.clicked();
                else if (small.app !== "") { pinning.app = small.app; pinning.visualParent = small; pinning.openRelative(); }
            }
        }
        Accessible.role: Accessible.Button
        Accessible.name: text
    }
    component Place: Item {
        id: place
        property string text
        property string icon
        property string command
        property bool settings: false
        width: parent.width; height: 32
        Rectangle { anchors { fill: parent; margins: 1 } radius: 3; visible: here.containsMouse; border { width: 1; color: "#a0ffffff" }
            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#38ffffff" } GradientStop { position: .5; color: "#70ffffff" } GradientStop { position: 1; color: "#30ffffff" } } }
        Text { anchors { left: parent.left; leftMargin: 11; right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
            text: place.text; elide: Text.ElideRight; color: "white"; font.pixelSize: 13; textFormat: Text.PlainText; style: Text.Raised; styleColor: "#a0000000" }
        MouseArea {
            id: here
            anchors.fill: parent
            hoverEnabled: true
            onContainsMouseChanged: if (containsMouse) panel.picture = place.icon; else if (panel.picture === place.icon) panel.picture = ""
            onClicked: place.settings ? panel.plasmoid.settings(place.command) : panel.plasmoid.run(place.command)
        }
        Accessible.role: Accessible.Button
        Accessible.name: text
    }
    component Power: Rectangle {
        id: power
        property string text
        property bool first: false
        signal clicked()
        height: 24
        topLeftRadius: first ? 3 : 0; bottomLeftRadius: first ? 3 : 0; topRightRadius: first ? 0 : 3; bottomRightRadius: first ? 0 : 3
        border { width: 1; color: "#c0182a44" }
        readonly property real glow: tap.pressed ? 0.12 : tap.containsMouse ? 0.62 : 0.34
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, power.glow + 0.16) }
            GradientStop { position: 0.49; color: Qt.rgba(1, 1, 1, power.glow) }
            GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, power.glow * 0.45) }
            GradientStop { position: 1; color: Qt.rgba(1, 1, 1, power.glow * 0.8) }
        }
        Text { anchors.centerIn: parent; text: power.text; color: "white"; font.pixelSize: 12; style: Text.Raised; styleColor: "#a0000000" }
        MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; onClicked: power.clicked() }
        Accessible.role: Accessible.Button
        Accessible.name: text === "▸" ? "More ways to end" : text
    }
    component Bar: Rectangle {
        property var view
        anchors { right: parent.right; rightMargin: 0 }
        readonly property real part: view.height / Math.max(view.contentHeight, 1)
        visible: part < 1
        width: 8; radius: 2
        y: view.contentY - view.originY + (view.contentY - view.originY) * part
        height: Math.max(20, view.height * part)
        parent: view.contentItem
        x: view.width - 9
        color: "#d5d8dc"; border { width: 1; color: "#979797" }
    }
}
