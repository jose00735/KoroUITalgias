// White entry field; the password one has the round blue arrow next to it
import QtQuick
Item {
    id: field
    property alias text: input.text
    property alias input: input
    property string hint
    property bool hidden: false
    property bool capsLock: false
    property bool locked: false
    signal accepted()
    signal step(int direction)
    width: 226; height: 27
    Rectangle {
        anchors.fill: parent; radius: 3; color: "white"
        border { width: 1; color: input.activeFocus ? "#1d5f9e" : "#5a7da3" }
        Rectangle { visible: input.activeFocus; anchors { fill: parent; margins: -2 } z: -1; radius: 5; color: "#70b8e4ff" }
        Text { visible: !input.text; x: 8; anchors.verticalCenter: parent.verticalCenter; text: field.hint; color: "#8a8a8a"; font.pixelSize: 14 }
        TextInput {
            id: input
            anchors { fill: parent; leftMargin: 8; rightMargin: field.capsLock ? 26 : 8 }
            verticalAlignment: TextInput.AlignVCenter
            clip: true; enabled: !field.locked
            color: "black"; selectionColor: "#3399ff"; selectedTextColor: "white"
            font.pixelSize: 14
            echoMode: field.hidden ? TextInput.Password : TextInput.Normal
            passwordCharacter: "●"
            inputMethodHints: field.hidden ? Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText : Qt.ImhNoAutoUppercase
            activeFocusOnTab: true
            onAccepted: field.accepted()
            Keys.onPressed: event => {
                if (text || (event.key !== Qt.Key_Left && event.key !== Qt.Key_Right)) return;
                field.step(event.key === Qt.Key_Left ? -1 : 1);
                event.accepted = true;
            }
        }
        Text { visible: field.capsLock; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } text: "⇪"; font.pixelSize: 16; color: "#c07800" }
    }
    Go { visible: field.hidden; anchors { left: parent.right; leftMargin: 9; verticalCenter: parent.verticalCenter } onClicked: field.accepted() }
}
