import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

Flickable {
    id: viewport
    default property alias body: column.data
    readonly property real area: column.width
    readonly property real inset: width < 515 ? 18 : 32
    clip: true
    contentWidth: width
    contentHeight: column.implicitHeight + 46
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.VerticalFlick
    ScrollBar.vertical: ScrollBar { width: 8; policy: ScrollBar.AsNeeded }
    ColumnLayout {
        id: column
        width: Math.min(800, viewport.width - 2 * viewport.inset)
        anchors.horizontalCenter: parent.horizontalCenter
        y: 12
        spacing: 3
    }
}
