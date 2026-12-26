// The picture of a file: its own content if there is a preview of it, otherwise the icon of its type
import QtQuick
import QtCore
import org.kde.kirigami as Kirigami

Item {
    id: item
    property var file: ({ url: "", type: "" })
    readonly property bool shown: preview.status === Image.Ready
    Kirigami.Icon {
        anchors.fill: parent
        visible: !item.shown
        source: item.file.type === "inode/directory" ? "folder" : item.file.type.replace("/", "-")
        fallback: /^(image|video|audio|text)/.test(item.file.type) ? item.file.type.split("/")[0] + "-x-generic" : /zip|tar|compressed|archive/.test(item.file.type) ? "package-x-generic" : "unknown"
    }
    Rectangle {
        visible: item.shown
        anchors.centerIn: parent
        width: preview.paintedWidth + 4; height: preview.paintedHeight + 4
        color: "white"; border { width: 1; color: "#66000000" }
    }
    Image {
        id: preview
        // The same previews Dolphin makes; pictures without one are read directly
        readonly property string stored: { const c = String(StandardPaths.writableLocation(StandardPaths.GenericCacheLocation)); return c + "/thumbnails/large/" + Qt.md5(item.file.url) + ".png"; }
        property int step: 0
        anchors { fill: parent; margins: 3 }
        asynchronous: true
        fillMode: Image.PreserveAspectFit
        sourceSize: Qt.size(192, 192)
        autoTransform: true
        source: !item.file.url || item.file.type === "inode/directory" ? "" : step === 0 ? stored : step === 1 && /^image\/(png|jpeg|gif|webp|svg|bmp)/.test(item.file.type) ? item.file.url : ""
        onStatusChanged: if (status === Image.Error) step++
    }
    onFileChanged: preview.step = 0
}
