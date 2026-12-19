import QtQuick
import QtQuick.Controls

AbstractButton {
    id: control
    property color base: "transparent"
    property color over: Theme.hover
    property int rounding: 8
    // The flyout releases input at the start of its exit. Only dim a
    // control that is itself unavailable, not one inside a closing menu.
    property bool available: true
    enabled: available
    padding: 0
    hoverEnabled: true
    scale: down && !Theme.reduce ? 0.97 : 1
    opacity: available ? 1 : 0.48
    Behavior on scale { Motion { duration: control.down ? Theme.tap : Theme.leave } }
    background: Rectangle {
        color: control.hovered || control.down ? control.over : control.base
        radius: control.rounding
        border.width: control.visualFocus ? 2 : 0
        border.color: Theme.accent
        Behavior on color { ColorAnimation { duration: Theme.fade; easing.type: Easing.OutCubic } }
    }
}
