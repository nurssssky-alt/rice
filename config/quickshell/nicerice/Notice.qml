pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

Item {
    id: row
    required property var message
    property bool popup: false
    implicitHeight: info.implicitHeight + 12
    Pressable {
        anchors.fill: parent
        base: row.popup ? "transparent" : Theme.fill
        onClicked: if (row.message) Hub.activate(row.message)
    }
    ColumnLayout {
        id: info
        x: 8
        y: 6
        width: parent.width - 16
        spacing: 2
        RowLayout {
            spacing: 8
            Glyph { name: "bell"; ink: Theme.accent; size: 15 }
            LabelText {
                Layout.fillWidth: true
                text: row.message?.appName || "Уведомление"
                color: Theme.accent
                font.pixelSize: 12
            }
            IconButton {
                text: "Убрать"
                glyph: "close"
                size: 14
                implicitHeight: 24
                implicitWidth: 24
                onClicked: {
                    const current = row.message
                    if (current === Hub.banner) Hub.banner = null
                    current?.dismiss()
                }
            }
        }
        LabelText {
            Layout.fillWidth: true
            text: row.message?.summary ?? ""
            font.weight: Font.DemiBold
            visible: !!text
        }
        LabelText {
            Layout.fillWidth: true
            text: row.message?.body ?? ""
            visible: !!text
            color: Theme.muted
            font.pixelSize: 12
            maximumLineCount: row.popup ? 3 : 6
            wrapMode: Text.Wrap
        }
        RowLayout {
            visible: actions.count > 0
            Repeater {
                id: actions
                model: (row.message?.actions ?? []).filter(a => a.identifier !== "default").slice(0, 3)
                Pressable {
                    id: actionButton
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.maximumWidth: info.width / Math.max(1, actions.count)
                    implicitHeight: 28
                    base: Theme.fill
                    contentItem: LabelText {
                        horizontalAlignment: Text.AlignHCenter
                        text: actionButton.modelData.text
                        color: Theme.accent
                        font.pixelSize: 12
                    }
                    onClicked: {
                        const action = modelData
                        Hub.banner = null
                        Hub.close()
                        action.invoke()
                    }
                }
            }
        }
    }
}
