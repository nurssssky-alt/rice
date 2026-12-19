#!/usr/bin/python3
"""Deploy a user-owned copy; snapshot changed files only, never packages."""
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import stat
import subprocess as sp
import sys
import tempfile
import time
import tomllib
from xml.etree import ElementTree
from datetime import datetime
import preferences as prefs
from nicerice import (CFG, DATA, DOTS, HOME, RICE, STATE, WALLS, atomic, choices,
                      current, directory, merge_setting, read, reduced_motion, render, session)

ROOT = Path(__file__).resolve().parent
BIN = HOME / ".local/bin/nicerice"
BACKUPS = STATE / "backups"
SESSION_COMMAND = "$HOME/.local/bin/nicerice session"


def build_dots():
    """Build the optional gtklock 5.0 renderer with the system GTK headers."""
    try:
        flags = sp.check_output(["pkg-config", "--cflags", "--libs", "gtk+-3.0"], text=True)
        with tempfile.TemporaryDirectory() as folder:
            target = Path(folder) / DOTS.name
            sp.run(["cc", "-O2", "-Wall", "-Wextra", "-fvisibility=hidden", "-fPIC",
                    "-shared", "-Wl,-z,relro,-z,now,-z,defs", "-o", target,
                    ROOT / "gtklock-dots.c", *shlex.split(flags), "-lm"], check=True)
            return target.read_bytes()
    except (OSError, sp.SubprocessError) as error:
        print(f"Пропускаю сборку точек gtklock ({error})", file=sys.stderr)
        return None


def icon_files(files, style):
    """Keep the Pango font, Quickshell map and tray SVGs on the same variant."""
    catalog = RICE / "icons.json"
    style = style or json.loads(read(catalog) or "{}").get("style", "solar")
    waybar = CFG / "waybar/config.jsonc"
    css = waybar.parent / "style.css"
    solar = json.loads(files[RICE / "solar.json"])
    tray = None
    if style == "sf":
        from assets.sf import build
        font, glyphs, tray = build(CFG)
        family = "NiceRice SF"
    elif style == "lucide":
        folder = ROOT / "assets/lucide"
        family = "NiceRice Lucide"
        glyphs = json.loads((folder / "glyphs.json").read_text())
        font = (folder / "NiceRiceLucide.ttf").read_bytes()
        tray = {p.stem: p.read_text() for p in folder.glob("*.svg")}
    elif style == "solar":
        family = "NiceRice Solar"
        glyphs = solar
        font = (ROOT / "assets/NiceRiceSolar.ttf").read_bytes()
    else:
        raise ValueError("Наборы значков: sf, solar, lucide")
    if glyphs.keys() != solar.keys():
        raise ValueError(f"Разные списки символов в {family} и Solar")
    filename = family.replace(" ", "") + ".ttf"
    files[css] = files[css].replace("NiceRice Solar", family)
    files[catalog] = json.dumps(dict(style=style, font=filename, glyphs=glyphs), indent=2) + "\n"
    bar = json.loads(re.sub(r"\{symbol:(\w+)\}", lambda m: glyphs[m[1]], files[waybar]))
    # No app-specific tray overrides on a new machine. Keep matching SVGs
    # available to local tray mappings if the user decides to add them.
    if tray is not None:
        for stem, svg in tray.items():
            files[waybar.parent / "icons" / (stem + ".svg")] = svg
    icons = bar["tray"]["icons"]
    for app, icon in icons.items():
        target = waybar.parent / icon
        if target not in files:
            raise ValueError(f"Нет значка для {app} в {target}")
        icons[app] = str(target)
    files[waybar] = json.dumps(bar, indent=2, ensure_ascii=False) + "\n"
    return {DATA / "fonts/nicerice" / filename: font}


def settings_files():
    # Keep the installed editor independent of the source checkout. It
    # reuses the same renderer, validators, templates and rollback code.
    inputs = [ROOT / f for f in ("nicerice.py", "install.py", "preferences.py", "settings.py",
                                  "assets/sf.py", "assets/NiceRiceSolar.ttf", "config/nicerice/solar.json",
                                  "config/gtklock/layout.ui")]
    for folder in ("assets/lucide", "config/waybar"):
        inputs.extend(p for p in (ROOT / folder).rglob("*") if p.is_file())
    files = {prefs.LIB / p.relative_to(ROOT): p.read_bytes() for p in inputs}
    for name in ("Theme", "Motion", "Glyph", "LabelText", "Pressable", "IconButton", "Hint"):
        files[CFG / f"quickshell/nicerice-settings/{name}.qml"] = (
            ROOT / f"config/quickshell/nicerice/{name}.qml").read_bytes()
    exe = str(BIN).replace("%", "%%")
    exe = re.sub(r'(["\x60$\\])', lambda m: "\\\\" + m[1], exe)
    files[DATA / "applications/nicerice-settings.desktop"] = f"""[Desktop Entry]
Type=Application
Name=NiceRice Settings
Name[ru]=Настройки NiceRice
Exec="{exe}" settings
Icon=preferences-system
Terminal=false
StartupWMClass=nicerice-settings
Categories=Settings;DesktopSettings;
Keywords=NiceRice;settings;displays;keyboard;shortcuts;appearance;настройки;мониторы;раскладки;сочетания;обои;
""".encode()
    return files


