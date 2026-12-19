import QtQuick
import QtQuick.Layouts

LabelText {
    Layout.fillWidth: true
    color: Qt.alpha(Theme.muted, .83)
    font.weight: Font.Normal
    font.pixelSize: 12
    wrapMode: Text.Wrap
    elide: Text.ElideNone
    lineHeight: 1.18
}
