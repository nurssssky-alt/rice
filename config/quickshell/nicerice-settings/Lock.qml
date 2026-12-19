import QtQuick
import QtQuick.Layouts
import Quickshell

PaneBody {
    id: view
    readonly property var prefs: Store.drafts.lock
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Backdrop {
        Layout.fillWidth: true
        Layout.preferredHeight: 194
        blur: view.prefs.blur / 18
        url: Store.wallpaper(view.prefs.wallpaper)
        shade: .45
        Column {
            anchors.centerIn: parent
            spacing: 0
            LabelText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatTime(clock.date, view.prefs.clock24 ? "hh" : "hh AP").split(" ")[0]
                color: Theme.colors.on_primary_container ?? Theme.ink
                font.pixelSize: Math.round(view.prefs.size * .3)
                font.weight: Font.Bold
                font.letterSpacing: -1
                height: font.pixelSize * .93
                elide: Text.ElideNone
            }
            LabelText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatTime(clock.date, "mm")
                color: Theme.colors.on_primary_container ?? Theme.ink
                font.pixelSize: Math.round(view.prefs.size * .3)
                font.weight: Font.Bold
                font.letterSpacing: -1
                height: font.pixelSize * .93
                elide: Text.ElideNone
            }
            LabelText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.locale("ru_RU").toString(clock.date, "dddd\nd MMM")
                horizontalAlignment: Text.AlignHCenter
                color: Theme.colors.on_primary_container ?? Theme.ink
                font.pixelSize: 11
                visible: view.prefs.date
                topPadding: 5
            }
        }
        Btn {
            anchors { right: parent.right; bottom: parent.bottom; margins: 12 }
            text: "Выбрать обои"; mark: "appearance"
            base: Qt.alpha(Theme.surface,.9); over: Theme.surface
            onClicked: pictures.open()
        }
    }
    ScaleRow { title: "Размытие"; field: "blur"; start: 0; end: 18; step: .5; Layout.topMargin: 10 }
    ScaleRow { title: "Размер часов"; field: "size"; start: 100; end: 190 }
    Setting {
        title: "24-часовой формат"
        SwitchButton { text: "24-часовой формат"; value: view.prefs.clock24; onFlipped: yes => Store.edit("clock24",yes) }
    }
    Setting {
        title: "День недели и дата"
        SwitchButton { text: "День недели и дата"; value: view.prefs.date; onFlipped: yes => Store.edit("date",yes) }
    }
    Divider {}
    Setting {
        title: "Блокировать при бездействии"
        detail: "Во время воспроизведения приложение может отложить блокировку."
        Choice {
            options: [0,1,2,3,5,10,15,20,30,45,60,90,120,180].map(n => ({id:n, name:n ? "Через " + n + " мин" : "Никогда"}))
            selected: view.prefs.timeout
            onPicked: n => Store.edit("timeout",n)
        }
    }
    WallpaperPicker {
        id: pictures; useDesktop: true
        selected: view.prefs.wallpaper
        onPicked: name => Store.edit("wallpaper",name)
    }
}
