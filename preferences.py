"""NiceRice's editable values and conversion to Umbriel, Waybar and gtklock files."""
import gettext
import json
from ctypes import c_float
from pathlib import Path
import re
import tomllib
from xml.etree import ElementTree

import nicerice as nr

ROOT = Path(__file__).resolve().parent
PREFS = nr.RICE / "settings.json"
WM = nr.CFG / "umbriel/config.toml"
KEYS = nr.CFG / "umbriel/keys.toml"
BAR = nr.CFG / "waybar/config.jsonc"
CSS = nr.CFG / "waybar/style.css"
LOCK = nr.CFG / "gtklock/config.ini"
LIB = nr.HOME / ".local/lib/nicerice"
SIDES = ("left", "center", "right")
MODULES = ["umbriel/workspaces", "wlr/taskbar", "mpris", "tray", "network", "pulseaudio", "clock"]
CLOCKS = {"date": "{:L%e %b   %H:%M}", "time": "{:%H:%M}", "seconds": "{:%H:%M:%S}",
          "day": "{:L%a, %e %b   %H:%M}", "numeric": "{:%d.%m   %H:%M}"}
SCHEMES = ["tonal-spot", "vibrant", "neutral", "fidelity", "expressive", "monochrome"]
FONTS = ["", "Onest", "Adwaita Sans", "SF Pro Rounded", "Sans Serif"]
LAYOUTS = ["scrolling", "dwindle", "master", "stacking"]
ROTATIONS = ["normal", "90", "180", "270", "flipped", "flipped-90", "flipped-180", "flipped-270"]
CLARITY = "nicerice_clarity"
VISUAL = ("windows", "motion", "appearance", "bar", "lock")
DEFAULTS = {
    "windows": dict(layout="scrolling", gap=7, radius=12, border=1, opacity=93, inactive=89,
                    blur=True, blurRadius=7, shadow=False),
    "motion": dict(speed=100, spring=85, reduce=False),
    "appearance": dict(scheme="tonal-spot", accent="", font="", icons="solar", wallpaper=""),
    "bar": dict(height=28, clock="date", workspaces="capsules",
                left=MODULES[:2], center=MODULES[2:3], right=MODULES[3:]),
    "lock": dict(blur=4.5, wallpaper="", clock24=True, date=True, size=154, timeout=0),
    "startup": [],
}
RANGES = {"gap": (0, 40), "radius": (0, 36), "border": (0, 6), "opacity": (50, 100),
          "inactive": (50, 100), "blurRadius": (1, 24), "speed": (50, 180), "spring": (65, 110),
          "size": (100, 190), "timeout": (0, 180), "height": (24, 48)}
ENUMS = {"layout": LAYOUTS, "scheme": SCHEMES, "font": FONTS, "icons": ["solar", "lucide", "sf"],
         "clock": list(CLOCKS), "workspaces": ["capsules", "dots", "numbers"]}


def read_prefs():
    data = json.loads(nr.read(PREFS) or "{}")
    if not isinstance(data, dict):
        raise ValueError("Повреждён файл настроек NiceRice")
    return data


def require(condition, message):
    if not condition:
        raise ValueError(message)


def string(value, maximum=256, empty=False):
    require(isinstance(value, str) and (empty or value.strip()) and len(value) <= maximum
            and not re.search(r"[\x00-\x1f\x7f]", value), "Проверь текст или длину строки")
    return value


def validate_visual(group, obj):
    require(group in VISUAL and isinstance(obj, dict) and obj.keys() == DEFAULTS[group].keys(),
            "Неизвестный формат оформления")
    for key, value in obj.items():
        if isinstance(DEFAULTS[group][key], bool):
            require(type(value) is bool, "Ожидается переключатель")
        elif key in ENUMS:
            require(value in ENUMS[key], f"Нет такого варианта · {key}")
        elif key in RANGES:
            lo, hi = RANGES[key]
            require(type(value) is int and lo <= value <= hi, f"Допустимый диапазон {lo}–{hi}")
        elif key == "blur":
            require(type(value) in (float, int) and 0 <= value <= 18, "Проверь радиус размытия")
        elif key == "accent":
            require(value == "" or re.fullmatch(r"#[a-fA-F0-9]{6}", value), "Введи цвет в формате #80ACED")
        elif key == "wallpaper":
            string(value, empty=True)
            require(Path(value).name == value, "Выбери файл из папки обоев")
        elif key in SIDES:
            require(isinstance(value, list) and all(v in MODULES for v in value), "Неизвестный модуль Waybar")
    if group == "bar":
        items = [v for k in SIDES for v in obj[k]]
        require(len(items) == len(set(items)) and items, "Оставь хотя бы один модуль, без повторов")


