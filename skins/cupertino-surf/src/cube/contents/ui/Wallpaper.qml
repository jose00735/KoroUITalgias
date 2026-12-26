import QtQuick

Image {
    required property var screen
    required property var wallpaper
    readonly property string path: wallpaper ? wallpaper.image : ""
    // Folders are wallpaper packages, which only Plasma can choose from
    source: !path || path.endsWith("/") ? "" : path.startsWith("/") ? "file://" + encodeURI(path) : path
    sourceSize: screen ? Qt.size(screen.geometry.width * screen.devicePixelRatio, screen.geometry.height * screen.devicePixelRatio) : undefined
    fillMode: wallpaper ? wallpaper.fill : Image.PreserveAspectCrop
    asynchronous: true
    autoTransform: true
    smooth: true
}
