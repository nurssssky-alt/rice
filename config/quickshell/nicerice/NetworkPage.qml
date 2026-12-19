pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell.Networking

ColumnLayout {
    id: root
    spacing: 4
    readonly property var devices: Networking.devices.values
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wired: devices.filter(d => d.type === DeviceType.Wired)
    property var selected: null
    property string error: ""

    function activate(n) {
        error = ""
        if (n.connected) {
            n.disconnect()
        } else if (n.known || n.security === WifiSecurityType.Open || n.security === WifiSecurityType.Owe) {
            n.connect()
        } else if ([WifiSecurityType.Sae, WifiSecurityType.Wpa2Psk, WifiSecurityType.WpaPsk].includes(n.security)) {
            selected = n
            password.forceActiveFocus()
        } else {
            edit()
        }
    }
    function edit() { Hub.launch(["kitty", "-e", "nmtui"]) }
    function join() {
        if (!selected || !password.text.length) return
        selected.connectWithPsk(password.text)
        password.clear()
        selected = null
    }
    Binding {
        target: root.wifi
        property: "scannerEnabled"
        value: true
        when: !!root.wifi && Networking.wifiEnabled
        restoreMode: Binding.RestoreBindingOrValue
    }

    Heading { Layout.fillWidth: true; title: "Сеть"; back: "controls" }
    Repeater {
        model: root.wired
        RowAction {
            required property var modelData
            Layout.fillWidth: true
            text: "Ethernet"
            detail: (modelData.connected ? "Подключено" : "Нет соединения")
                    + (root.wired.length > 1 ? "  ·  " + modelData.name : "")
            glyph: "wired"
            selected: modelData.connected
            onClicked: root.edit()
        }
    }
    RowAction {
        visible: !!root.wifi
        Layout.fillWidth: true
        glyph: "wifi"
        text: "Wi-Fi"
        detail: Networking.wifiEnabled ? "Включён" : "Выключен"
        selected: Networking.wifiEnabled
        available: Networking.wifiHardwareEnabled
        onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
    }
    RowLayout {
        visible: !!root.selected
        Layout.fillWidth: true
        TextField {
            id: password
            Layout.fillWidth: true
            padding: 8
            font.family: Theme.family
            placeholderText: "Пароль " + (root.selected?.name ?? "")
            placeholderTextColor: Theme.muted
            color: Theme.ink
            echoMode: TextInput.Password
            background: Rectangle { radius: 11; color: Theme.fill; border.color: Theme.accent }
            onAccepted: root.join()
        }
        IconButton { glyph: "enter"; text: "Подключить"; onClicked: root.join() }
        IconButton { glyph: "close"; text: "Отмена"; onClicked: { password.clear(); root.selected = null } }
    }
    ListView {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(5, count) * Theme.detailHeight
        visible: Networking.wifiEnabled && !!root.wifi && count > 0
        clip: true
        model: (root.wifi?.networks.values ?? []).filter(n => n.name).sort((a,b) =>
            Number(b.connected) - Number(a.connected) || b.signalStrength - a.signalStrength)
        delegate: RowAction {
            id: net
            required property var modelData
            width: ListView.view.width
            text: modelData.name
            glyph: "wifi"
            available: !modelData.stateChanging
            detail: modelData.stateChanging ? "Подключение…" : modelData.connected ? "Отключиться" :
                    modelData.known ? "Сохранённая сеть" : "Подключиться"
            selected: modelData.connected
            onClicked: root.activate(modelData)
            Connections {
                target: net.modelData
                function onConnectionFailed() { root.error = "Не удалось подключиться к " + net.text }
            }
        }
    }
    LabelText {
        Layout.fillWidth: true
        visible: !!root.error || (!root.wifi && !root.wired.length)
        wrapMode: Text.Wrap
        maximumLineCount: 2
        color: root.error ? Theme.rose : Theme.muted
        text: root.error || "Нет доступных интерфейсов"
    }
    RowAction {
        Layout.fillWidth: true
        glyph: "sliders"
        accessory: "right"
        text: "Настроить подключения"
        onClicked: root.edit()
    }
}
