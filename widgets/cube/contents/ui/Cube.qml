// One screen: the wallpaper, and a cube of four faces in front of it. Every switch is a quarter turn, however many
// desktops there are; the faces out of sight get the desktops that come next.
import QtQuick
import QtQuick3D
import org.kde.kwin as KWinComponents

Item {
    id: root
    focus: true

    readonly property QtObject targetScreen: KWinComponents.SceneView.screen
    readonly property var desktops: KWinComponents.Workspace.desktops
    property real turn: 0     // quarter turns; whole numbers are desktops, counted on past the last one
    property real away: 0     // 0: the face fills the screen exactly, 1: the camera is farthest away
    property int goal: 0

    function indexOf(desktop) { return Math.max(0, desktops.findIndex(d => d === desktop)); }
    function wrap(i, n) { return ((i % n) + n) % n; }
    function go(desktop) {
        // The short way round, so the last desktop is next to the first
        const n = desktops.length;
        let steps = wrap(indexOf(desktop) - goal, n);
        if (steps > n / 2) steps -= n;
        goal += steps;
        motion.running = true;
    }
    Component.onCompleted: {
        const mine = effect.fromScreen === null || effect.fromScreen === targetScreen;
        const current = KWinComponents.Workspace.currentDesktopForScreen(targetScreen);
        goal = indexOf(mine ? effect.from : current);
        turn = goal;
        if (mine) go(current);
    }
    Connections {
        target: KWinComponents.Workspace
        function onCurrentDesktopChanged(previous, current, screen) { if (!screen || screen === root.targetScreen) root.go(current); }
    }
    // The cube hangs on a spring: it swings past the desktop, back, and comes to rest. Another switch only moves the goal,
    // so it goes on from where it is and as fast as it is
    FrameAnimation {
        id: motion
        running: false
        property real speed: 0
        property real pull: 0           // how fast the camera goes away or comes back
        readonly property real spring: 5.4 / Math.max(0.05, effect.duration / 1000)   // follows the animation speed
        readonly property real damping: 0.42
        onTriggered: {
            let left = Math.min(0.05, frameTime);
            while (left > 0) {
                const t = Math.min(0.004, left);
                left -= t;
                speed += (spring * spring * (root.goal - root.turn) - 2 * damping * spring * speed) * t;
                root.turn += speed * t;
                const far = Math.min(1, Math.abs(root.goal - root.turn) * 2.2 + Math.abs(speed) / spring * 0.9);
                pull += (spring * spring * 2.2 * (far - root.away) - 3 * spring * pull) * t;
                root.away = Math.max(0, root.away + pull * t);
            }
            if (Math.abs(root.goal - root.turn) < 0.0006 && Math.abs(speed) < 0.01 && root.away < 0.002) {
                root.turn = root.goal; root.away = speed = pull = 0;
                running = false;
                Qt.callLater(effect.stop);
            }
        }
    }

    KWinComponents.DesktopBackground {
        anchors.fill: parent
        visible: picture.status !== Image.Ready
        activity: KWinComponents.Workspace.currentActivity
        desktop: KWinComponents.Workspace.currentDesktop
        outputName: root.targetScreen.name
    }
    Rectangle {
        anchors.fill: parent
        visible: picture.status === Image.Ready
        color: { const c = picture.wallpaper ? picture.wallpaper.color.split(",") : []; return c.length > 2 ? Qt.rgba(c[0] / 255, c[1] / 255, c[2] / 255, 1) : "black"; }
        Wallpaper { id: picture; anchors.fill: parent; screen: root.targetScreen; wallpaper: effect.wallpaperFor(root.targetScreen) }
    }

    View3D {
        id: view
        anchors.fill: parent
        renderMode: View3D.Offscreen   // as in KWin's own cube: the other modes come out upside down
        environment: SceneEnvironment {
            backgroundMode: SceneEnvironment.Transparent
            antialiasingMode: SceneEnvironment.MSAA
            antialiasingQuality: SceneEnvironment.High
        }
        PerspectiveCamera {
            readonly property real angle: root.turn * Math.PI / 2
            readonly property real radius: view.width / 2 + view.height / 2 / Math.tan(fieldOfView * Math.PI / 360) + root.away * view.width * 0.6
            clipNear: 10
            clipFar: 100000
            eulerRotation.y: root.turn * 90
            position: Qt.vector3d(Math.sin(angle) * radius, 0, Math.cos(angle) * radius)
        }
        Repeater3D {
            model: 4
            Model {
                id: face
                required property int index
                readonly property int base: Math.floor(root.turn) - 1
                readonly property int slot: base + root.wrap(index - base, 4)
                readonly property QtObject desktop: root.desktops[root.wrap(slot, root.desktops.length)] ?? null
                source: "#Rectangle"
                scale: Qt.vector3d(view.width / 100, view.height / 100, 1)
                eulerRotation.y: index * 90
                position: Qt.vector3d(Math.sin(index * Math.PI / 2) * view.width / 2, 0, Math.cos(index * Math.PI / 2) * view.width / 2)
                materials: DefaultMaterial {
                    lighting: DefaultMaterial.NoLighting
                    diffuseMap: Texture {
                        sourceItem: Item {
                            width: view.width; height: view.height
                            Repeater {
                                model: KWinComponents.WindowFilterModel {
                                    activity: KWinComponents.Workspace.currentActivity
                                    desktop: face.desktop
                                    screenName: root.targetScreen.name
                                    windowModel: KWinComponents.WindowModel { }
                                }
                                KWinComponents.WindowThumbnail {
                                    required property QtObject window
                                    wId: window.internalId
                                    x: window.x - root.targetScreen.geometry.x
                                    y: window.y - root.targetScreen.geometry.y
                                    z: window.stackingOrder
                                    visible: !window.minimized && !window.hidden
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
