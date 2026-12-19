import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

RowLayout {
    id: volume
    property bool details: true
    spacing: 4
    IconButton {
        text: Hub.audio?.muted ? "Включить звук" : "Выключить звук"
        available: !!Hub.audio
        glyph: Hub.audio?.muted || !Hub.audio ? "muted" : "sound"
        size: 18
        onClicked: Hub.audio.muted = !Hub.audio.muted
    }
    Slider {
        id: slider
        Layout.fillWidth: true
        Layout.minimumWidth: 40
        Layout.preferredHeight: Theme.rowHeight
        padding: 0
        horizontalPadding: 6
        enabled: !!Hub.audio
        Accessible.name: "Громкость"
        value: Math.min(1, Hub.audio?.volume ?? 0)
        stepSize: 0.01
        wheelEnabled: true
        onMoved: {
            if (!Hub.audio) return
            Hub.audio.muted = false
            Hub.audio.volume = value
        }
        background: Rectangle {
            height: 5
            radius: height / 2
            width: slider.availableWidth + height
            x: (slider.width - width) / 2
            y: (slider.height - height) / 2
            color: Theme.hover
            Rectangle {
                width: parent.height + slider.availableWidth * slider.visualPosition
                height: parent.height
                radius: parent.radius
                color: Hub.audio?.muted ? Theme.muted : Theme.accent
            }
        }
        handle: Rectangle {
            width: 12
            height: 12
            radius: width / 2
            x: slider.visualPosition * slider.availableWidth
            y: (slider.height - height) / 2
            color: slider.visualFocus ? Theme.accent : Theme.ink
            border.width: slider.visualFocus ? 2 : 0
            border.color: Theme.onAccent
            scale: slider.pressed && !Theme.reduce ? 1.2 : 1
            Behavior on scale { Motion { duration: slider.pressed ? Theme.tap : Theme.leave } }
        }
    }
    LabelText {
        Layout.preferredWidth: 40
        horizontalAlignment: Text.AlignHCenter
        color: Theme.muted
        font.pixelSize: 12
        text: Hub.audio ? Math.round(Hub.audio.volume * 100) + "%" : "—"
    }
    IconButton {
        visible: volume.details
        text: "Устройства вывода"
        glyph: "right"
        size: 14
        implicitWidth: 28
        onClicked: Hub.page = "sound"
    }
}
