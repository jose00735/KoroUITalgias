// How strongly the glass blurs what is behind it. Every change works at once.
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.plasma.plasma5support as P5Support

Rectangle {
    id: win
    readonly property string tool: "'" + decodeURIComponent(Qt.resolvedUrl("../blur.sh").toString().replace("file://", "")).replace(/'/g, "'\\''") + "' "
    property int applied: -1        // what the desktop uses; 0 is off
    property int strength: 8        // what the slider shows, also while blur is off
    property bool busy: false
    readonly property int wanted: glass.checked ? strength : 0
    color: "white"

    // One change at a time while dragging; the last position always wins
    function apply() {
        if (busy || applied < 0 || wanted === applied) return;
        busy = true;
        applied = wanted;
        shell.connectSource(tool + applied);
    }
    P5Support.DataSource {
        id: shell
        engine: "executable"
        connectedSources: [win.tool + "show"]
        onNewData: (source, data) => {
            disconnectSource(source);
            if (source.endsWith(" show")) {
                const now = parseInt(data.stdout);
                if (now > 0) win.strength = now;
                glass.checked = now !== 0;
                win.applied = isNaN(now) ? 8 : now;
            } else {
                win.busy = false;
                win.apply();
            }
        }
    }
    component Words: Text { color: "#1e1e1e"; font { family: "Segoe UI"; pixelSize: 12 } }

    Text { x: 26; y: 20; text: "Change how blurry the glass is"; color: "#003399"; font { family: "Segoe UI"; pixelSize: 16 } }
    Words { x: 26; y: 50; width: parent.width - 52; wrapMode: Text.WordWrap; text: "This applies to window borders, the taskbar, the Start menu and other see-through parts. You see each change right away." }
    QQC2.CheckBox {
        id: glass
        x: 24; y: 92; text: "Blur what is behind the glass"; checked: true; enabled: win.applied >= 0
        onToggled: win.apply()
    }
    Words { id: label; x: 26; y: 136; text: "Blur strength:"; opacity: slider.enabled ? 1 : 0.5 }
    QQC2.Slider {
        id: slider
        x: 126; y: 130; width: Math.min(340, parent.width - 220); height: 26
        from: 1; to: 15; stepSize: 1; snapMode: QQC2.Slider.SnapAlways
        enabled: glass.checked && win.applied >= 0
        value: win.strength
        onMoved: { win.strength = value; win.apply(); }
        Accessible.name: "Blur strength"
    }
    Words { x: slider.x + slider.width + 12; y: 136; text: win.strength + " of 15"; opacity: label.opacity }
    Words { x: slider.x; y: 158; text: "Weak"; color: "#5a6f8a" }
    Words { x: slider.x + slider.width - width; y: 158; text: "Strong"; color: "#5a6f8a" }
    QQC2.Button {
        x: 26; y: 196; text: "Restore defaults"
        enabled: win.applied >= 0 && win.wanted !== 8
        onClicked: { win.strength = 8; glass.checked = true; win.apply(); }
    }
}
