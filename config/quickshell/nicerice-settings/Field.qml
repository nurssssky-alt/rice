import QtQuick
import QtQuick.Controls.Basic

TextField {
    id: input
    property bool search: false
    implicitHeight: 35
    leftPadding: search ? 32 : 11
    rightPadding: clear.visible ? 32 : 9
    verticalAlignment: TextInput.AlignVCenter
    font.family: Theme.family
    font.pixelSize: 13
    selectByMouse: true
    color: Theme.ink
    placeholderTextColor: Qt.alpha(Theme.muted, 0.74)
    selectionColor: Theme.accent
    selectedTextColor: Theme.onAccent
    maximumLength: 4096
    Accessible.name: placeholderText
    background: Rectangle {
        color: Qt.alpha(Theme.ink, input.activeFocus ? .088 : .058)
        border.width: 1
        border.color: input.activeFocus ? Theme.accent : Qt.alpha(Theme.ink, .06)
        radius: 9
        Behavior on border.color { ColorAnimation { duration: Theme.tap } }
        Glyph {
            visible: input.search
            anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 10 }
            name: "search"
            size: 15
            ink: Theme.muted
        }
    }
    IconButton {
        id: clear
        visible: input.search && !!input.text
        anchors { verticalCenter: parent.verticalCenter; right: parent.right; rightMargin: 3 }
        width: 26; height: 26
        glyph: "close"; text: "Очистить"; size: 12
        onClicked: { input.clear(); input.forceActiveFocus() }
    }
}
