pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell.Widgets

ClippingRectangle {
    id: backdrop
    property string url: Theme.palette.url ?? ""
    property real blur: 0
    property real shade: .14
    color: Qt.alpha(Theme.ink, .05)
    radius: 14
    Image {
        anchors.fill: parent
        source: backdrop.url
        sourceSize.width: 1200
        retainWhileLoading: true
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        layer.enabled: backdrop.blur > 0
        layer.effect: MultiEffect {
            blurEnabled: true
            autoPaddingEnabled: false
            blurMax: 48
            blur: backdrop.blur
        }
    }
    Rectangle { anchors.fill: parent; color: Qt.rgba(.02,.035,.065,backdrop.shade) }
}
