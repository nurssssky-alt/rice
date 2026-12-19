pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

PaneBody {
    id: view
    readonly property var prefs: Store.drafts.appearance
    readonly property var fonts: ["Onest","Adwaita Sans","SF Pro Rounded","Sans Serif"].filter(f =>
        f === "Sans Serif" || f === prefs.font || Theme.fonts.includes(f))
    Backdrop {
        Layout.fillWidth: true
        Layout.preferredHeight: 173
        url: Store.wallpaper(view.prefs.wallpaper)
        shade: .04
        Btn {
            anchors { bottom: parent.bottom; right: parent.right; margins: 12 }
            text: "Выбрать обои"; mark: "appearance"
            base: Qt.alpha(Theme.surface,.9); over: Theme.surface
            onClicked: pictures.open()
        }
    }
    Setting {
        Layout.topMargin: 11
        title: "Палитра из обоев"
        Choice {
            options: [{name:"Тональная",id:"tonal-spot"},{name:"Насыщенная",id:"vibrant"},
                      {name:"Нейтральная",id:"neutral"},{name:"Близкая к оригиналу",id:"fidelity"},
                      {name:"Выразительная",id:"expressive"},{name:"Монохромная",id:"monochrome"}]
            selected: view.prefs.scheme
            onPicked: id => Store.edit("scheme", id)
        }
    }
    Setting {
        title: "Акцент"
        RowLayout {
            spacing: 8
            Btn {
                visible: !!view.prefs.accent
                text: "Из обоев"; flat: true
                onClicked: Store.edit("accent","")
            }
            Pressable {
                id: colorAction
                text: "Выбрать цвет"
                Accessible.name: text
                implicitHeight: 34; implicitWidth: 134
                base: Theme.fill
                onClicked: colors.start(view.prefs.accent || Theme.accent)
                contentItem: RowLayout {
                    spacing: 9
                    Rectangle {
                        Layout.leftMargin: 12
                        implicitHeight: 17; implicitWidth: 17; radius: 9
                        color: view.prefs.accent || Theme.accent
                        border.color: Theme.line
                    }
                    LabelText { Layout.fillWidth: true; text: view.prefs.accent.toUpperCase() || "Из обоев" }
                    Mark { name: "edit"; size: 14; ink: Theme.muted; Layout.rightMargin: 10 }
                }
            }
        }
    }
    Divider {}
    Setting {
        title: "Шрифт интерфейса"
        detail: "Панель, меню и часы блокировки"
        Choice {
            options: [{name:"Как в NiceRice",id:""}, ...view.fonts.map(f => ({name:f,id:f}))]
            selected: view.prefs.font
            onPicked: id => Store.edit("font",id)
        }
    }
    Setting {
        title: "Значки"
        detail: "Waybar и Quickshell"
        Choice {
            options: [{id:"lucide",name:"Lucide"},{id:"solar",name:"Solar"},{id:"sf",name:"SF Symbols"}]
            selected: view.prefs.icons
            onPicked: id => Store.edit("icons",id)
        }
    }
    Note {
        visible: view.prefs.icons === "sf"
        text: "SF Symbols использует локальный файл SF Pro."
    }
    WallpaperPicker {
        id: pictures
        selected: view.prefs.wallpaper
        onPicked: name => Store.edit("wallpaper",name)
    }
    AccentPicker {
        id: colors
        onPicked: hex => Store.edit("accent", hex)
    }
}
