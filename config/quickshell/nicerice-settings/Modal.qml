import QtQuick
import QtQuick.Controls.Basic

Popup {
    id: pop
    anchors.centerIn: Overlay.overlay
    property int preferred: 420
    width: Math.min(preferred, (Overlay.overlay?.width ?? 520) - 44)
    padding: 22
    modal: true
    dim: true
    focus: true
    onAboutToShow: Store.dialogs++
    onAboutToHide: Store.dialogs = Math.max(0, Store.dialogs - 1)
    closePolicy: Popup.CloseOnEscape
    background: Rectangle {
        color: Theme.colors.surface_container ?? "#1e2025"
        radius: 16
        border.color: Theme.line
    }
    Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, .39) }
    enter: Transition {
        Motion { property: "opacity"; from: 0; to: 1 }
        Motion { property: "scale"; from: Theme.reduce ? 1 : .976; to: 1; duration: Theme.shift; curve: Theme.unfold }
    }
    exit: Transition {
        Motion { property: "opacity"; to: 0; duration: Theme.tap }
    }
}
