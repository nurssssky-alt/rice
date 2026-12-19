import QtQuick
import QtQuick.Layouts

RowLayout {
    id: line
    required property string title
    property string detail: ""
    Layout.fillWidth: true
    Layout.minimumHeight: 48
    spacing: 14
    ColumnLayout {
        Layout.fillWidth: true
        Layout.minimumWidth: 112
        Layout.topMargin: 5; Layout.bottomMargin: 5
        spacing: 2
        LabelText {
            Layout.fillWidth: true
            text: line.title
            font.pixelSize: 14
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        Note { text: line.detail; visible: !!text }
    }
}
