import QtQuick
import QtQuick.Layouts

Pressable {
    id: row
    property string glyph: ""
    property string detail: ""
    property bool selected: false
    property string accessory: selected ? "check" : ""
    property color tint: selected ? Theme.accent : Theme.ink
    property color iconTint: tint
    implicitHeight: detail ? Theme.detailHeight : Theme.rowHeight
    implicitWidth: 180
    horizontalPadding: 8
    Accessible.name: detail ? text + ", " + detail : text
    Hint {
        visible: row.enabled && row.hovered && (title.truncated || subtitle.truncated)
        text: row.detail ? row.text + "\n" + row.detail : row.text
    }
    base: selected ? Qt.alpha(Theme.accent, 0.12) : "transparent"
    contentItem: RowLayout {
        spacing: 10
        Glyph { visible: row.glyph !== ""; name: row.glyph; ink: row.iconTint; size: 18 }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 0
            LabelText { id: title; text: row.text; Layout.fillWidth: true; color: row.tint }
            LabelText { id: subtitle; text: row.detail; visible: !!text; Layout.fillWidth: true; font.pixelSize: 12; color: Theme.muted }
        }
        Glyph {
            visible: row.accessory !== ""
            name: row.accessory
            ink: row.selected ? Theme.accent : Theme.muted
            size: 14
        }
    }
}
