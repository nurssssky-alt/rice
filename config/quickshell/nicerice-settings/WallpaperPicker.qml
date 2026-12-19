pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import Quickshell
import Quickshell.Widgets

Modal {
    id: picker
    required property string selected
    property bool useDesktop: false
    signal picked(string file)
    preferred: 610
    contentItem: ColumnLayout {
        spacing: 12
        RowLayout {
            LabelText { text: "Обои"; font.pixelSize: 18; font.weight: Font.DemiBold; Layout.fillWidth: true }
            IconButton { glyph: "close"; text: "Закрыть"; size: 15; onClicked: picker.close() }
        }
        Btn {
            visible: picker.useDesktop
            mark: "displays"; text: "Как на рабочем столе"
            onClicked: { picker.picked(""); picker.close() }
        }
        GridView {
            id: grid
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 324, (picker.Overlay.overlay?.height ?? 600)-254)
            clip: true
            cellWidth: width / (width < 490 ? 2 : 3)
            cellHeight: Math.round(cellWidth * .66) + 10
            model: Store.data.wallpapers
            boundsBehavior: Flickable.StopAtBounds
            ScrollIndicator.vertical: ScrollIndicator {}
            delegate: Pressable {
                id: image
                required property var modelData
                text: modelData.name
                Accessible.name: text
                width: grid.cellWidth-6; height: grid.cellHeight-6
                base: picker.selected === text ? Qt.alpha(Theme.accent, .2) : "transparent"
                over: Qt.alpha(Theme.accent, .15)
                contentItem: ColumnLayout {
                    spacing: 4
                    ClippingRectangle {
                        radius: 7
                        Layout.margins: 4
                        Layout.fillWidth: true; Layout.fillHeight: true
                        color: Theme.fill
                        Image {
                            anchors.fill: parent
                            source: image.modelData.url
                            sourceSize.width: 360
                            asynchronous: true
                            fillMode: Image.PreserveAspectCrop
                            scale: image.hovered && !Theme.reduce ? 1.05 : 1
                            Behavior on scale { Motion { duration: Theme.shift } }
                        }
                    }
                    LabelText {
                        Layout.fillWidth: true
                        Layout.leftMargin: 7; Layout.rightMargin: 7
                        Layout.bottomMargin: 6
                        font.pixelSize: 12
                        text: image.text
                        color: picker.selected === text ? Theme.accent : Theme.ink
                    }
                }
                onClicked: { picker.picked(text); picker.close() }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Note { text: Store.data.folder.replace(Theme.home, "~"); elide: Text.ElideMiddle; maximumLineCount: 1 }
            Btn {
                text: "Открыть папку"
                onClicked: {
                    const open = ["xdg-open",Store.data.folder]
                    Quickshell.execDetached(Quickshell.env("INVOCATION_ID") ?
                        ["systemd-run","--user","--scope","--quiet","--collect","--expand-environment=no","--",...open] : open)
                }
            }
        }
    }
}
