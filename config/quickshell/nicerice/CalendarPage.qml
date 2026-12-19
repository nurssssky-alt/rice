pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

ColumnLayout {
    id: root
    readonly property var ru: Qt.locale("ru_RU")
    readonly property date today: clock.date
    property int offset: 0
    property int previousOffset: 0
    onOffsetChanged: {
        drift.from = offset > previousOffset ? 12 : -12
        previousOffset = offset
        if (!Theme.reduce) drift.restart()
        appear.restart()
    }
    readonly property date month: new Date(today.getFullYear(), today.getMonth() + offset, 1)
    readonly property int first: (month.getDay() + 6) % 7
    readonly property int days: new Date(month.getFullYear(), month.getMonth() + 1, 0).getDate()
    readonly property string title: ru.standaloneMonthName(month.getMonth(), Locale.LongFormat)
    spacing: 6
    SystemClock { id: clock; precision: SystemClock.Minutes }

    RowLayout {
        Layout.fillWidth: true
        spacing: 4
        Pressable {
            id: monthButton
            Layout.fillWidth: true
            implicitHeight: 32
            text: root.title.charAt(0).toUpperCase() + root.title.slice(1) + " " + root.month.getFullYear()
            onClicked: root.offset = 0
            contentItem: LabelText {
                leftPadding: 8
                text: monthButton.text
                font.family: Theme.rounded
                font.weight: Font.DemiBold
                font.pixelSize: 16
            }
        }
        IconButton { glyph: "left"; text: "Предыдущий месяц"; onClicked: root.offset-- }
        IconButton { glyph: "right"; text: "Следующий месяц"; onClicked: root.offset++ }
        IconButton { glyph: "close"; size: 14; text: "Закрыть"; onClicked: Hub.close() }
    }
    Grid {
        id: grid
        Layout.fillWidth: true
        columns: 7
        property real cell: width / 7
        transform: Translate { id: move }
        Motion { id: drift; target: move; property: "x"; to: 0; duration: Theme.shift }
        Motion { id: appear; target: grid; property: "opacity"; from: .3; to: 1 }
        Repeater {
            model: ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
            LabelText {
                required property string modelData
                width: grid.cell
                height: 24
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                font.pixelSize: 12
                color: Theme.muted
            }
        }
        Repeater {
            model: Math.ceil((root.days + root.first) / 7) * 7
            Item {
                required property int index
                readonly property int day: index + 1 - root.first
                readonly property bool current: root.offset === 0 && day === root.today.getDate()
                width: grid.cell
                height: 28
                Rectangle {
                    anchors.centerIn: parent
                    width: 26
                    height: 26
                    radius: 13
                    color: Theme.accent
                    visible: parent.current
                }
                LabelText {
                    anchors.centerIn: parent
                    text: parent.day >= 1 && parent.day <= root.days ? parent.day : ""
                    font.weight: parent.current ? Font.DemiBold : Font.Medium
                    color: parent.current ? Theme.onAccent : parent.index % 7 > 4 ? Theme.accent : Theme.ink
                }
            }
        }
    }
    Rectangle {
        Layout.fillWidth: true
        Layout.leftMargin: 8
        Layout.rightMargin: 8
        implicitHeight: 1
        color: Theme.line
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 8
        spacing: 4
        LabelText {
            Layout.fillWidth: true
            text: Hub.notices.length ? "Уведомления" : "Нет уведомлений"
            color: Hub.notices.length ? Theme.ink : Theme.muted
            font.weight: Hub.notices.length ? Font.DemiBold : Font.Medium
        }
        IconButton {
            text: Hub.quiet ? "Включить баннеры" : "Без баннеров"
            glyph: "moon"
            ink: Hub.quiet ? Theme.accent : Theme.ink
            base: Hub.quiet ? Theme.fill : "transparent"
            onClicked: Hub.quiet = !Hub.quiet
        }
        Pressable {
            id: clearButton
            visible: Hub.notices.length > 0
            text: "Очистить"
            implicitHeight: 32
            implicitWidth: 76
            onClicked: Hub.notices.slice().forEach(n => n.dismiss())
            contentItem: LabelText {
                text: clearButton.text
                font.pixelSize: 13
                color: Theme.accent
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }
    ListView {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(220, contentHeight)
        spacing: 4
        clip: true
        visible: count > 0
        model: Hub.notices
        delegate: Notice {
            required property var modelData
            message: modelData
            width: ListView.view.width
        }
    }
}
