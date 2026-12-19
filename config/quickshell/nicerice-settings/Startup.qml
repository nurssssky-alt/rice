pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell

PaneBody {
    id: view
    readonly property var items: Store.drafts.startup
    readonly property var apps: DesktopEntries.applications.values.filter(a => a.name && !a.noDisplay)
    function remove(i) { Store.put(items.filter((v,j) => i !== j)) }
    RowLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: 12
        ColumnLayout {
            spacing: 4
            Heading { text: "При входе в Umbriel"; Layout.topMargin: 0; Layout.bottomMargin: 0 }
            Note { text: "Изменения вступят в силу при следующем входе." }
        }
        Item { Layout.fillWidth: true }
        Btn { text: "Добавить"; mark: "add"; onClicked: catalog.open() }
    }
    Divider {}
    ColumnLayout {
        visible: !view.items.length
        Layout.fillWidth: true
        Layout.topMargin: 65
        spacing: 10
        Mark { name: "startup"; size: 36; ink: Theme.muted; Layout.alignment: Qt.AlignHCenter }
        LabelText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: "Приложений в списке пока нет"
            font.pixelSize: 16
            font.weight: Font.DemiBold
        }
        Note {
            text: "Выбери приложения, которые обычно открываешь первым делом."
            horizontalAlignment: Text.AlignHCenter
        }
    }
    Repeater {
        model: view.items
        RowLayout {
            id: row
            required property var modelData
            required property int index
            readonly property var entry: view.apps.find(a => a.id === modelData.id)
            Layout.fillWidth: true
            Layout.minimumHeight: 54
            spacing: 12
            Image {
                visible: !!row.entry?.icon
                source: visible ? Quickshell.iconPath(row.entry.icon) : ""
                sourceSize: Qt.size(32,32)
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                LabelText { Layout.fillWidth: true; text: row.modelData.name; font.pixelSize: 14 }
                Note { visible: !row.entry; text: "Приложение недоступно" }
            }
            SwitchButton {
                text: row.modelData.name
                value: row.modelData.enabled
                onFlipped: yes => Store.put(view.items.map((v,i) => i === row.index ? Object.assign({},v,{enabled:yes}) : v))
            }
            Btn { flat: true; mark: "remove"; tip: "Убрать"; onClicked: view.remove(row.index) }
        }
    }
    Lookup {
        id: catalog
        title: "Добавить в автозапуск"
        hint: "Название приложения"
        items: view.apps.filter(a => !view.items.some(i => i.id === a.id)).map(a =>
            ({id:a.id, name:a.name, tags:a.genericName})).sort((a,b) => a.name.localeCompare(b.name))
        onChosen: app => Store.put([...view.items, {id:app.id, name:app.name, enabled:true}])
    }
}
