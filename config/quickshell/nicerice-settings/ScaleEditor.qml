pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import "Scale.js" as ScaleValue

Rectangle {
    id: control
    required property real factor
    required property string monitor
    signal picked(real value)
    property real before: 1
    readonly property real typed: ScaleValue.parse(input.text)
    readonly property bool invalid: input.activeFocus && !isFinite(typed)
    readonly property real rounded: Math.round(factor*10000)/10000

    Layout.preferredWidth: Store.controlWidth
    Layout.maximumWidth: Store.controlWidth
    Layout.minimumWidth: 188
    Layout.fillWidth: true
    implicitHeight: 34
    radius: 8
    color: Theme.fill
    border.width: 1
    border.color: invalid ? Theme.rose : input.activeFocus ? Theme.accent : Qt.alpha(Theme.ink, .05)
    Behavior on border.color { ColorAnimation { duration: Theme.tap } }
    function sync() { input.text = ScaleValue.format(factor) }
    function setScale(value) {
        const bounded = Math.max(.25, Math.min(4, Math.round(value*10000)/10000))
        if (bounded !== rounded) picked(bounded)
    }
    function step(delta) {
        setScale(rounded + delta / 100)
        sync()
        if (input.activeFocus) input.selectAll()
    }
    function finish() {
        input.focus = false
        sync()
    }
    onFactorChanged: if (!input.activeFocus) sync()
    onMonitorChanged: finish()
    Component.onCompleted: sync()
    RowLayout {
        anchors.fill: parent
        anchors.margins: 2
        spacing: 0
        Btn {
            flat: true; mark: "remove"; tip: "Уменьшить на 1%"
            implicitWidth: 31; implicitHeight: 30
            available: control.rounded > .25
            onClicked: control.step(-1)
        }
        TextField {
            id: input
            Layout.fillWidth: true
            Layout.minimumWidth: 78
            Layout.preferredHeight: 30
            background: null
            font.family: Theme.family
            font.pixelSize: 13
            font.weight: Font.DemiBold
            font.features: ({tnum:1})
            padding: 0
            color: control.invalid ? Theme.rose : Theme.ink
            horizontalAlignment: TextInput.AlignHCenter
            verticalAlignment: TextInput.AlignVCenter
            selectedTextColor: Theme.onAccent
            selectionColor: Theme.accent
            placeholderText: "25–400%"
            maximumLength: 15
            selectByMouse: true
            hoverEnabled: true
            Accessible.name: "Масштаб монитора"
            Accessible.description: "От 25 до 400 процентов. Можно ввести 80% или 0,8."
            Hint {
                visible: input.hovered && !input.activeFocus
                text: "Введи свой масштаб, например 80% или 0,8"
            }
            onActiveFocusChanged: {
                if (activeFocus) {
                    control.before = control.factor
                    Qt.callLater(() => { if (input.activeFocus) input.selectAll() })
                } else {
                    if (!isFinite(ScaleValue.parse(text))) control.picked(control.before)
                    control.sync()
                }
            }
            onTextEdited: {
                // textEdited fires before a binding on text gets its new value.
                const next = ScaleValue.parse(text)
                if (isFinite(next)) control.setScale(next)
            }
            onAccepted: if (!control.invalid) control.finish()
            Keys.onEscapePressed: {
                control.picked(control.before)
                control.finish()
            }
            Keys.onUpPressed: event => control.step(event.modifiers & Qt.ShiftModifier ? 5 : 1)
            Keys.onDownPressed: event => control.step(event.modifiers & Qt.ShiftModifier ? -5 : -1)
        }
        Btn {
            flat: true; mark: "add"; tip: "Увеличить на 1%"
            implicitWidth: 31; implicitHeight: 30
            available: control.rounded < 4
            onClicked: control.step(1)
        }
        Rectangle { implicitWidth: 1; implicitHeight: 17; color: Theme.line; Layout.leftMargin: 2 }
        Choice {
            caption: "Готовые значения масштаба"
            Layout.preferredWidth: 32
            Layout.minimumWidth: 32
            Layout.maximumWidth: 32
            implicitHeight: 30
            contentItem: Item {}
            background: Rectangle {
                radius: 6
                color: parent.hovered || parent.visualFocus ? Theme.hover : "transparent"
            }
            options: ScaleValue.presets(control.factor)
            selected: control.rounded
            popup.width: control.width
            onPicked: n => { control.setScale(n); control.finish() }
        }
    }
}
