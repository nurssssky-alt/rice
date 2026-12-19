import QtQuick

Item {
    id: icon
    property string name: ""
    property color ink: Theme.ink
    property int size: 20
    implicitWidth: size
    implicitHeight: size
    Text {
        anchors.centerIn: parent
        text: Theme.glyphs[icon.name] ?? Theme.glyphs.app ?? ""
        font.family: Theme.iconFont
        font.pixelSize: icon.size
        // Qt's curve renderer leaves tiny gaps in Lucide's thin outlines.
        renderType: Theme.icons.style === "lucide" || GraphicsInfo.api === GraphicsInfo.Software
                    ? Text.NativeRendering : Text.CurveRendering
        color: icon.ink
        textFormat: Text.PlainText
    }
}
