// Turns a cube whenever the desktop changes. The faces and camera are in Cube.qml.
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.kwin as KWinComponents

KWinComponents.SceneEffect {
    id: effect

    readonly property int duration: Kirigami.Units.longDuration * 3   // follows the animation speed in System Settings
    property QtObject from: null         // the desktop and screen the first turn starts on
    property QtObject fromScreen: null
    property var wallpapers: []          // [{ x, y, image, fill, color }], one per screen
    delegate: Cube { }

    function wallpaperFor(screen) {
        return wallpapers.find(w => w.x === screen.geometry.x && w.y === screen.geometry.y) || null;
    }
    // Decoded ahead of time, so that it is there in the first picture of a turn
    readonly property Instantiator ready: Instantiator {
        model: KWinComponents.Workspace.screens
        delegate: Wallpaper { required property var modelData; screen: modelData; wallpaper: effect.wallpaperFor(modelData) }
    }
    // Only a plain picture is read; for the other kinds Cube.qml shows Plasma's own background
    readonly property KWinComponents.DBusCall ask: KWinComponents.DBusCall {
        service: "org.kde.plasmashell"; path: "/PlasmaShell"; dbusInterface: "org.kde.PlasmaShell"; method: "evaluateScript"
        arguments: ["print(JSON.stringify(desktopsForActivity(currentActivity()).filter(function (d) { return d.screen >= 0 && d.wallpaperPlugin == 'org.kde.image'; }).map(function (d) {"
            + "var g = screenGeometry(d.screen); d.currentConfigGroup = ['Wallpaper', 'org.kde.image', 'General'];"
            + "return { x: g.x, y: g.y, image: String(d.readConfig('Image')), fill: Number(d.readConfig('FillMode', 2)), color: String(d.readConfig('Color', '0,0,0')) }; })))"]
        onFinished: reply => {
            const text = String(reply[0]).trim();
            if (text === JSON.stringify(effect.wallpapers)) return;
            try { effect.wallpapers = JSON.parse(text); } catch (e) { effect.wallpapers = []; }
        }
    }
    readonly property Timer first: Timer { interval: 4000; running: true; onTriggered: effect.ask.call() }
    // Never leave the screen covered if a turn is cut short, for example by unplugging a screen
    readonly property Timer safety: Timer { interval: effect.duration * 5 + 1500; onTriggered: effect.visible = false }

    function stop() { safety.stop(); visible = false; }

    readonly property Connections watch: Connections {
        target: KWinComponents.Workspace
        function onCurrentDesktopChanged(previous, current, screen) {
            // A window that is being carried to another desktop stays under the pointer
            const w = KWinComponents.Workspace.activeWindow;
            if (effect.duration <= 0 || !previous || (w && w.move)) return;
            effect.ask.call();
            effect.safety.restart();
            if (effect.visible) return;   // Cube.qml goes on from where it is
            effect.from = previous;
            effect.fromScreen = screen;
            effect.visible = true;
        }
    }
}
