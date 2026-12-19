pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth

ColumnLayout {
    id: root
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool powered: adapter?.enabled ?? false
    property bool scanning: false
    property bool ownScan: false
    spacing: 4

    function stopScan() {
        if (ownScan && adapter?.discovering) adapter.discovering = false
        scanning = false
        ownScan = false
    }
    function scan() {
        if (scanning) { stopScan(); return }
        if (!adapter || !powered) return
        scanning = true
        ownScan = !adapter.discovering
        if (ownScan) adapter.discovering = true
        timeout.restart()
    }
    function action(d) {
        if (d.pairing) d.cancelPair()
        else if (d.connected) d.disconnect()
        else if (d.paired) d.connect()
        else d.pair()
    }
    Timer { id: timeout; interval: 30000; onTriggered: root.stopScan() }
    onPoweredChanged: if (!powered) stopScan()
    Component.onDestruction: stopScan()

    Heading { Layout.fillWidth: true; title: "Bluetooth"; back: "controls" }
    RowAction {
        Layout.fillWidth: true
        glyph: "bluetooth"
        available: !!root.adapter
        selected: root.powered
        text: !root.adapter ? "Нет адаптера" : root.powered ? "Включён" : "Выключен"
        onClicked: root.adapter.enabled = !root.powered
    }
    ListView {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(6, count) * Theme.detailHeight
        visible: root.powered && count > 0
        clip: true
        model: (root.adapter?.devices.values ?? []).filter(d => d.paired || d.connected || root.scanning)
                .sort((a,b) => Number(b.connected) - Number(a.connected) || Number(b.paired) - Number(a.paired)
                               || a.name.localeCompare(b.name))
        delegate: RowAction {
            required property var modelData
            width: ListView.view.width
            glyph: "bluetooth"
            text: modelData.name || modelData.address
            detail: modelData.connected ? "Отключить" + (modelData.batteryAvailable ? "  ·  " +
                      Math.round(modelData.battery * 100) + "%" : "") :
                    modelData.pairing ? "Отменить сопряжение" : modelData.paired ? "Подключить" : "Создать пару"
            selected: modelData.connected
            onClicked: root.action(modelData)
        }
    }
    RowAction {
        visible: root.powered
        Layout.fillWidth: true
        text: root.scanning ? "Остановить поиск" : "Найти устройства"
        glyph: root.scanning ? "close" : "search"
        onClicked: root.scan()
    }
}