def panel_fonts():
    # Waybar can reread its CSS in place but Pango keeps the list of fonts
    # from process startup. Prepare the available variants before login.
    folder = DATA / "fonts/nicerice"
    fonts = {folder / "NiceRiceSolar.ttf": (ROOT / "assets/NiceRiceSolar.ttf").read_bytes(),
             folder / "NiceRiceLucide.ttf": (ROOT / "assets/lucide/NiceRiceLucide.ttf").read_bytes()}
    sf = folder / "NiceRiceSF.ttf"
    if not sf.exists() and os.environ.get("NICERICE_SF_FONT"):
        from assets.sf import build
        try:
            fonts[sf] = build(CFG)[0]
        except (OSError, ValueError):
            pass  # The local SF source and fonttools are optional.
    return fonts


def initial_theme(saved):
    templates = ROOT / "config/nicerice/templates"
    if choices():
        return render(current(), templates, saved)
    if directory() != WALLS:
        raise ValueError(f"Добавь обои в {directory()} или убери файл {RICE / 'wallpaper-dir'}")
    target = WALLS / "Dusk.png"
    with tempfile.TemporaryDirectory() as temp:
        source = Path(temp) / target.name
        sp.run(["rsvg-convert", "--output", source, ROOT / "assets/dusk.svg"], check=True, timeout=30)
        theme = render(target, templates, saved, source=source)
        theme[target] = source.read_bytes()
        return theme


def updates(style=None):
    files = {CFG / p.relative_to(ROOT / "config"): p.read_text()
             for p in (ROOT / "config").rglob("*") if p.is_file()}
    files[BIN] = (ROOT / "nicerice.py").read_text()
    saved = prefs.read_prefs()
    if style:
        saved = {k: v for k, v in saved.items() if k in ("bar", "appearance", "motion")}
    prefs.configure(files, saved)
    if reduced_motion(saved):
        wm = CFG / "umbriel/config.toml"
        files[wm] = merge_setting(files[wm], "animation", "enabled", "false")
        files[CFG / "waybar/style.css"] += """
#workspaces button { transition: background-color 120ms ease-out; }
"""
    icons = icon_files(files, style)
    if style:
        selected = {RICE / "icons.json", RICE / "solar.json",
                    CFG / "quickshell/nicerice/Theme.qml", CFG / "quickshell/nicerice/Glyph.qml"}
        return {**icons, **{p: s.encode() for p, s in files.items()
                            if p in selected or p.is_relative_to(CFG / "waybar")}}
    lock = CFG / "gtklock/config.ini"
    files[lock] = merge_setting(files[lock], "main", "layout", str(lock.parent / "layout.ui"))
    kitty = CFG / "kitty/kitty.conf"
    if not re.search(r"(?m)^include appearance\.conf$", read(kitty)):
        files[kitty] = (read(kitty).rstrip() + "\ninclude appearance.conf\n").lstrip("\n")
    btop = CFG / "btop/btop.conf"
    text = read(btop)
    for key, value in [("color_theme", '"nicerice"'), ("theme_background", "false")]:
        line = f"{key} = {value}"
        pattern = rf"(?m)^{key}\s*=.*$"
        text = re.sub(pattern, line, text) if re.search(pattern, text) else line + "\n" + text
    files[btop] = text
    for version in ("3.0", "4.0"):
        folder = CFG / f"gtk-{version}"
        css = folder / "gtk.css"
        rule = '@import "nicerice.css";'
        if rule not in read(css):
            files[css] = rule + "\n" + read(css)
        ini = folder / "settings.ini"
        text = read(ini)
        for key, value in [("gtk-font-name", "Adwaita Sans 10"), ("gtk-icon-theme-name", "breeze-dark")]:
            text = merge_setting(text, "Settings", key, value)
        if version == "3.0":
            text = merge_setting(text, "Settings", "gtk-application-prefer-dark-theme", "1")
        files[ini] = text
    qt = CFG / "qt6ct/qt6ct.conf"
    text = read(qt)
    for key, value in [("style", "Fusion"), ("custom_palette", "true"), ("icon_theme", "breeze-dark"),
                       ("color_scheme_path", str(qt.parent / "colors/nicerice.conf"))]:
        text = merge_setting(text, "Appearance", key, value)
    for key, family in [("general", "Adwaita Sans"), ("fixed", "Adwaita Mono")]:
        text = merge_setting(text, "Fonts", key, f'"{family},10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"')
    files[qt] = text
    encoded = {p: text.encode() for p, text in files.items()}
    encoded.update(panel_fonts())
    encoded.update(icons)
    encoded.update(settings_files())
    encoded.update(initial_theme(saved))
    dots = build_dots()
    if dots:
        encoded[DOTS] = dots
    return encoded


