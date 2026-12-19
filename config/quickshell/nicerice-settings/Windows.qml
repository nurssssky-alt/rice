import QtQuick
import QtQuick.Layouts
import QtQuick.Effects

PaneBody {
    id: view
    readonly property var prefs: Store.drafts.windows
    Backdrop {
        id: sample
        Layout.fillWidth: true
        Layout.preferredHeight: 158
        blur: view.prefs.blur ? view.prefs.blurRadius / 100 : 0
        shade: .08
        Row {
            id: pair
            anchors.centerIn: parent
            spacing: view.prefs.gap
            layer.enabled: view.prefs.shadow
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: "#e0000000"
                shadowBlur: .72
                shadowVerticalOffset: 6
            }
            SampleWindow {
                width: Math.min(196, sample.width * .39)
                height: 106
                active: true
            }
            SampleWindow {
                width: Math.min(152, sample.width * .32)
                height: 106
            }
        }
    }
    Setting {
        Layout.topMargin: 12
        title: "Расположение окон"
        Choice {
            options: [{id:"scrolling", name:"Прокрутка"},{id:"dwindle",name:"Деление пополам"},
                      {id:"master", name:"Главное окно"},{id:"stacking",name:"Свободное"}]
            selected: view.prefs.layout
            onPicked: id => Store.edit("layout",id)
        }
    }
    ScaleRow { title: "Отступы"; field: "gap"; start: 0; end: 40 }
    ScaleRow { title: "Скругление"; field: "radius"; start: 0; end: 36 }
    ScaleRow { title: "Толщина рамки"; field: "border"; start: 0; end: 6 }
    Divider {}
    ScaleRow { title: "Непрозрачность активного окна"; field: "opacity"; start: 50; end: 100; unit: "%" }
    ScaleRow { title: "Остальные окна"; field: "inactive"; start: 50; end: 100; unit: "%" }
    Setting {
        title: "Размытие фона"
        SwitchButton { text: "Размытие фона"; value: view.prefs.blur; onFlipped: yes => Store.edit("blur", yes) }
    }
    ScaleRow { title: "Радиус размытия"; field: "blurRadius"; start: 1; end: 24; enabled: view.prefs.blur }
    Setting {
        title: "Тени"
        SwitchButton { text: "Тени"; value: view.prefs.shadow; onFlipped: yes => Store.edit("shadow",yes) }
    }
}
