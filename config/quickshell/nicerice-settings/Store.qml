pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: state
    readonly property var sections: [
        {key: "displays", title: "Мониторы", file: "Displays", tags: "экран разрешение масштаб частота поворот расположение герц резкость чёткость четкость"},
        {key: "keyboard", title: "Клавиатура", file: "Keyboard", tags: "язык раскладки смена ввод xkb"},
        {key: "keys", title: "Сочетания", file: "Shortcuts", tags: "бинды кейбинды клавиши команды win горячие"},
        {key: "windows", title: "Окна", file: "Windows", tags: "отступы рамки прозрачность размытие тени углы скругление тайлинг"},
        {key: "motion", title: "Анимации", file: "Animations", tags: "скорость пружина движение плавность"},
        {key: "appearance", title: "Оформление", file: "Appearance", tags: "обои палитра тема цвет фон акцент шрифт иконки значки matugen"},
        {key: "bar", title: "Waybar", file: "Bar", tags: "панель вейбар часы высота модули трек время рабочие столы"},
        {key: "lock", title: "Блокировка", file: "Lock", tags: "пароль часы дата экран таймер сон gtklock"},
        {key: "startup", title: "Автозапуск", file: "Startup", tags: "приложения вход запуск"},
        {key: "profiles", title: "Профили", file: "Profiles", tags: "сохранить экспорт импорт оформление тема"}
    ]
    property int index: 0
    readonly property var section: sections[index]
    readonly property string page: section.key
    property var data: ({})
    property var drafts: ({})
    readonly property bool ready: !!data.values
    readonly property bool dirty: ready && JSON.stringify(drafts[page]) !== JSON.stringify(data.values[page])
    property bool busy: false
    property string error: ""
    property string notice: ""
    property var prompt: null
    property var request: ({})
    property bool recording: false
    property bool inhibited: false
    property int dialogs: 0
    property int seconds: 0
    readonly property int controlWidth: 222
    signal resetPage()

    function notify(message) {
        notice = message
        hide.restart()
    }
    function ask(title, body, action, callback) {
        prompt = {title, body, action, callback}
    }
    function guard(callback) {
        if (busy || data.pending || dialogs > 0) return
        if (!dirty) { callback(); return }
        ask("Отменить правки?", "В разделе «" + section.title + "» есть несохранённые изменения.",
            "Отменить правки", () => { discard(); callback() })
    }
    function navigate(next) {
        if (next !== index && next >= 0)
            guard(() => { error = ""; notice = ""; index = next })
    }
    function put(value) {
        if (!busy) {
            drafts = Object.assign({}, drafts, {[page]: value})
            error = ""
        }
    }
    function edit(field, value) { put(Object.assign({}, drafts[page], {[field]: value})) }
    function discard() {
        drafts = data.values
        error = ""
        resetPage()
    }
    function apply() {
        if (dirty) send({op: "apply", group: page, value: drafts[page]})
    }
    function reload() { guard(() => send({op: "read"})) }
    function send(message) {
        if (busy) return
        busy = true
        error = ""
        notice = ""
        request = Object.assign({revision: data.revision}, message)
        process.stdinEnabled = true
        process.running = true
    }
    function finish(output) {
        busy = false
        let result
        try { result = JSON.parse(output) } catch (_) {
            error = "Не удалось получить ответ от NiceRice. Обнови данные."
            return
        }
        if (!result.ok) {
            error = result.error
            if (data.pending) Qt.callLater(() => send({op: "read"}))
            return
        }
        drafts = result.data.values
        data = Object.assign({}, data, result.data)
        if (data.pending) {
            updateSeconds()
        } else if (request.op !== "read") {
            const notes = {"profile-save":"Профиль сохранён", "profile-apply":"Профиль применён",
                "profile-delete":"Профиль удалён", "profile-export":"Файл сохранён", "profile-import":"Профиль добавлен",
                "confirm":"Настройки мониторов сохранены", "undo":"Возвращены прежние настройки"}
            notify(notes[request.op] ?? (page === "startup" ? "Сохранено для следующего входа" : "Изменения применены"))
        }
    }
    function updateSeconds() {
        if (!data.pending) return
        seconds = Math.max(0, Math.ceil(data.pending.expires - Date.now() / 1000))
        if (seconds === 0 && !busy) send({op: "undo", token: data.pending.token})
    }
    function wallpaper(name) {
        return data.wallpapers?.find(w => w.name === name)?.url ?? Theme.palette.url ?? ""
    }

    Timer { id: hide; interval: 2100; onTriggered: state.notice = "" }
    Timer { running: !!state.data.pending; interval: 200; repeat: true; onTriggered: state.updateSeconds() }
    Process {
        id: process
        command: ["/usr/bin/python3", "-B", Theme.home + "/.local/lib/nicerice/settings.py"]
        onStarted: { write(JSON.stringify(state.request) + "\n"); stdinEnabled = false }
        stdout: StdioCollector { id: reply }
        onExited: state.finish(reply.text)
    }
}