def validate_umbriel(path=None):
    args = ["umbriel", "config", "validate", "--json"]
    if path is not None:
        args.extend(["-c", path])
    result = sp.run(args, capture_output=True, text=True, timeout=5)
    report = json.loads(result.stdout or "{}")
    if result.returncode or not report.get("valid"):
        detail = " · ".join(d["message"] for d in report.get("diagnostics", []))
        raise ValueError("Umbriel отклонил изменения. " + (detail or result.stderr)[:480])
    return Path(report["path"])


def validate(files):
    with tempfile.TemporaryDirectory() as d:
        for path, data in files.items():
            if path.parent == CFG / "umbriel":
                (Path(d) / path.name).write_bytes(data)
            if path.suffix in {".json", ".jsonc"}:
                json.loads(data)
            if path.suffix in {".ui", ".svg"}:
                ElementTree.fromstring(data)
        if any(p.parent == CFG / "umbriel" for p in files):
            for name in ("local.toml", "keys.toml", "config.toml", "palette.toml", "clarity.glsl"):
                source = CFG / "umbriel" / name
                if source not in files and source.is_file():
                    shutil.copyfile(source, Path(d) / name)
            validate_umbriel(Path(d) / "config.toml")
    for path in files:
        if path.is_symlink() or (path.exists() and not path.is_file()):
            raise ValueError(f"Проверь путь {path}")
        if not path.resolve().is_relative_to(HOME.resolve()):
            raise ValueError(f"За пределами домашней папки: {path}")


def verify_install():
    # Check what a normal login would find, without forcing a config with -c.
    selected = validate_umbriel()
    print(f"Umbriel выбрал {selected}", flush=True)
    if selected.resolve() != prefs.WM.resolve():
        raise ValueError(f"Ожидался {prefs.WM}. Проверь пользователя и XDG_CONFIG_HOME. "
                         "Запусти bash install.sh --repair из своего терминала.")
    config = tomllib.loads(read(prefs.WM))
    if SESSION_COMMAND not in config.get("general", {}).get("autostart", []):
        raise ValueError("В выбранном конфиге нет автозапуска NiceRice. Запусти bash install.sh --repair.")
    if not BIN.is_file() or not os.access(BIN, os.X_OK):
        raise ValueError(f"Не удаётся запустить {BIN}. Проверь права и параметр noexec.")
    keys = tomllib.loads(read(prefs.KEYS)).get("keybinds", {})
    if not keys or "keys.toml" not in config.get("include", {}).get("files", []):
        raise ValueError("Не подключены сочетания клавиш NiceRice. Запусти bash install.sh --repair.")
    key = keys.get("Mod+T")
    action = key.get("action") if isinstance(key, dict) else key
    print("Win + T открывает Kitty" if action == "spawn kitty" else "Win + T переназначено в keys.toml")


def live_autostart():
    result = sp.run(["umbriel", "config", "get", "general.autostart", "--json"],
                    capture_output=True, text=True, timeout=4)
    if result.returncode:
        raise ValueError("Нет связи с Umbriel. Открой терминал в сеансе Umbriel под тем же пользователем.")
    return SESSION_COMMAND in json.loads(result.stdout).get("value", [])


def desktop_status():
    layers = json.loads(sp.check_output(["umbriel", "layers", "--json"], timeout=4))
    bar = any(layer.get("mapped") and layer.get("namespace") == "waybar" for layer in layers)
    background = sp.run(["awww", "query", "--json"], capture_output=True, timeout=4)
    screens = json.loads(background.stdout).get("", []) if not background.returncode else []
    image = str(current().resolve())
    wall = bool(screens) and all(s["displaying"].get("image") == image for s in screens)
    shell = sp.run(["qs", "-c", "nicerice", "ipc", "call", "icons", "style"],
                   capture_output=True, timeout=4)
    return {"Waybar": bar, "Обои": wall, "Quickshell": shell.returncode == 0}


