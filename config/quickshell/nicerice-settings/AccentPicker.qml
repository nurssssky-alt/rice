import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import Quickshell.Widgets

Modal {
    id: picker
    preferred: 390
    signal picked(string hex)
    property real hue: 0
    property real saturation: 0
    property real brightness: 1
    readonly property color sample: Qt.hsva(hue, saturation, brightness, 1)
    function start(original) {
        setColor(original)
        open()
    }
    function setColor(color: color) {
        if (color.hsvHue >= 0) hue = color.hsvHue
        saturation = color.hsvSaturation
        brightness = color.hsvValue
        hex.text = sample.toString().toUpperCase()
    }
    function select(x,y) {
        saturation = Math.min(1, Math.max(0, x / plane.width))
        brightness = Math.min(1, Math.max(0, 1-y / plane.height))
        hex.text = sample.toString().toUpperCase()
    }
    function accept() {
        if (!hex.acceptableInput) return
        picked(hex.text.toLowerCase())
        close()
    }
    contentItem: ColumnLayout {
        spacing: 12
        RowLayout {
            Layout.fillWidth: true
            LabelText { text: "Акцент"; Layout.fillWidth: true; font.weight: Font.DemiBold; font.pixelSize: 18 }
            IconButton { glyph: "close"; text: "Закрыть"; size: 15; onClicked: picker.close() }
        }
        ClippingRectangle {
            id: plane
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(172, Math.max(100, (picker.Overlay.overlay?.height ?? 600)-280))
            radius: 10
            color: Qt.hsva(picker.hue, 1, 1, 1)
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "white" }
                    GradientStop { position: 1; color: "#00ffffff" }
                }
            }
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 1; color: "black" }
                }
            }
            Rectangle {
                x: Math.max(1, Math.min(plane.width-width-1, picker.saturation*plane.width - width/2))
                y: Math.max(1, Math.min(plane.height-height-1, (1-picker.brightness)*plane.height - height/2))
                width: 17; height: 17; radius: 9
                color: picker.sample
                border.color: picker.brightness > .79 && picker.saturation < .4 ? "#212429" : "white"
                border.width: 2
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.CrossCursor
                onPressed: e => picker.select(e.x,e.y)
                onPositionChanged: e => { if (pressed) picker.select(e.x,e.y) }
            }
        }
        Slider {
            id: ramp
            Layout.fillWidth: true
            Layout.preferredHeight: 22
            padding: 0; horizontalPadding: 8
            Accessible.name: "Оттенок"
            value: picker.hue
            onMoved: {
                picker.hue = value
                hex.text = picker.sample.toString().toUpperCase()
            }
            background: Rectangle {
                y: (ramp.height - height)/2
                height: 9; width: ramp.width; radius: 5
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#ff0000" }
                    GradientStop { position: 1/6; color: "#ffff00" }
                    GradientStop { position: 2/6; color: "#00ff00" }
                    GradientStop { position: 3/6; color: "#00ffff" }
                    GradientStop { position: 4/6; color: "#0000ff" }
                    GradientStop { position: 5/6; color: "#ff00ff" }
                    GradientStop { position: 1; color: "#ff0000" }
                }
            }
            handle: Rectangle {
                x: ramp.visualPosition * ramp.availableWidth
                y: (ramp.height-height)/2
                width: 16; height: 16; radius: 8
                border.color: "white"; border.width: 2
                color: Qt.hsva(picker.hue,1,1,1)
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Rectangle {
                implicitWidth: 34; implicitHeight: 34; radius: 9
                color: picker.sample
                border.color: Theme.line
            }
            Field {
                id: hex
                Layout.fillWidth: true
                placeholderText: "#A0CAFD"
                maximumLength: 7
                validator: RegularExpressionValidator { regularExpression: /#[\da-fA-F]{6}/ }
                onTextEdited: if (acceptableInput) picker.setColor(text)
                onAccepted: picker.accept()
            }
            Btn { text: "Готово"; primary: true; available: hex.acceptableInput; onClicked: picker.accept() }
        }
    }
}
