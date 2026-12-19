import QtQuick

Rectangle {
    id: sample
    property bool active: false
    property string glyph: active ? "folder" : "music"
    property var record: Store.drafts.windows
    color: Qt.alpha(Theme.surface, (active ? record.opacity : record.inactive) / 100)
    radius: Math.min(Math.min(width, height)/3, record.radius * .77)
    border.width: record.border
    border.color: active ? Theme.accent : Theme.line
    Item {
        anchors { fill: parent; margins: 12 }
        Glyph { id: symbol; name: sample.glyph; size: 15; ink: sample.active ? Theme.accent : Theme.muted }
        Rectangle {
            anchors { verticalCenter: symbol.verticalCenter; left: symbol.right; leftMargin: 8 }
            width: parent.width * .42; height: 5; radius: 2.5
            color: Qt.alpha(Theme.ink, .7)
        }
        Column {
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
            visible: parent.height >= 47
            spacing: 6
            Repeater {
                model: [1, .77, .87]
                Rectangle {
                    required property real modelData
                    height: 4; width: parent.width * modelData; radius: 2
                    color: Qt.alpha(Theme.ink, .24)
                }
            }
        }
    }
}