def check_desktop(repair=False):
    if not os.environ.get("WAYLAND_DISPLAY"):
        print("Нет активного Wayland в этом терминале. Проверь сеанс из терминала Umbriel.")
        return
    active = live_autostart()
    if repair:
        # A config reload alone keeps watching the packaged config if the
        # compositor started before NiceRice was installed.
        sp.run(["umbriel", "config-replace", prefs.WM], check=True, timeout=8)
        active = live_autostart()
    if not active:
        raise ValueError("Запущенный Umbriel не загрузил автозапуск NiceRice. "
                         "Проверь local.toml и выполни bash install.sh --repair.")
    if repair:
        session(launch_apps=False)
    deadline = time.monotonic() + (6 if repair else 0)
    while True:
        status = desktop_status()
        if all(status.values()) or time.monotonic() >= deadline:
            break
        time.sleep(.25)
    for label, ok in status.items():
        print("[OK]" if ok else "[Ошибка]", label)
    if not all(status.values()):
        raise ValueError("Проверь службы командой systemctl --user status 'nicerice-*' --no-pager")


def digest(data):
    return hashlib.sha256(data).hexdigest()


def restore(folder):
    folder = folder.resolve(strict=True)
    if folder.parent != BACKUPS.resolve():
        raise ValueError(f"Выбери каталог снимка из {BACKUPS}")
    entries = json.loads((folder / "manifest.json").read_text())
    for item in reversed(entries):
        dest = Path(item["path"])
        if dest.is_symlink() or not dest.resolve().is_relative_to(HOME.resolve()):
            raise ValueError(dest)
        if dest.exists() and digest(dest.read_bytes()) != item["after"]:
            print("Пропускаю изменённый вручную файл:", dest)
            continue
        if item["mode"] is None:
            dest.unlink(missing_ok=True)
        else:
            atomic(dest, (folder / item["copy"]).read_bytes())
            dest.chmod(item["mode"])


def deploy(dry_run=False, style=None):
    if dry_run:
        return commit(updates(style), True)
    STATE.mkdir(parents=True, exist_ok=True)
    with (STATE / "theme.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if (STATE / "display-pending.json").exists():
            raise ValueError("Подтверди или отмени изменение мониторов в настройках")
        return commit(updates(style))


def commit(files, dry_run=False, before_write=None):
    validate(files)
    changes = {p: data for p, data in files.items() if not p.exists() or p.read_bytes() != data
               or (p == BIN and not p.stat().st_mode & stat.S_IXUSR)}
    if not changes:
        print("Уже актуально")
        return
    if dry_run:
        for p in changes:
            print(p)
        return
    folder = BACKUPS / datetime.now().strftime("%Y%m%d-%H%M%S-%f")
    folder.mkdir(mode=0o700, parents=True)
    manifest = []
    # Install resources before the configs that point to them.
    order = {CFG / "gtklock/config.ini": 1, CFG / "waybar/config.jsonc": 1,
             CFG / "umbriel/keys.toml": 1, CFG / "umbriel/config.toml": 2}
    paths = sorted(changes, key=lambda p: order.get(p, 0))
    for i, path in enumerate(paths):
        mode = None
        if path.exists():
            mode = stat.S_IMODE(path.stat().st_mode)
            shutil.copy2(path, folder / str(i))
        manifest.append(dict(path=str(path), mode=mode, copy=str(i), after=digest(changes[path])))
    (folder / "manifest.json").write_text(json.dumps(manifest, indent=2))
    print("Снимок:", folder)
    print("Для отката выполни bash install.sh --restore", shlex.quote(str(folder)))
    try:
        if before_write:
            before_write(folder)
        for path, item in zip(paths, manifest):
            atomic(path, changes[path])
            path.chmod(0o755 if path == BIN else item["mode"] or 0o600)
    except Exception:
        restore(folder)
        raise
    print(f"Обновлено файлов: {len(changes)}")
    return folder


def main():
    if os.getuid() == 0:
        sys.exit("Запускай от своего пользователя")
    match sys.argv[1:]:
        case ["restore", directory]:
            with (STATE / "theme.lock").open("a") as lock:
                fcntl.flock(lock, fcntl.LOCK_EX)
                if (STATE / "display-pending.json").exists():
                    raise ValueError("Подтверди или отмени изменение мониторов в настройках")
                restore(Path(directory))
        case ["--check"]:
            deploy(True)
        case ["--verify" | "--doctor" | "--activate" as mode]:
            verify_install()
            if mode != "--verify":
                check_desktop(repair=mode == "--activate")
        case ["--icons", "sf" | "solar" | "lucide" as style, *extra] if extra in ([], ["--check"]):
            deploy(bool(extra), style)
        case []:
            deploy()
        case _:
            sys.exit("./install.py [--check | --icons sf|solar|lucide [--check] | restore BACKUP]")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError, sp.SubprocessError) as error:
        sys.exit(f"NiceRice — {error}")
