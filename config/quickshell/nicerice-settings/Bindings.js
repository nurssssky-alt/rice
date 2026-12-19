const titles = {
    "show search":"Поиск приложений", "show controls":"Центр управления", "show calendar":"Календарь",
    "show wallpapers":"Выбрать обои", "settings":"Настройки NiceRice", "lock":"Заблокировать экран",
    "shot":"Снимок области", "shot all":"Снимок всех экранов",
    "spawn kitty":"Терминал", 'spawn xdg-open "$HOME"':"Файлы", "browser":"Браузер",
    "visualizer":"Визуализатор звука",
    "cheatsheet-toggle":"Подсказки Umbriel", "session-quit":"Выйти из сеанса",
    "shortcuts-inhibit-toggle":"Перехват сочетаний", "window-close":"Закрыть окно",
    "overview-toggle":"Обзор рабочих столов", "overview-toggle spread":"Обзор окон",
    "window-toggle-maximize":"Развернуть с отступами", "window-toggle-fullscreen":"На весь экран",
    "window-toggle-maximize-to-edges":"Развернуть до краёв", "window-toggle-floating":"Плавающее окно",
    "window-focus-switch-floating":"К плавающему окну", "window-toggle-pinned":"Закрепить окно",
    "column-center":"По центру экрана", "window-cycle-primary-extent":"Следующий размер окна",
    "window-cycle-primary-extent-back":"Предыдущий размер окна", "column-toggle-tabbed":"Вкладки в колонке",
    "column-focus-tab-next":"Следующая вкладка", "column-focus-tab-previous":"Предыдущая вкладка",
    "window-consume-or-expel-left":"Объединить или разделить слева",
    "window-consume-or-expel-right":"Объединить или разделить справа",
    "workspace-previous":"Предыдущий рабочий стол", "workspace-next":"Следующий рабочий стол",
    "window-move-to-workspace-previous":"На предыдущий рабочий стол",
    "window-move-to-workspace-next":"На следующий рабочий стол",
    "window-toggle-scratchpad":"Спрятать окно", "scratchpad-toggle":"Показать скрытое окно",
    "spawn playerctl play-pause":"Воспроизведение и пауза", "spawn playerctl next":"Следующий трек",
    "spawn playerctl previous":"Предыдущий трек"
}
const direction = {left:"влево", right:"вправо", up:"вверх", down:"вниз"}
const movements = {"column-move":"Сдвинуть колонку", "window-move":"Сдвинуть окно", "output-focus":"Перейти на монитор",
    "window-focus":"Сменить фокус", "window-focus-or-output":"Сменить фокус", "window-move-to-output":"Перенести на монитор"}
function label(row) {
    const a = row.action.replace("spawn $HOME/.local/bin/nicerice ", "")
    if (titles[a]) return titles[a]
    if (a.startsWith("spawn kitty --class nicerice-term")) return "Плавающий терминал"
    if (a.startsWith("spawn wpctl")) return a.includes("SOURCE") ? "Микрофон" :
        a.includes("mute") ? "Отключить звук" : (a.endsWith("+") ? "Громче" : "Тише")
    const desktop = a.match(/^(workspace-switch|window-move-to-workspace) --index (\d+)$/)
    if (desktop) return (desktop[1] === "workspace-switch" ? "Рабочий стол " : "Перенести на стол ") + desktop[2]
    const move = a.match(/^(.+)-(left|right|up|down)$/)
    if (move && movements[move[1]]) return movements[move[1]] + " " + direction[move[2]]
    if (a.startsWith("window-modify-")) return (a.includes(" +") ? "Увеличить " : "Уменьшить ") +
            (a.includes("primary") ? "ширину" : "высоту")
    return a.replace(/^spawn /,"")
}
const friendly = {Mod:"Win",Return:"Enter",Escape:"Esc",Left:"←",Right:"→",Up:"↑",Down:"↓",Space:"Пробел",
    WheelUp:"Колесо ↑",WheelDown:"Колесо ↓",Page_Up:"PgUp",Page_Down:"PgDn",Comma:",",Period:".",
    Minus:"−",Equal:"=",Slash:"/",XF86AudioMute:"Без звука",XF86AudioMicMute:"Микрофон",
    XF86AudioRaiseVolume:"Звук +",XF86AudioLowerVolume:"Звук −",XF86AudioPlay:"Пауза",
    XF86AudioNext:"Дальше",XF86AudioPrev:"Назад"}
