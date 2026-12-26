// Blur: one slider for everything see-through. Opened from System Preferences and from KDE's System Settings.
import QtQuick
import QtQuick.Window
import QtQuick.Controls.Basic as Basic
import org.kde.plasma.plasma5support as P5Support

Window {
    id: win
    title: "Blur"
    width: 460; height: 190
    minimumWidth: width; maximumWidth: width
    minimumHeight: height; maximumHeight: height
    visible: true
    color: tone("#ededed", "#29292a")

    SystemPalette { id: scheme }
    readonly property bool dark: scheme.window.hslLightness < 0.5
    function tone(light, night) { return dark ? night : light; }

    property int applied: -1    // what the desktop uses
    property bool busy: false
    // One change at a time while dragging; the last position always wins
    function apply() {
        if (busy || applied < 0 || slider.value === applied) return;
        busy = true;
        applied = slider.value;
        shell.connectSource("'@DIR@/../blur.sh' " + applied);
    }
    P5Support.DataSource {
        id: shell
        engine: "executable"
        connectedSources: ["'@DIR@/../blur.sh' show"]
        onNewData: (source, data) => {
            disconnectSource(source);
            if (source.endsWith(" show")) {
                const now = parseInt(data.stdout);
                slider.value = isNaN(now) ? 10 : now;
                win.applied = slider.value;
            } else {
                win.busy = false;
                win.apply();
            }
        }
    }

    Text {
        x: 24; y: 20; width: parent.width - 48; wrapMode: Text.Wrap
        text: "Blur behind menus, panels, pop-ups and see-through windows"
        font.pixelSize: 13; color: win.tone("#222", "#e8e8e8")
    }
    Basic.Slider {
        id: slider
        x: 24; y: 56; width: parent.width - 48; height: 28
        from: 0; to: 15; stepSize: 1; snapMode: Basic.Slider.SnapAlways
        enabled: win.applied >= 0
        focus: true
        onMoved: win.apply()
        Accessible.name: "Blur"
        background: Item {
            Rectangle {
                x: 10; width: parent.width - 20; height: 5; radius: 3; anchors.verticalCenter: parent.verticalCenter
                color: win.tone("#c3c3c3", "#141415"); border { width: 1; color: win.tone("#9a9a9a", "#0c0c0c") }
                Rectangle { width: parent.width * slider.visualPosition; height: parent.height; radius: 3; color: win.tone("#5b9bea", "#4a86d6") }
            }
            Repeater {
                model: 16
                Rectangle { required property int index; x: 10 + index * (slider.width - 20) / 15; y: 24; width: 1; height: 5; color: win.tone("#a2a2a2", "#6a6a6c") }
            }
        }
        handle: Rectangle {
            x: slider.visualPosition * (slider.width - 20); y: 4
            width: 20; height: 20; radius: 10
            border { width: slider.activeFocus ? 2 : 1; color: slider.activeFocus ? "#76a7e6" : win.tone("#8c8c8c", "#161617") }
            gradient: Gradient {
                GradientStop { position: 0; color: slider.pressed ? "#e2e2e2" : "#ffffff" }
                GradientStop { position: 1; color: slider.pressed ? "#c4c4c4" : "#dcdcdc" }
            }
        }
    }
    Text { x: 28; y: 90; text: "Off"; font.pixelSize: 11; color: win.tone("#555", "#b4b4b6") }
    Text { x: parent.width - width - 28; y: 90; text: "Strong"; font.pixelSize: 11; color: win.tone("#555", "#b4b4b6") }
    Text {
        x: 24; y: 150; font.pixelSize: 12; color: win.tone("#555", "#b4b4b6")
        text: slider.value ? "Level " + slider.value + " of 15" : "Blur is off"
    }
    Rectangle {
        id: reset
        readonly property bool usable: win.applied >= 0 && slider.value !== 10
        function use() { if (usable) { slider.value = 10; win.apply(); } }
        x: parent.width - width - 24; y: 146; width: 110; height: 22; radius: 4
        activeFocusOnTab: true
        border { width: activeFocus ? 2 : 1; color: activeFocus ? "#76a7e6" : win.tone("#8c8c8c", "#161617") }
        gradient: Gradient {
            GradientStop { position: 0; color: hit.pressed && reset.usable ? win.tone("#c4c4c4", "#3c3c3e") : win.tone("#fdfdfd", "#6a6a6c") }
            GradientStop { position: 1; color: hit.pressed && reset.usable ? win.tone("#b2b2b2", "#343436") : win.tone("#dcdcdc", "#525254") }
        }
        Text { anchors.centerIn: parent; text: "Use Default"; font.pixelSize: 12; color: reset.usable ? win.tone("#333", "#ececec") : win.tone("#a4a4a4", "#8a8a8c") }
        MouseArea { id: hit; anchors.fill: parent; onClicked: reset.use() }
        Keys.onSpacePressed: use()
        Keys.onReturnPressed: use()
        Accessible.role: Accessible.Button
        Accessible.name: "Use Default"
    }
}
