// The big rounded square with a white picture and sixteen little blocks for volume and brightness.
// Takes the place of Plasma's own pop-up through the import path; without it Plasma shows its normal one.
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.workspace.osd

OsdWindow {
    id: osd
    // What Plasma sets
    property int timeout: 1500
    property var osdValue
    property int osdMaxValue: 100
    property string osdAdditionalText: ""
    property string icon
    property bool showingProgress: false

    readonly property real level: showingProgress ? Math.max(0, Number(osdValue) || 0) : 0
    readonly property bool isVolume: icon.startsWith("audio-volume")
    readonly property bool muted: icon === "audio-volume-muted"
    readonly property bool isScreen: icon.startsWith("video-display-brightness")
    readonly property bool isKeyboard: icon.startsWith("input-keyboard-brightness")
    readonly property string words: (showingProgress ? osdAdditionalText : muted ? "" : String(osdValue ?? "")) || ""

    width: 200; height: 200
    // The window draws its background from the Plasma style and blurs what is behind that shape: give it the dark square
    function bezelled(item) {
        for (const child of item.children) {
            if (child === bezel) continue;
            if (child.imagePath !== undefined) child.imagePath = Qt.resolvedUrl("bezel.svg").toString().replace("file://", "");
            bezelled(child);
        }
    }
    onVisibleChanged: bezelled(contentItem)
    Component.onCompleted: bezelled(contentItem)

    Item {
        id: bezel
        parent: osd.contentItem
        anchors.fill: parent

        Canvas {
            id: picture
            visible: osd.isVolume || osd.isScreen || osd.isKeyboard
            anchors.horizontalCenter: parent.horizontalCenter
            y: 34; width: 110; height: 96
            readonly property string what: osd.muted ? "muted" : osd.isVolume ? "volume" + (osd.level <= 0 ? 0 : osd.level <= 33 ? 1 : osd.level <= 66 ? 2 : 3) : osd.isScreen ? "screen" : "keyboard"
            onWhatChanged: requestPaint()
            onVisibleChanged: requestPaint()
            onPaint: {
                const c = getContext("2d");
                c.reset();
                c.fillStyle = c.strokeStyle = "#f4f4f4";
                c.lineCap = "round"; c.lineJoin = "round";
                if (what === "muted" || what.startsWith("volume")) {
                    const waves = what === "muted" ? 0 : Number(what[6]);
                    c.beginPath(); c.moveTo(6, 34); c.lineTo(22, 34); c.lineTo(46, 12); c.lineTo(46, 84); c.lineTo(22, 62); c.lineTo(6, 62); c.closePath(); c.fill();
                    c.lineWidth = 6;
                    for (let i = 0; i < waves; i++) { c.beginPath(); c.arc(44, 48, 18 + i * 15, -0.72, 0.72); c.stroke(); }
                    if (what === "muted") { c.beginPath(); c.moveTo(62, 36); c.lineTo(86, 60); c.moveTo(86, 36); c.lineTo(62, 60); c.stroke(); }
                } else {
                    const y = what === "screen" ? 48 : 40;
                    c.beginPath(); c.arc(55, y, 17, 0, 7); c.fill();
                    c.lineWidth = 6;
                    for (let i = 0; i < 8; i++) {
                        const a = i * Math.PI / 4;
                        if (what === "keyboard" && Math.sin(a) > 0.5) continue;
                        c.beginPath(); c.moveTo(55 + 27 * Math.cos(a), y + 27 * Math.sin(a)); c.lineTo(55 + 37 * Math.cos(a), y + 37 * Math.sin(a)); c.stroke();
                    }
                    if (what === "keyboard") { c.beginPath(); c.moveTo(18, 80); c.lineTo(92, 80); c.stroke(); }
                }
            }
        }
        Kirigami.Icon {
            visible: !picture.visible && osd.icon !== "" && valid
            anchors.horizontalCenter: parent.horizontalCenter
            y: 36; width: 88; height: 88
            source: osd.icon
            isMask: !/^(org\.|vlc|spotify|firefox|elisa)/.test(osd.icon)
            color: "#f4f4f4"
        }
        Text {
            visible: text !== ""
            anchors { left: parent.left; right: parent.right; margins: 12 }
            y: osd.showingProgress ? 140 : osd.icon === "" ? 0 : 138
            height: osd.icon === "" && !osd.showingProgress ? parent.height : implicitHeight
            verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignHCenter
            text: osd.words
            textFormat: Text.PlainText
            wrapMode: Text.Wrap; maximumLineCount: osd.showingProgress ? 1 : 3; elide: Text.ElideRight
            color: "#f4f4f4"
            font { family: Kirigami.Theme.defaultFont.family; pixelSize: osd.icon === "" ? 20 : 14; weight: Font.Medium }
        }
        // Sixteen blocks; the last one lit can be partly lit, a quarter at a time
        Row {
            visible: osd.showingProgress || osd.muted
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 20 }
            spacing: 1
            Repeater {
                model: 16
                Rectangle {
                    required property int index
                    readonly property real lit: Math.max(0, Math.min(1, Math.round((osd.level / Math.max(1, osd.osdMaxValue) * 16 - index) * 4) / 4))
                    width: 9; height: 7
                    color: "#70000000"
                    // Louder than normal
                    readonly property bool over: osd.isVolume && (index + 1) / 16 * osd.osdMaxValue > 100.5
                    Rectangle { height: parent.height; width: parent.width * parent.lit; color: parent.over ? "#ffb14a" : "#f4f4f4" }
                }
            }
        }
    }
}
