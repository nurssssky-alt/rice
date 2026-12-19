import QtQuick
import QtQuick.Controls.Basic

AbstractButton {
    id: toggle
    required property bool value
    signal flipped(bool checked)
    Accessible.role: Accessible.Switch
    Accessible.checked: value
    Accessible.name: text
    implicitWidth: 44
    implicitHeight: 34
    hoverEnabled: true
    onClicked: flipped(!value)
    opacity: enabled ? 1 : .45
    contentItem: Item {
        Rectangle {
            anchors.centerIn: parent
            width: 40; height: 23; radius: height / 2
            color: toggle.value ? Theme.accent : Qt.alpha(Theme.ink, toggle.hovered ? .29 : .2)
            border.width: toggle.visualFocus ? 1 : 0
            border.color: Theme.ink
            Behavior on color { ColorAnimation { duration: Theme.fade; easing.type: Easing.OutCubic } }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: toggle.value ? parent.width - width - 3 : 3
                width: toggle.down && !Theme.reduce ? 21 : 17; height: 17; radius: height / 2
                color: toggle.value ? Theme.onAccent : Theme.ink
                Behavior on x { enabled: !Theme.reduce; Motion { duration: Theme.shift; curve: Theme.unfold } }
                Behavior on width { Motion { duration: Theme.tap } }
            }
        }
    }
}
