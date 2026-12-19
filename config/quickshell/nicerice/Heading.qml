import QtQuick
import QtQuick.Layouts

RowLayout {
    id: root
    required property string title
    property string back: ""
    spacing: 4
    IconButton {
        visible: root.back !== ""
        glyph: "left"
        text: "Назад"
        onClicked: Hub.page = root.back
    }
    LabelText {
        Layout.fillWidth: true
        Layout.leftMargin: root.back ? 0 : 8
        text: root.title
        font.family: Theme.rounded
        font.pixelSize: 16
        font.weight: Font.DemiBold
    }
    IconButton {
        glyph: "close"
        text: "Закрыть"
        size: 14
        onClicked: Hub.close()
    }
}
