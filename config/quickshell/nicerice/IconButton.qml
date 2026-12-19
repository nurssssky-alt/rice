import QtQuick

Pressable {
    id: button
    required property string glyph
    property int size: 16
    property color ink: Theme.ink
    implicitWidth: 32
    implicitHeight: 32
    rounding: width / 2
    Accessible.name: text
    Hint { visible: button.enabled && button.hovered && !!button.text; text: button.text }
    contentItem: Item {
        Glyph {
            anchors.centerIn: parent
            name: button.glyph
            size: button.size
            ink: button.ink
        }
    }
}
