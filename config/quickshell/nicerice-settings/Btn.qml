import QtQuick
import QtQuick.Layouts

Pressable {
    id: control
    property string mark: ""
    property bool primary: false
    property bool flat: false
    property bool destructive: false
    property string tip: ""
    readonly property color ink: primary ? Theme.onAccent : destructive ? Theme.rose : Theme.ink
    implicitHeight: 32
    implicitWidth: text ? contentItem.implicitWidth + 26 : 32
    base: primary ? Theme.accent : flat ? "transparent" : Theme.fill
    over: primary ? Qt.lighter(Theme.accent, 1.08) : Theme.hover
    Accessible.name: text || tip
    Hint { visible: control.hovered && !!control.tip; text: control.tip }
    contentItem: Item {
        implicitWidth: body.implicitWidth
        RowLayout {
            id: body
            anchors.centerIn: parent
            spacing: 6
            Mark { name: control.mark; size: 16; ink: control.ink; visible: !!control.mark }
            LabelText { text: control.text; visible: !!text; color: control.ink; font.weight: Font.DemiBold }
        }
    }
}