function pretty(key) {
    return key.split("+").map(v => friendly[v] ?? v).join("  +  ")
}
function normal(key) {
    return key.trim().split("+").map(s => s.trim().replace(/^(win|super|logo|mod4|mod)$/i,"Mod")
        .replace(/^control$/i,"Ctrl").replace(/^enter$/i,"Return").replace(/^esc$/i,"Escape")
        .replace(/^pgup$/i,"Page_Up").replace(/^pgdn$/i,"Page_Down")).join("+")
}
function identity(key) { return normal(key).toLowerCase().split("+").sort().join("+") }
function chord(key, mods, scan, text) {
    const parts = []
    if (mods & Qt.MetaModifier) parts.push("Mod")
    if (mods & Qt.ControlModifier) parts.push("Ctrl")
    if (mods & Qt.AltModifier) parts.push("Alt")
    if (mods & Qt.ShiftModifier) parts.push("Shift")
    const symbol = {
        [Qt.Key_Return]:"Return", [Qt.Key_Enter]:"KP_Enter", [Qt.Key_Escape]:"Escape", [Qt.Key_Space]:"Space",
        [Qt.Key_Tab]:"Tab", [Qt.Key_Backtab]:"Tab", [Qt.Key_Backspace]:"BackSpace", [Qt.Key_Insert]:"Insert",
        [Qt.Key_Delete]:"Delete", [Qt.Key_Home]:"Home", [Qt.Key_End]:"End", [Qt.Key_Print]:"Print",
        [Qt.Key_PageUp]:"Page_Up", [Qt.Key_PageDown]:"Page_Down", [Qt.Key_Left]:"Left", [Qt.Key_Right]:"Right",
        [Qt.Key_Up]:"Up", [Qt.Key_Down]:"Down", [Qt.Key_Minus]:"Minus", [Qt.Key_Equal]:"Equal",
        [Qt.Key_Comma]:"Comma", [Qt.Key_Period]:"Period", [Qt.Key_Slash]:"Slash", [Qt.Key_Backslash]:"Backslash",
        [Qt.Key_QuoteLeft]:"grave", [Qt.Key_Apostrophe]:"apostrophe", [Qt.Key_Semicolon]:"semicolon",
        [Qt.Key_BracketLeft]:"bracketleft", [Qt.Key_BracketRight]:"bracketright", [Qt.Key_CapsLock]:"Caps_Lock",
        [Qt.Key_VolumeUp]:"XF86AudioRaiseVolume", [Qt.Key_VolumeDown]:"XF86AudioLowerVolume",
        [Qt.Key_VolumeMute]:"XF86AudioMute", [Qt.Key_MediaPlay]:"XF86AudioPlay",
        [Qt.Key_MediaNext]:"XF86AudioNext", [Qt.Key_MediaPrevious]:"XF86AudioPrev"
    }
    const row = [[10,"1234567890"],[24,"QWERTYUIOP"],[38,"ASDFGHJKL"],[52,"ZXCVBNM"]]
    const physical = row.find(a => scan >= a[0] && scan < a[0] + a[1].length)
    let name = symbol[key]
    if (key >= Qt.Key_F1 && key <= Qt.Key_F35) name = "F" + (key - Qt.Key_F1 + 1)
    else if ((key >= Qt.Key_A && key <= Qt.Key_Z) || (key >= Qt.Key_0 && key <= Qt.Key_9)) name = String.fromCharCode(key)
    else if (!name && physical) name = physical[1][scan - physical[0]]
    if (!name) return ""
    return [...parts, name].join("+")
}
