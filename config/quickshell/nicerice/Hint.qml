import QtQuick
import QtQuick.Controls

ToolTip {
    id: hint
    delay: 600
    margins: Theme.edge
    horizontalPadding: 10
    verticalPadding: 6
    implicitWidth: Math.min(Theme.menuWidth - 2 * Theme.padding, implicitContentWidth + 2 * horizontalPadding)
    contentItem: LabelText {
        text: hint.text
        font.pixelSize: 12
        wrapMode: Text.Wrap
        maximumLineCount: 6
    }
    background: Rectangle {
        color: Theme.surface
        radius: 8
        border.color: Theme.line
        border.width: 1
    }
}
