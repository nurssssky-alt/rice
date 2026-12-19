pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ComboBox {
    id: combo
    required property var options
    required property var selected
    property string caption: ""
    readonly property real screenWidth: Window.width
    readonly property real screenHeight: Window.height
    signal picked(var choice)
    model: options
    textRole: "name"
    valueRole: "id"
    currentIndex: options.findIndex(item => item.id === selected)
    onActivated: i => { if (i >= 0) picked(options[i].id) }
    implicitWidth: Store.controlWidth
    implicitHeight: 34
    Layout.maximumWidth: Store.controlWidth
    Layout.preferredWidth: Store.controlWidth
    Layout.minimumWidth: 112
    Layout.fillWidth: true
    font.family: Theme.family
    hoverEnabled: true
    leftPadding: 12
    rightPadding: 33
    Accessible.name: caption || displayText
    opacity: enabled ? 1 : .5
    contentItem: LabelText { text: combo.displayText }
    indicator: Mark {
        anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
        name: "down"; size: 15; ink: Theme.muted
        rotation: combo.popup.visible ? 180 : 0
        Behavior on rotation { enabled: !Theme.reduce; Motion {} }
    }
    background: Rectangle {
        radius: 8
        color: combo.hovered || combo.popup.visible ? Theme.hover : Theme.fill
        border.width: 1
        border.color: combo.visualFocus ? Theme.accent : Qt.alpha(Theme.ink, .05)
        Behavior on color { ColorAnimation { duration: Theme.tap } }
    }
    delegate: ItemDelegate {
        id: option
        required property int index
        required property var modelData
        width: choices.width
        height: 35
        leftPadding: 10; rightPadding: 12
        highlighted: combo.highlightedIndex === index
        contentItem: RowLayout {
            LabelText {
                id: title
                Layout.fillWidth: true
                text: option.modelData.name
                color: option.index === combo.currentIndex ? Theme.accent : Theme.ink
                Hint { visible: title.truncated && option.hovered; text: option.modelData.name }
            }
            Glyph { visible: option.index === combo.currentIndex; name: "check"; size: 15; ink: Theme.accent }
        }
        background: Rectangle { radius: 6; color: option.highlighted ? Theme.hover : "transparent" }
    }
    popup: Popup {
        y: combo.height + 4
        x: combo.width - width
        width: Math.min(combo.screenWidth - 30, Math.max(combo.width, Math.min(408, measures.advanceWidth + 58)))
        implicitHeight: Math.min(290, combo.screenHeight - 44, choices.contentHeight + 10)
        margins: 10
        padding: 5
        TextMetrics {
            id: measures
            font.family: Theme.family
            font.pixelSize: 13
            text: combo.options.reduce((s, o) => o.name.length > s.length ? o.name : s, "")
        }
        contentItem: ListView {
            id: choices
            clip: true
            model: combo.popup.visible ? combo.delegateModel : null
            currentIndex: combo.highlightedIndex
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 0
            ScrollIndicator.vertical: ScrollIndicator {}
        }
        onOpened: choices.positionViewAtIndex(Math.max(0, combo.currentIndex), ListView.Contain)
        background: Rectangle { radius: 11; color: Theme.colors.surface_container_high ?? "#292d32"; border.color: Theme.line }
        enter: Transition { Motion { property: "opacity"; from: 0; to: 1; duration: Theme.tap } }
        exit: Transition { Motion { property: "opacity"; to: 0; duration: Theme.tap } }
    }
}
