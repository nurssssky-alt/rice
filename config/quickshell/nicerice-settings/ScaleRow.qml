import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Setting {
    id: line
    required property string field
    required property real start
    required property real end
    property real step: 1
    property string unit: " px"
    property var record: Store.drafts[Store.page]
    property var format: v => v + unit
    opacity: enabled ? 1 : .5
    RowLayout {
        Layout.fillWidth: true
        Layout.minimumWidth: 140
        Layout.preferredWidth: Store.controlWidth
        Layout.maximumWidth: Store.controlWidth
        spacing: 12
        Slider {
            id: slider
            Layout.fillWidth: true
            Layout.minimumWidth: 65
            Layout.preferredHeight: 34
            padding: 0
            horizontalPadding: 7
            Accessible.name: line.title
            from: line.start; to: line.end; stepSize: line.step
            value: line.record?.[line.field] ?? line.start
            snapMode: Slider.SnapAlways
            onMoved: Store.edit(line.field, Math.round(value * 100) / 100)
            background: Rectangle {
                x: slider.leftPadding - 2
                y: (slider.height - height) / 2
                width: slider.availableWidth + 4
                height: 4; radius: 2
                color: Theme.hover
                Rectangle {
                    width: 4 + slider.availableWidth * slider.visualPosition
                    height: 4; radius: 2
                    color: Theme.accent
                }
            }
            handle: Rectangle {
                width: 14; height: 14; radius: 7
                x: slider.visualPosition * slider.availableWidth
                y: (slider.height - height) / 2
                color: Theme.ink
                border.width: slider.visualFocus ? 2 : 0
                border.color: Theme.accent
                scale: slider.pressed && !Theme.reduce ? 1.15 : 1
                Behavior on scale { Motion { duration: Theme.tap } }
            }
        }
        LabelText {
            Layout.preferredWidth: 62
            horizontalAlignment: Text.AlignRight
            text: line.format(line.record?.[line.field] ?? line.start)
            color: Theme.muted
            font.features: ({tnum: 1})
        }
    }
}