def xkb_catalog():
    rules = Path("/usr/share/X11/xkb/rules/evdev.xml")
    if not rules.is_file():
        rules = Path("/usr/share/xkeyboard-config-2/rules/evdev.xml")
    tr = gettext.translation("xkeyboard-config", languages=["ru"], fallback=True).gettext
    root = ElementTree.parse(rules)
    layouts = []
    for item in root.findall("layoutList/layout"):
        name = item.findtext("configItem/name")
        title = item.findtext("configItem/description")
        variants = [dict(id="", name="Стандартная")]
        for entry in item.findall("variantList/variant/configItem"):
            variants.append(dict(id=entry.findtext("name"), name=tr(entry.findtext("description"))))
        layouts.append(dict(id=name, name=tr(title), english=title, variants=variants))
    switches = [dict(id="", name="Без переключателя")]
    for item in root.findall("optionList/group/option/configItem"):
        key = item.findtext("name")
        if key.startswith("grp:"):
            switches.append(dict(id=key, name=tr(item.findtext("description"))))
    return layouts, switches


def keyboard_values(obj):
    layouts, switches = xkb_catalog()
    known = {item["id"]: {v["id"] for v in item["variants"]} for item in layouts}
    items = obj["layouts"]
    require(isinstance(items, list) and 1 <= len(items) <= 4, "Выбери от одной до четырёх раскладок")
    seen = set()
    for item in items:
        pair = (item["id"], item["variant"])
        require(pair[0] in known and pair[1] in known[pair[0]], "Неизвестная раскладка")
        require(pair not in seen, "Такая раскладка уже добавлена")
        seen.add(pair)
    require(obj["switch"] in [v["id"] for v in switches], "Неизвестное сочетание для смены языка")
    require(obj["track"] in ("window", "global"), "Проверь режим раскладки")
    extras = obj.get("extra", [])
    require(isinstance(extras, list) and all(re.fullmatch(r"[a-zA-Z0-9_:-]+", x) and not x.startswith("grp:")
                                             for x in extras), "Проверь параметры XKB")
    variants = [i["variant"] for i in items]
    return dict(layout=",".join(i["id"] for i in items), variant=",".join(variants) if any(variants) else "",
                options=",".join(filter(None, [*extras, obj["switch"]])), track_layout=obj["track"])


def key_rows(text):
    return [dict(key=k, **(dict(action=v) if isinstance(v, str) else v))
            for k, v in tomllib.loads(text)["keybinds"].items()]


def chord_id(key):
    aliases = {"super": "mod", "win": "mod", "logo": "mod", "mod4": "mod", "control": "ctrl",
               "enter": "return", "esc": "escape", "pgdn": "page_down", "pgup": "page_up"}
    parts = [aliases.get(k.strip().casefold(), k.strip().casefold()) for k in key.split("+")]
    require(all(parts) and len(parts) == len(set(parts)), "Проверь модификаторы сочетания")
    return "+".join(sorted(parts))


def key_text(rows):
    require(isinstance(rows, list) and 0 < len(rows) <= 1000, "Проверь число сочетаний")
    seen = set()
    lines = ["[keybinds]"]
    for row in rows:
        key = string(row["key"], 120).strip()
        require(re.fullmatch(r"[\w.+-]+", key), f"Проверь сочетание {key}")
        identity = chord_id(key)
        require(identity not in seen, f"Сочетание {key} уже занято")
        seen.add(identity)
        value = {"action": string(row["action"], 4096).strip()}
        for name, item in row.items():
            if name in ("key", "action"):
                continue
            if name in ("repeat", "allow_when_locked", "allow_when_inhibited"):
                require(type(item) is bool, "Недопустимый параметр сочетания")
            elif name == "cooldown_ms":
                require(type(item) is int and 0 <= item <= 3600000, "Проверь интервал повтора")
            elif name in ("release", "submap"):
                string(item, 4096)
            else:
                raise ValueError(f"Неизвестный параметр {name}")
            value[name] = item
        text = quote(value["action"]) if len(value) == 1 else "{ " + ", ".join(
            f"{k} = {quote(v)}" for k, v in value.items()) + " }"
        lines.append(f'{quote(key)} = {text}')
    return "\n".join(lines) + "\n"


