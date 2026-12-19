//@ pragma AppId nicerice-settings
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

ShellRoot {
    Component.onCompleted: {
        Quickshell.watchFiles = false
        Store.send({op: "read"})
    }
    ShortcutInhibitor {
        id: inhibitor
        window: win
        enabled: Store.recording
        onActiveChanged: Store.inhibited = active
        onCancelled: Store.recording = false
    }
    IpcHandler {
        target: "settings"
        function status(): string {
            return Store.ready && page.status === Loader.Ready ? Store.page : Store.error || "loading"
        }
    }
    FloatingWindow {
        id: win
        visible: true
        color: "transparent"
        title: "Настройки NiceRice"
        implicitWidth: 924
        implicitHeight: 644
        minimumSize: Qt.size(550, 418)
        // Intercept the request before Wayland unmaps the surface. Reopening
        // it from onClosed would leave a hidden Quickshell instance running.
        Connections {
            target: body.Window.window
            function onClosing(event) {
                if (!Store.busy && !Store.dirty && !Store.dialogs) return
                event.accepted = false
                Store.guard(() => Qt.quit())
            }
        }
        onClosed: Qt.quit()
        readonly property bool mini: width < 735
        readonly property real gutter: body.width < 515 ? 18 : 32
        Rectangle { anchors.fill: parent; color: Qt.alpha(Theme.surface, .875) }
        Sidebar {
            id: sidebar
            collapsed: win.mini
            width: collapsed ? 62 : 212
            height: parent.height
            onDrag: win.startSystemMove()
        }
        Item {
            id: body
            anchors { left: sidebar.right; top: parent.top; bottom: parent.bottom; right: parent.right }
            Item {
                id: header
                width: parent.width; height: 65
                MouseArea {
                    anchors.fill: parent
                    onPressed: win.startSystemMove()
                    onDoubleClicked: win.maximized = !win.maximized
                }
                RowLayout {
                    anchors { fill: parent; leftMargin: win.gutter; rightMargin: 20 }
                    spacing: 8
                    LabelText {
                        Layout.fillWidth: true
                        text: Store.section.title
                        font.family: Theme.rounded
                        font.pixelSize: win.mini ? 20 : 23
                        font.weight: Font.DemiBold
                        font.letterSpacing: -.55
                    }
                    LabelText {
                        visible: Store.busy
                        text: Store.ready ? "Сохраняю…" : "Загрузка…"
                        font.pixelSize: 12
                        color: Theme.muted
                    }
                    Btn {
                        visible: Store.dirty && !Store.busy
                        text: "Отмена"; flat: true
                        onClicked: Store.discard()
                    }
                    Btn {
                        visible: Store.dirty && !Store.busy
                        text: "Применить"; primary: true
                        available: page.item?.canApply ?? true
                        onClicked: Store.apply()
                    }
                    IconButton {
                        visible: !Store.busy && !Store.dirty
                        text: "Обновить данные"
                        glyph: "reload"; size: 16; ink: Theme.muted
                        onClicked: Store.reload()
                    }
                    IconButton {
                        text: "Закрыть"
                        glyph: "close"; size: 16
                        base: Theme.fill
                        onClicked: Store.guard(() => Qt.quit())
                    }
                }
            }
            Loader {
                id: page
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; top: header.bottom }
                active: Store.ready
                source: Store.section.file + ".qml"
                focus: true
                enabled: !Store.busy
                onLoaded: enterPage.restart()
                transform: Translate { id: offset }
                ParallelAnimation {
                    id: enterPage
                    Motion { target: page; property: "opacity"; from: .35; to: 1; duration: Theme.fade }
                    Motion { target: offset; property: "y"; from: Theme.reduce ? 0 : 6; to: 0; duration: Theme.shift }
                }
            }
            Connections {
                target: Store
                function onResetPage() { page.active = false; page.active = true }
            }
            Rectangle {
                id: status
                anchors { bottom: parent.bottom; bottomMargin: 16; horizontalCenter: parent.horizontalCenter }
                width: Math.min(parent.width - 32, Math.max(180, message.implicitWidth + (Store.error ? 62 : 34)))
                height: Math.max(40, message.contentHeight + 20)
                visible: opacity > 0
                opacity: !!Store.error || !!Store.notice ? 1 : 0
                Behavior on opacity { Motion {} }
                radius: 11
                color: Theme.colors.surface_container_high ?? "#292d32"
                border.color: Store.error ? Qt.alpha(Theme.rose, .45) : Theme.line
                LabelText {
                    id: message
                    anchors { left: parent.left; leftMargin: 16; right: parent.right; rightMargin: Store.error ? 44 : 16; verticalCenter: parent.verticalCenter }
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    text: Store.error || Store.notice
                    color: Store.error ? Theme.rose : Theme.ink
                }
                IconButton {
                    anchors { verticalCenter: parent.verticalCenter; right: parent.right; rightMargin: 4 }
                    visible: !!Store.error
                    text: "Скрыть"; glyph: "close"; size: 13
                    onClicked: Store.error = ""
                }
            }
        }
        Shortcut {
            sequence: "Ctrl+S"
            enabled: !Store.dialogs && !Store.busy && (page.item?.canApply ?? true)
            onActivated: Store.apply()
        }
        Shortcut { sequence: "Ctrl+F"; enabled: !Store.dialogs; onActivated: sidebar.search() }
        Shortcut { sequence: "Ctrl+W"; enabled: !Store.dialogs; onActivated: Store.guard(() => Qt.quit()) }
        Repeater {
            model: [Qt.LeftEdge, Qt.RightEdge, Qt.TopEdge, Qt.BottomEdge,
                    Qt.TopEdge | Qt.LeftEdge, Qt.TopEdge | Qt.RightEdge,
                    Qt.BottomEdge | Qt.LeftEdge, Qt.BottomEdge | Qt.RightEdge]
            MouseArea {
                required property int modelData
                readonly property bool verticalEdge: (modelData & (Qt.LeftEdge | Qt.RightEdge)) !== 0
                readonly property bool horizontalEdge: (modelData & (Qt.TopEdge | Qt.BottomEdge)) !== 0
                readonly property bool corner: verticalEdge && horizontalEdge
                enabled: !win.maximized && !win.fullscreen
                width: corner ? 12 : verticalEdge ? 5 : parent.width
                height: corner ? 12 : horizontalEdge ? 5 : parent.height
                x: modelData & Qt.RightEdge ? parent.width - width : 0
                y: modelData & Qt.BottomEdge ? parent.height - height : 0
                cursorShape: corner ? (modelData === (Qt.TopEdge | Qt.LeftEdge) ||
                    modelData === (Qt.BottomEdge | Qt.RightEdge) ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor)
                    : verticalEdge ? Qt.SizeHorCursor : Qt.SizeVerCursor
                onPressed: win.startSystemResize(modelData)
            }
        }
        Modal {
            id: ask
            readonly property var question: Store.prompt
            readonly property var task: Store.data.pending
            visible: !!question || !!task
            closePolicy: task ? Popup.NoAutoClose : Popup.CloseOnEscape
            onClosed: Store.prompt = null
            contentItem: ColumnLayout {
                spacing: 12
                LabelText {
                    Layout.fillWidth: true
                    font.pixelSize: 18; font.weight: Font.DemiBold
                    text: ask.task ? "Оставить новые настройки?" : ask.question?.title ?? ""
                    wrapMode: Text.Wrap
                }
                Note {
                    font.pixelSize: 14
                    text: ask.task ? "Прежние настройки вернутся через " + Store.seconds + " с." : ask.question?.body ?? ""
                }
                RowLayout {
                    Layout.topMargin: 8
                    Layout.alignment: Qt.AlignRight
                    spacing: 8
                    Btn {
                        text: ask.task ? "Вернуть" : "Назад"
                        available: !Store.busy
                        onClicked: {
                            if (ask.task) Store.send({op:"undo", token:ask.task.token})
                            else Store.prompt = null
                        }
                    }
                    Btn {
                        text: ask.task ? "Оставить" : ask.question?.action ?? ""
                        primary: true
                        available: !Store.busy
                        onClicked: {
                            if (ask.task) Store.send({op:"confirm", token:ask.task.token})
                            else {
                                const action = ask.question.callback
                                Store.prompt = null
                                action()
                            }
                        }
                    }
                }
            }
        }
    }
}
