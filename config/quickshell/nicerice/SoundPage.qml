import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire

ColumnLayout {
    spacing: 4
    Heading { Layout.fillWidth: true; title: "Вывод звука"; back: "controls" }
    Volume { Layout.fillWidth: true; details: false }
    ListView {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(8, count) * Theme.rowHeight
        visible: count > 0
        clip: true
        model: Pipewire.nodes.values.filter(n => n.audio && n.isSink && !n.isStream)
        delegate: RowAction {
            required property var modelData
            width: ListView.view.width
            text: modelData.description || modelData.name
            glyph: "sound"
            selected: modelData === Pipewire.defaultAudioSink
            onClicked: Pipewire.preferredDefaultAudioSink = modelData
        }
    }
    LabelText { visible: !Hub.audio; text: "Устройство вывода не найдено"; color: Theme.muted }
}
