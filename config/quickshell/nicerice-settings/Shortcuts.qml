pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import "Bindings.js" as KeysMap

FocusScope {
    id: view
    readonly property var rows: Store.drafts.keys
    property int editing: -1
    property bool command: true
    readonly property var existing: editing >= 0 ? rows[editing] : null
    function openEditor(i) {
        editing = i
        command = i < 0 || existing.action.startsWith("spawn ")
        actionField.text = existing ? existing.action.slice(command ? 6 : 0) : ""
        keyField.text = existing?.key ?? ""
        editor.open()
    }
    function save() {
        const updated = [...rows]
        const item = Object.assign({}, existing ?? {repeat:false}, {key:KeysMap.normal(keyField.text),
            action:(command ? "spawn " : "") + actionField.text.trim()})
        if (existing && existing.action !== item.action) {
            delete item.allow_when_locked
            delete item.allow_when_inhibited
            delete item.release
        }
        if (editing >= 0) updated[editing] = item
        else updated.unshift(item)
        editor.close()
        Store.put(updated)
        if (editing < 0) { query.clear(); entries.positionViewAtBeginning() }
    }
    ColumnLayout {
        anchors.fill: parent
        anchors { leftMargin: view.width < 515 ? 18 : 32; rightMargin: view.width < 515 ? 18 : 32; topMargin: 12; bottomMargin: 14 }
        spacing: 13
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Field { id: query; Layout.fillWidth: true; placeholderText: "Действие или сочетание"; search: true }
            Btn { mark: "add"; text: "Добавить"; onClicked: view.openEditor(-1) }
        }
        ListView {
            id: entries
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollIndicator.vertical: ScrollIndicator {}
            readonly property string term: query.text.toLowerCase().replace(/\s+/g,"")
            model: view.rows.map((v,i) => ({idx:i, key:v.key, label:KeysMap.label(v), action:v.action})).filter(v =>
                !term || [v.key, v.label, KeysMap.pretty(v.key), v.action].some(s =>
                    s.toLowerCase().replace(/\s+/g,"").includes(term)))
            onModelChanged: positionViewAtBeginning()
            Keys.onReturnPressed: if (currentItem) view.openEditor(model[currentIndex].idx)
            Note { text: "По этому запросу ничего нет"; visible: !entries.count; anchors.centerIn: parent }
            delegate: Pressable {
                id: item
                required property var modelData
                width: entries.width - 6
                height: 45
                text: modelData.label
                Accessible.name: text + ", " + KeysMap.pretty(modelData.key)
                onClicked: view.openEditor(modelData.idx)
                contentItem: RowLayout {
                    spacing: 12
                    LabelText { text: item.text; Layout.fillWidth: true; Layout.leftMargin: 9; font.pixelSize: 14 }
                    Rectangle {
                        implicitWidth: Math.min(entries.width * .55, key.implicitWidth + 18)
                        implicitHeight: 26
                        color: Theme.fill
                        border.color: Qt.alpha(Theme.ink, .06)
                        radius: 7
                        Layout.rightMargin: 8
                        LabelText {
                            id: key
                            anchors.centerIn: parent
                            width: parent.width - 14
                            horizontalAlignment: Text.AlignHCenter
                            text: KeysMap.pretty(item.modelData.key)
                            color: Theme.muted
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }
        }
    }
    Modal {
        id: editor
        preferred: 480
        readonly property string identity: KeysMap.identity(keyField.text)
        readonly property var conflict: view.rows.find((row,i) =>
            i !== view.editing && KeysMap.identity(row.key) === identity)
        closePolicy: Store.recording ? Popup.NoAutoClose : Popup.CloseOnEscape
        onClosed: Store.recording = false
        onOpened: if (view.editing < 0) actionField.forceActiveFocus()
        contentItem: ColumnLayout {
            spacing: 12
            RowLayout {
                Layout.fillWidth: true
                LabelText {
                    Layout.fillWidth: true
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                    text: view.existing ? KeysMap.label(view.existing) : "Новое сочетание"
                }
                IconButton { glyph: "close"; text: "Закрыть"; size: 15; onClicked: editor.close() }
            }
            RowLayout {
                LabelText { Layout.fillWidth: true; text: "Действие" }
                Choice {
                    options: [{name:"Запустить команду", id:true},{name:"Действие Umbriel", id:false}]
                    selected: view.command
                    onPicked: v => view.command = v
                }
            }
            Field {
                id: actionField
                Layout.fillWidth: true
                placeholderText: view.command ? "Например, kitty" : "Например, window-center"
            }
            LabelText { text: "Сочетание"; Layout.topMargin: 4 }
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Field {
                    id: keyField
                    Layout.fillWidth: true
                    placeholderText: "Win+Shift+K"
                    maximumLength: 120
                    onEditingFinished: text = KeysMap.normal(text)
                }
                Btn {
                    text: "Записать"; mark: "keyboard"
                    onClicked: { Store.recording = true; recorder.open() }
                }
            }
            Note {
                text: editor.conflict ? "Уже занято · " + KeysMap.label(editor.conflict) :
                    view.existing?.allow_when_locked ? "При смене команды сочетание отключится на экране блокировки." :
                    "Можно нажать клавиши или ввести их названия вручную."
                color: editor.conflict ? Theme.rose : Theme.muted
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 9
                Btn {
                    visible: view.editing >= 0
                    text: "Удалить"; flat: true; destructive: true
                    onClicked: {
                        const i = view.editing
                        editor.close()
                        Store.put(view.rows.filter((v,j) => i !== j))
                    }
                }
                Item { Layout.fillWidth: true }
                Btn { text: "Отмена"; onClicked: editor.close() }
                Btn {
                    text: "Готово"; primary: true
                    available: !!actionField.text.trim() && !!keyField.text.trim() && !editor.conflict
                    onClicked: view.save()
                }
            }
        }
    }
    Modal {
        id: recorder
        preferred: 398
        closePolicy: Popup.NoAutoClose
        onOpened: capture.forceActiveFocus()
        onClosed: Store.recording = false
        Component.onDestruction: Store.recording = false
        Connections {
            target: Store
            function onRecordingChanged() { if (!Store.recording) recorder.close() }
        }
        contentItem: FocusScope {
            id: capture
            implicitHeight: 130
            focus: true
            Keys.onShortcutOverride: e => e.accepted = true
            Keys.onPressed: e => {
                e.accepted = true
                if (e.isAutoRepeat || !Store.recording) return
                if (e.key === Qt.Key_Escape && !e.modifiers) { Store.recording = false; return }
                if (!Store.inhibited) return
                const value = KeysMap.chord(e.key, e.modifiers, e.nativeScanCode, e.text)
                if (value) {
                    keyField.text = value
                    Store.recording = false
                }
            }
            ColumnLayout {
                anchors.fill: parent
                spacing: 8
                LabelText {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: Store.inhibited ? "Нажми сочетание" : "Ожидаю разрешения Umbriel"
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                }
                Note {
                    horizontalAlignment: Text.AlignHCenter
                    text: Store.inhibited ? "Esc для отмены" : "Если запись не начнётся, впиши сочетание вручную."
                }
                Btn { Layout.alignment: Qt.AlignHCenter; text: "Отмена"; onClicked: Store.recording = false }
            }
        }
    }
}