def quote(value):
    return json.dumps(value, ensure_ascii=False, allow_nan=False)


def set_fields(text, section, **fields):
    """Edit a regular TOML table without touching other tables or local includes."""
    tag = "[" + section + "]"
    match = re.search(r"(?m)^" + re.escape(tag) + r"[ \t]*(?:#.*)?$", text)
    if not match:
        text = text.rstrip() + "\n\n" + tag + "\n"
        return set_fields(text, section, **fields)
    pos = match.end()
    following = re.search(r"(?m)^\[", text[pos:])
    end = pos + following.start() if following else len(text)
    block = text[pos:end]
    for key, value in fields.items():
        pattern = rf"(?m)^{re.escape(key)}\s*=.*$"
        if value is None:
            block = re.sub(pattern + r"\n?", "", block)
            continue
        line = f"{key} = {quote(value)}"
        if re.search(pattern, block):
            block = re.sub(pattern, lambda _: line, block)
        else:
            block = "\n" + line + block
    return text[:pos] + block + text[end:]


def geometry(output):
    w, h = output["width"], output["height"]
    if output["transform"].endswith(("90", "270")):
        w, h = h, w
    scale = c_float(output["scale"]).value
    return (output["x"], output["y"], int(c_float(w / scale).value), int(c_float(h / scale).value))


def validate_outputs(outputs, connected=None, *, check_overlap=True):
    require(isinstance(outputs, list) and 0 < len(outputs) <= 32, "Не найдены подключённые экраны")
    names = {o["name"] for o in outputs}
    require(len(names) == len(outputs), "Мониторы повторяются")
    if connected is not None:
        require(names == set(connected), "Список мониторов изменился. Обнови данные.")
    rectangles = []
    for o in outputs:
        name = string(o["name"])
        require(re.fullmatch(r"[a-zA-Z0-9_.-]+", name), "Неверное имя выхода")
        require(all(type(o[k]) is int for k in ("x", "y", "width", "height", "hz"))
                and max(abs(o["x"]), abs(o["y"])) <= 100000
                and 0 < min(o["width"], o["height"]) <= max(o["width"], o["height"]) <= 32768
                and 0 <= o["hz"] <= 2000000, "Недопустимая геометрия монитора")
        require(o["transform"] in ROTATIONS and type(o["scale"]) in (int, float)
                and .25 <= o["scale"] <= 4, "Проверь масштаб и поворот")
        require(type(o.get("sharpen", False)) is bool, "Проверь настройку резкости")
        if connected is not None:
            require({k: o[k] for k in ("width", "height", "hz")} in connected[name]["modes"],
                    f"Режим недоступен на {name}")
        x, y, w, h = geometry(o)
        for a, b, u, v in rectangles:
            require(not check_overlap or x >= a + u or a >= x + w or y >= b + v or b >= y + h,
                    "Раздвинь мониторы, чтобы они не перекрывались")
        rectangles.append((x, y, w, h))


