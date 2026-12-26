// The slider of BlurPage.qml in a window of its own, for KDE's System Settings
import QtQuick
import QtQuick.Window

Window {
    title: "Blur"
    width: 460; height: 190
    minimumWidth: width; maximumWidth: width
    minimumHeight: height; maximumHeight: height
    visible: true
    BlurPage { anchors.fill: parent }
}
