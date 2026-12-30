// Sound: this computer's volume, output and programs and, over Bluetooth, the speaker's own controls (see ../../../koroui-speaker).
// It takes the place of Plasma's volume symbol; "koroui speaker add" hides that one.
import QtQuick
import QtQuick.Layouts
import org.kde.kcmutils as KCMUtils
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels
import org.kde.plasma.components as PC
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasmoid
import org.kde.plasma.private.volume as Volume
import org.kde.plasma.workspace.dbus as DBus

PlasmoidItem {
    id: root

    // ---- The speaker
    DBus.Properties {
        id: link
        busType: DBus.BusType.Session
        service: "org.koroui.Speaker"; path: "/org/koroui/Speaker"; iface: "org.koroui.Speaker"
    }
    // If the service ends (an update, for example), asking for something starts it again
    DBus.DBusServiceWatcher { id: watcher; busType: DBus.BusType.Session; watchedService: "org.koroui.Speaker" }
    Timer { interval: 5000; repeat: true; running: !watcher.registered; onTriggered: root.order("Refresh") }
    readonly property var speaker: link.properties
    readonly property bool paired: speaker.Paired ?? false
    readonly property bool connected: speaker.Connected ?? false
    // Values arrive wrapped, so make plain ones of them: a wrapped "false" counts as true, and a wrapped 7 is not === 7
    function text(value) { return value === undefined ? "" : "" + value; }
    readonly property string speakerName: text(speaker.Name) || "Speaker"
    readonly property string problem: text(speaker.Problem)
    readonly property string colour: text(speaker.Colour)
    readonly property string effect: text(speaker.Effect) || "off"
    readonly property int steps: speaker.Volume ?? -1
    readonly property int light: speaker.Light ?? 1
    readonly property bool hushed: speaker.Muted ?? false
    readonly property bool bass: speaker.Bass ?? false
    function order(name, ...values) {
        DBus.SessionBus.asyncCall({ service: "org.koroui.Speaker", path: "/org/koroui/Speaker", iface: "org.koroui.Speaker", member: name, arguments: values });
    }
    function stepSpeaker(by) { order("StepVolume", new DBus.int32(by)); }

    // ---- This computer
    readonly property var sink: Volume.PreferredDevice.sink
    readonly property int full: 65536
    readonly property int percent: sink ? Math.round(sink.volume / full * 100) : 0
    function setPercent(p) {
        if (!sink) return;
        sink.muted = p === 0;
        sink.volume = Math.round(Math.max(0, Math.min(100, p)) / 100 * full);
    }

    readonly property string symbol: Volume.AudioIcon.forVolume(percent, !sink || sink.muted, "")
    Plasmoid.icon: symbol
    toolTipMainText: "Sound"
    toolTipSubText: "This computer: " + (sink ? (sink.muted ? "muted" : percent + "%") : "no sound output")
        + (paired ? "\n" + speakerName + ": " + (connected ? (hushed ? "muted" : steps + " of " + speaker.VolumeMax) : "not connected") : "")
    switchWidth: Kirigami.Units.gridUnit * 14
    switchHeight: Kirigami.Units.gridUnit * 12

    compactRepresentation: MouseArea {
        id: compact
        property int turned: 0
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton) root.expanded = !root.expanded;
            else if (root.sink) root.sink.muted = !root.sink.muted;
        }
        // The same steps, sound and pop-up as the volume keys
        onWheel: wheel => {
            turned += wheel.angleDelta.y;
            for (; turned >= 120; turned -= 120) Volume.GlobalService.volumeUp();
            for (; turned <= -120; turned += 120) Volume.GlobalService.volumeDown();
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height, Kirigami.Units.iconSizes.smallMedium); height: width
            source: root.symbol
            active: compact.containsMouse
        }
        hoverEnabled: true
    }

    fullRepresentation: PlasmaExtras.Representation {
        id: full
        Layout.preferredWidth: Kirigami.Units.gridUnit * 19
        Layout.minimumWidth: Kirigami.Units.gridUnit * 16
        Layout.preferredHeight: column.implicitHeight + Kirigami.Units.largeSpacing * 2
        Layout.minimumHeight: Layout.preferredHeight
        Layout.maximumHeight: Layout.preferredHeight
        collapseMarginsHint: true

        // Name, slider with a mute button, number
        component Level: ColumnLayout {
            id: level
            property string title
            property string detail
            property string shown
            property bool muted: false
            property int to: 100
            property int value: 0
            signal wanted(int value)
            signal muteClicked()
            spacing: 0
            RowLayout {
                PC.Label { Layout.fillWidth: true; text: level.title; elide: Text.ElideRight; font.weight: Font.Medium }
                PC.Label { text: level.detail; opacity: 0.7; elide: Text.ElideRight; Layout.maximumWidth: full.width / 2 }
            }
            RowLayout {
                spacing: Kirigami.Units.smallSpacing
                PC.ToolButton {
                    icon.name: level.muted ? "audio-volume-muted" : "audio-volume-high"
                    text: level.muted ? "Unmute" : "Mute"
                    display: PC.AbstractButton.IconOnly
                    onClicked: level.muteClicked()
                    Accessible.name: text + " " + level.title
                }
                PC.Slider {
                    id: slider
                    Layout.fillWidth: true
                    from: 0; to: level.to; stepSize: 1
                    opacity: level.muted ? 0.5 : 1
                    Accessible.name: level.title
                    onMoved: level.wanted(value)
                    // Follows the outside, except while it is held
                    Binding { target: slider; property: "value"; value: level.value; when: !slider.pressed; restoreMode: Binding.RestoreNone }
                }
                PC.Label { text: slider.pressed ? Math.round(slider.value) + level.shown : level.value + level.shown; horizontalAlignment: Text.AlignRight; Layout.minimumWidth: Kirigami.Units.gridUnit * 2 }
            }
        }

        ColumnLayout {
            id: column
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Kirigami.Units.largeSpacing }
            spacing: Kirigami.Units.largeSpacing

            Level {
                Layout.fillWidth: true
                visible: root.sink
                title: "This computer"
                detail: root.sink ? root.sink.description : ""
                shown: "%"
                muted: root.sink?.muted ?? false
                value: root.percent
                onWanted: v => root.setPercent(v)
                onMuteClicked: root.sink.muted = !root.sink.muted
            }
            PC.Label { visible: !root.sink; Layout.fillWidth: true; wrapMode: Text.Wrap; text: "This computer has no sound output right now."; opacity: 0.7 }
            RowLayout {
                visible: outputs.count > 1
                PC.Label { text: "Plays on" }
                PC.ComboBox {
                    id: outputs
                    Layout.fillWidth: true
                    implicitWidth: Kirigami.Units.gridUnit * 8
                    Accessible.name: "Plays on"
                    model: Volume.SinkModel { id: sinks }
                    textRole: "Description"
                    function find() {
                        const role = sinks.KItemModels.KRoleNames.role("PulseObject");
                        for (let i = 0; i < sinks.rowCount(); ++i) if (sinks.data(sinks.index(i, 0), role) === root.sink) return i;
                        return -1;
                    }
                    // Asks again when outputs come and go
                    currentIndex: count, root.sink, find()
                    onActivated: i => {
                        const chosen = sinks.data(sinks.index(i, 0), sinks.KItemModels.KRoleNames.role("PulseObject"));
                        chosen.default = true; chosen.switchStreams();
                        currentIndex = Qt.binding(() => (count, root.sink, find()));
                    }
                }
            }
            Kirigami.Separator { Layout.fillWidth: true; visible: root.paired }

            Level {
                Layout.fillWidth: true
                visible: root.connected
                title: root.speakerName
                detail: "the speaker itself"
                shown: ""
                muted: root.hushed
                to: root.speaker.VolumeMax ?? 50
                value: Math.max(0, root.steps)
                onWanted: v => root.order("SetVolume", new DBus.int32(v))
                onMuteClicked: root.order("SetMuted", new DBus.bool(!root.hushed))
            }
            RowLayout {
                visible: root.paired && !root.connected
                spacing: Kirigami.Units.largeSpacing
                Kirigami.Icon { source: Qt.resolvedUrl("../icons/koroui-speaker.svg"); isMask: true; color: Kirigami.Theme.textColor; opacity: 0.6; Layout.preferredWidth: Kirigami.Units.iconSizes.medium; Layout.preferredHeight: width }
                PC.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: root.problem === "busy" ? root.speakerName + " refused the connection. Another device may be controlling it, such as the Samsung app on a phone. This tries again by itself."
                        : root.problem ? root.speakerName + " did not answer. This tries again by itself."
                        : root.speakerName + " is off or playing for another device. Its controls appear when it connects to this computer."
                }
            }

            RowLayout {
                visible: root.connected
                Layout.alignment: Qt.AlignHCenter
                Repeater {
                    model: [["media-skip-backward", "Previous", "previous"], ["media-playback-start", "Play or pause", "play_pause"], ["media-skip-forward", "Next", "next"]]
                    PC.ToolButton {
                        required property var modelData
                        icon.name: modelData[0]; text: modelData[1]; display: PC.AbstractButton.IconOnly
                        onClicked: root.order("Press", modelData[2])
                        PC.ToolTip { text: parent.text }
                    }
                }
            }

            GridLayout {
                visible: root.connected
                Layout.fillWidth: true
                columns: 2
                rowSpacing: Kirigami.Units.smallSpacing
                columnSpacing: Kirigami.Units.largeSpacing

                PC.Label { text: "Bass boost" }
                PC.Switch {
                    Accessible.name: "Bass boost"
                    checked: root.bass
                    onToggled: { root.order("SetBass", new DBus.bool(checked)); checked = Qt.binding(() => root.bass); }
                }

                PC.Label { text: "Lights" }
                PC.ComboBox {
                    id: lights
                    implicitWidth: Kirigami.Units.gridUnit * 8
                    readonly property var modes: [1, 2, 3, 4, 5, 7]
                    Layout.fillWidth: true
                    Accessible.name: "Lights"
                    model: ["Ambient", "Party", "Dance", "Thunderbolt", "Star", "One color"]
                    currentIndex: modes.indexOf(root.light)
                    onActivated: i => { root.order("SetLight", new DBus.int32(modes[i])); currentIndex = Qt.binding(() => modes.indexOf(root.light)); }
                }
                Item { visible: colours.visible }
                Row {
                    id: colours
                    visible: root.light === 7
                    spacing: Kirigami.Units.smallSpacing
                    Repeater {
                        model: [["ff0000", "Red"], ["ff6a00", "Orange"], ["ffd000", "Yellow"], ["00ff2a", "Green"], ["00d5ff", "Light blue"], ["0030ff", "Blue"], ["b400ff", "Purple"], ["ffffff", "White"]]
                        Rectangle {
                            id: dot
                            required property var modelData
                            width: Kirigami.Units.iconSizes.small; height: width; radius: width / 2
                            color: "#" + modelData[0]
                            activeFocusOnTab: true
                            border { width: root.colour === modelData[0] || activeFocus ? 2 : 1; color: root.colour === modelData[0] || activeFocus ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.35) }
                            function use() { root.order("SetColour", modelData[0]); }
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData[1]
                            Keys.onReturnPressed: use()
                            Keys.onSpacePressed: use()
                            MouseArea { anchors { fill: parent; margins: -2 } onClicked: dot.use() }
                        }
                    }
                }

                PC.Label { text: "DJ effect" }
                PC.ComboBox {
                    implicitWidth: Kirigami.Units.gridUnit * 8
                    readonly property var names: ["off", "noise", "filter", "crush", "chorus", "wah"]
                    Layout.fillWidth: true
                    Accessible.name: "DJ effect"
                    model: ["Off", "Noise", "Filter", "Crush", "Chorus", "Wah-wah"]
                    currentIndex: names.indexOf(root.effect)
                    onActivated: i => { root.order("SetEffect", names[i]); currentIndex = Qt.binding(() => names.indexOf(root.effect)); }
                }
            }

            // Programs that play something
            Kirigami.Separator { Layout.fillWidth: true; visible: programs.count > 0 }
            ListView {
                id: programs
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(contentHeight, Kirigami.Units.gridUnit * 11)
                visible: count > 0
                clip: true
                interactive: contentHeight > height
                spacing: Kirigami.Units.smallSpacing
                model: Volume.PulseObjectFilterModel { filters: [{ role: "VirtualStream", value: false }]; sourceModel: Volume.SinkInputModel {} }
                delegate: Level {
                    required property var model
                    readonly property var stream: model.PulseObject
                    width: ListView.view.width
                    title: stream?.client?.name || model.Name || "Program"
                    detail: stream?.client && model.Name !== stream.client.name ? model.Name : ""
                    shown: "%"
                    muted: stream?.muted ?? false
                    value: stream ? Math.round(stream.volume / root.full * 100) : 0
                    onWanted: v => { stream.muted = v === 0; stream.volume = Math.round(v / 100 * root.full); }
                    onMuteClicked: stream.muted = !stream.muted
                }
            }

            RowLayout {
                Layout.fillWidth: true
                PC.ToolButton { icon.name: "configure"; text: "Sound settings"; onClicked: { root.expanded = false; KCMUtils.KCMLauncher.openSystemSettings("kcm_pulseaudio"); } }
                Item { Layout.fillWidth: true }
            // It cannot be turned on again from here, so one accidental click is not enough
            PC.Button {
                id: off
                property bool sure: false
                visible: root.connected
                Layout.alignment: Qt.AlignRight
                icon.name: "system-shutdown"
                text: sure ? "Really turn it off?" : "Turn the speaker off"
                onClicked: if (sure) { sure = false; root.order("PowerOff"); } else sure = true
                Timer { interval: 4000; running: off.sure; onTriggered: off.sure = false }
                PC.ToolTip { text: "Only its own button or the TV turns it on again" }
            }
            }
        }
    }
}