def window_config(text, saved):
    if "displays" in saved:
        # A saved profile may contain dormant ports for another dock.
        # Only check overlaps between displays that are connected together.
        validate_outputs(saved["displays"], check_overlap=False)
        configured = tomllib.loads(text).get("output", {})
        for output in saved["displays"]:
            mode = f'{output["width"]}x{output["height"]}'
            if output["hz"]:
                mode += f'@{output["hz"] / 1000:g}'
            name = output["name"]
            section = "output." + (quote(name) if "." in name else name)
            fields = dict(mode=mode, transform=output["transform"], scale=output["scale"],
                          position=[output["x"], output["y"]])
            effect = configured.get(name, {}).get("screen_effect")
            if output.get("sharpen") and output["scale"] < 1:
                require(effect in (None, "", CLARITY), f"На {name} уже настроен другой эффект экрана")
                fields["screen_effect"] = CLARITY
            elif effect == CLARITY:
                # Drop our selector so an inherited effect can take over again.
                fields["screen_effect"] = None
            text = set_fields(text, section, **fields)
    if "keyboard" in saved:
        text = set_fields(text, "input.keyboard", **keyboard_values(saved["keyboard"]))
    if "windows" in saved:
        w = saved["windows"]
        validate_visual("windows", w)
        text = set_fields(text, "layout", mode=w["layout"], gap=w["gap"])
        text = set_fields(text, "appearance", corner_radius=w["radius"], border_width=w["border"])
        text = set_fields(text, "appearance.blur", enabled=w["blur"], radius=w["blurRadius"])
        text = set_fields(text, "appearance.shadow", enabled=w["shadow"])
        # The two base rules precede application-specific exceptions.
        parts = text.split("[[window_rule]]")
        for idx, field in [(1, "opacity"), (2, "inactive")]:
            require(len(parts) > idx and "match.app_id" not in parts[idx]
                    and re.search(r"(?m)^opacity =", parts[idx]), "Не нашёл базовые правила прозрачности")
            parts[idx] = re.sub(r"(?m)^opacity = .*", f'opacity = {w[field] / 100}', parts[idx])
        text = "[[window_rule]]".join(parts)
    if "motion" in saved:
        m = saved["motion"]
        validate_visual("motion", m)
        speed = m["speed"] / 100
        text = set_fields(text, "animation", enabled=not m["reduce"], duration_ms=round(220 / speed))
        for section, ms in {"windows_out": 180, "border": 150, "windows_opacity": 180, "dialogs": 180}.items():
            text = set_fields(text, "animation." + section, duration_ms=round(ms / speed))
        for name, base, damping in [("reflow", 550, 1), ("appear", 600, m["spring"] / 100),
                                    ("travel", 440, m["spring"] / 100 + .05), ("overview", 550, 1)]:
            line = f"{name} = {{ damping = {damping:.2f}, stiffness = {round(base * speed**2)} }}"
            text = re.sub(rf"(?m)^{name} = \{{ damping = .*$", line, text)
    return text


def bar_config(text, css, saved):
    if "bar" in saved:
        b = saved["bar"]
        validate_visual("bar", b)
        data = json.loads(text)
        for side in SIDES:
            data["modules-" + side] = b[side]
        data["height"] = b["height"]
        if b["workspaces"] == "numbers":
            data["umbriel/workspaces"]["format"] = "{index}"
        data["clock"]["format"] = CLOCKS[b["clock"]]
        data["clock"]["interval"] = 1 if b["clock"] == "seconds" else 10
        text = json.dumps(data, ensure_ascii=False, indent=2) + "\n"
        margin = (b["height"] - 6) // 2
        css = css.replace("margin: 11px 3px;", f"margin: {margin}px 3px;")
        if b["workspaces"] == "dots":
            css += """
#workspaces button, #workspaces button.empty,
#workspaces button.active, #workspaces button.focused { min-width: 6px; }
"""
        elif b["workspaces"] == "numbers":
            css += """
#workspaces button, #workspaces button.empty,
#workspaces button.active, #workspaces button.focused {
    font-size: 12px; min-width: 22px; color: @ink;
    background: transparent; margin: 2px 1px;
}
#workspaces button label { font-size: 12px; }
#workspaces button.active, #workspaces button.focused {
    color: @accent; background: alpha(@accent, 0.16);
}
"""
    font = saved.get("appearance", {}).get("font")
    if font and font in FONTS:
        css = css.replace('"SF Pro Rounded", "Onest", "Adwaita Sans"', f'"{font}", "Adwaita Sans"')
    return text, css


def lock_config(text, saved):
    if "lock" in saved:
        lock = saved["lock"]
        validate_visual("lock", lock)
        text = nr.merge_setting(text, "main", "time-format", "%H" if lock["clock24"] else "%I")
        text = nr.merge_setting(text, "main", "date-format", r"%M\n%A\n%-d %b" if lock["date"] else "%M")
    return text


def lock_layout(text, saved):
    size = saved.get("lock", {}).get("size", 154)
    return text.replace('name="scale" value="7"', f'name="scale" value="{size / 22:g}"')


def configure(files, saved):
    if WM in files:
        files[WM] = window_config(files[WM], saved)
    if "keys" in saved and KEYS in files:
        files[KEYS] = key_text(saved["keys"])
    if LOCK in files:
        files[LOCK] = lock_config(files[LOCK], saved)
        layout = LOCK.with_name("layout.ui")
        files[layout] = lock_layout(files[layout], saved)
    if BAR in files:
        files[BAR], files[CSS] = bar_config(files[BAR], files[CSS], saved)
