import QtQuick

Text {
    id: link
    property string go
    property color tint: "#0066cc"
    property color lit: "#3399ff"
    property bool lines: true
    signal clicked()
    readonly property bool hot: over.hovered || activeFocus
    onClicked: if (go) panel.run(go)
    color: hot ? lit : tint
    font { family: "Segoe UI"; pixelSize: 12; underline: hot && lines }
    activeFocusOnTab: true
    Keys.onReturnPressed: clicked()
    HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: link.clicked() }
    Accessible.role: Accessible.Link
    Accessible.name: text
    Accessible.onPressAction: clicked()
}
