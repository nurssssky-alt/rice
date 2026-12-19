import QtQuick

NumberAnimation {
    property var curve: Theme.settle
    duration: Theme.fade
    easing.type: Easing.BezierSpline
    easing.bezierCurve: curve
}
