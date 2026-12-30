// Volume and brightness on a small sheet of Aero glass, with the bar of the Windows 7 volume mixer.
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
    readonly property bool muted: icon === "audio-volume-muted"
    readonly property bool isVolume: icon.startsWith("audio-volume")
    readonly property bool bar: showingProgress || muted
    readonly property string title: osdAdditionalText !== "" ? osdAdditionalText : muted ? "Mute" : isVolume ? "Volume" : icon.startsWith("video-display-brightness") ? "Brightness" : icon.startsWith("input-keyboard-brightness") ? "Keyboard light" : ""

    width: 320; height: 74

    component Words: Text {
        color: "#0c1a2b"; style: Text.Outline; styleColor: "#c8ffffff"
        textFormat: Text.PlainText; elide: Text.ElideRight
        font { family: "Segoe UI"; pixelSize: 13 }
    }

    // The window draws the glass of the Plasma style behind this
    Item {
        parent: osd.contentItem
        anchors.fill: parent

        Kirigami.Icon {
            id: picture
            x: 16; anchors.verticalCenter: parent.verticalCenter
            width: 36; height: 36
            visible: osd.icon !== ""
            source: osd.icon
        }
        Words {
            visible: osd.bar
            x: 66; y: 13; width: 180
            text: osd.title
        }
        Words {
            visible: osd.showingProgress
            anchors { right: parent.right; rightMargin: 18 } y: 13
            text: Math.round(osd.level) + "%"
        }
        Words {
            visible: !osd.bar
            anchors { left: parent.left; leftMargin: osd.icon === "" ? 16 : 66; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
            horizontalAlignment: osd.icon === "" ? Text.AlignHCenter : Text.AlignLeft
            wrapMode: Text.Wrap; maximumLineCount: 2
            text: String(osd.osdValue ?? "")
        }
        // The progress bar of Windows 7: a light groove, and green with a shine on its upper half
        Rectangle {
            id: groove
            visible: osd.bar
            x: 66; y: 40; width: parent.width - x - 18; height: 16; radius: 3
            border { width: 1; color: "#8a5f6b78" }
            gradient: Gradient {
                GradientStop { position: 0; color: "#e8ffffff" }
                GradientStop { position: 0.45; color: "#d0dfe6ea" }
                GradientStop { position: 0.46; color: "#d0c5ced4" }
                GradientStop { position: 1; color: "#e0eef2f4" }
            }
            Rectangle {
                id: filled
                readonly property bool loud: osd.isVolume && osd.level > 100.5
                x: 1; y: 1; height: parent.height - 2; radius: 2
                width: (parent.width - 2) * Math.min(1, osd.level / Math.max(1, osd.osdMaxValue))
                visible: width > 1 && !osd.muted
                gradient: Gradient {
                    GradientStop { position: 0; color: filled.loud ? "#ffe9b0" : "#cdf5cf" }
                    GradientStop { position: 0.44; color: filled.loud ? "#fbc14d" : "#79e07f" }
                    GradientStop { position: 0.46; color: filled.loud ? "#ee9a12" : "#06b025" }
                    GradientStop { position: 1; color: filled.loud ? "#f9c04c" : "#4fd967" }
                }
                Behavior on width { NumberAnimation { duration: 90 } }
            }
        }
    }
}
