#!/usr/bin/python3
"""NiceRice session commands. All generated files live in the user's XDG tree."""
import fcntl
import io
import json
import os
import re
from pathlib import Path
import shutil
import subprocess as sp
import sys
import tempfile
from string import Template
import time
import zipfile

def xdg_dir(name, fallback):
    # Path("") is the working directory. A TTY can export empty XDG variables.
    path = Path(os.environ.get(name, ""))
    return path if path.is_absolute() else HOME / fallback


HOME = Path.home()
CFG = xdg_dir("XDG_CONFIG_HOME", ".config")
DATA = xdg_dir("XDG_DATA_HOME", ".local/share")
RICE = CFG / "nicerice"
WALLS = DATA / "nicerice/wallpapers"
DOTS = HOME / ".local/lib/nicerice/gtklock-dots.so"
PALETTE = RICE / "palette.json"
STATE = xdg_dir("XDG_STATE_HOME", ".local/state") / "nicerice"
SYSTEMCTL = ["systemctl", "--user"]


def read(path):
    return path.read_text() if path.exists() else ""


def preferences():
    # This file also runs standalone as ~/.local/bin/nicerice. A broken
    # preference must never stop the lock shortcut from starting gtklock.
    try:
        value = json.loads(read(RICE / "settings.json") or "{}")
        return value if isinstance(value, dict) else {}
    except (OSError, ValueError):
        return {}


def reduced_motion(saved=None):
    motion = (preferences() if saved is None else saved).get("motion")
    return (os.getenv("NICERICE_REDUCE_MOTION") == "1" or (RICE / "reduce-motion").exists()
            or isinstance(motion, dict) and motion.get("reduce") is True)


def lock_options():
    """Always allow locking even if the optional module can't be used."""
    try:
        if reduced_motion() or DOTS.is_symlink() or not DOTS.is_file():
            return []
        info = DOTS.stat()
        if info.st_uid != os.getuid() or info.st_mode & 0o022:
            return []
        version = sp.check_output(["gtklock", "-v"], timeout=1, text=True)
        if version.strip().startswith("gtklock v5.0."):
            return ["-m", str(DOTS)]
    except (OSError, sp.SubprocessError):
        pass
    return []


def atomic(path, content):
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.is_symlink():
        raise ValueError(f"Символьная ссылка требует ручной проверки: {path}")
    if path.is_file() and path.read_bytes() == content:
        return
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as f:
        f.write(content)
    temp = Path(f.name)
    try:
        if path.exists():
            shutil.copymode(path, temp)
        temp.replace(path)
    finally:
        temp.unlink(missing_ok=True)


def directory():
    override = read(RICE / "wallpaper-dir").strip()
    if override:
        return Path(override).expanduser().resolve()
    return WALLS


def choices():
    folder = directory()
    if not folder.is_dir():
        return []
    return sorted(p for p in folder.iterdir()
                  if p.is_file() and p.suffix.lower() in {".jpg", ".jpeg", ".png", ".webp"})


def current():
    path = Path(json.loads(read(PALETTE) or "{}").get("path", ""))
    if path.is_file():
        return path
    default = directory() / "wallpaper.jpg"
    if default.is_file():
        return default
    paths = choices()
    if not paths:
        raise ValueError(f"Нет обоев в {directory()}")
    return paths[0]


def merge_setting(text, section, key, value):
    """Replace just one INI key. Keep comments, duplicate values in other sections, etc."""
    match = re.search(r"(?m)^\[" + re.escape(section) + r"\][ \t]*$", text)
    if not match:
        return text + f"\n[{section}]\n{key}={value}\n"
    stop = re.search(r"(?m)^\[", text[match.end():])
    end = match.end() + stop.start() if stop else len(text)
    block = text[match.end():end]
    pattern = r"(?m)^" + re.escape(key) + r"[ \t]*=.*$"
    line = f"{key}={value}"
    block = re.sub(pattern, lambda _: line, block) if re.search(pattern, block) else block.rstrip() + "\n" + line + "\n"
    return text[:match.end()] + block + text[end:]


def kde_palette(c, text=""):
    # KDE apps can build their own palette, independent of the Qt platform plugin.
    for group, bg in dict(Window="surface_container_low", View="background",
                          Button="surface_container_high", Selection="primary",
                          Tooltip="surface_container_high", Header="surface_container",
                          Complementary="surface_container_low").items():
        fg = "on_primary" if group == "Selection" else "on_surface"
        roles = dict(BackgroundNormal=bg,
                     BackgroundAlternate="surface_container" if group != "Selection" else bg,
                     DecorationFocus="primary", DecorationHover="secondary",
                     ForegroundNormal=fg, ForegroundInactive="outline",
                     ForegroundLink="primary", ForegroundVisited="tertiary",
                     ForegroundActive="primary", ForegroundNegative="error")
        for key, role in roles.items():
            value = c[role]
            rgb = ",".join(str(int(value[i:i+2],16)) for i in [1,3,5])
            text = merge_setting(text, f"Colors:{group}", key, rgb)
    return text


def qt_palette(c):
    def group(disabled=False):
        fg = "outline" if disabled else "on_surface"
        roles = [fg, "surface_container_high", "outline", "outline_variant",
                 "surface_container_lowest", "surface_container_highest", fg, "error", fg,
                 "background", "surface_container_low", "shadow", "primary",
                 "on_primary", "primary", "tertiary", "surface_container", "on_surface",
                 "surface_container_high", "on_surface", "outline", "primary"]
        return ", ".join("#ff" + c[role][1:] for role in roles)
    return ("[ColorScheme]\nactive_colors=" + group() + "\ndisabled_colors=" +
            group(True) + "\ninactive_colors=" + group() + "\n")


def btop_palette(c):
    keys = dict(main_bg="background", main_fg="on_surface", title="on_surface",
                hi_fg="primary", selected_bg="primary_container",
                selected_fg="on_primary_container", inactive_fg="outline",
                proc_misc="tertiary", div_line="outline_variant")
    for box in ["cpu", "mem", "net", "proc"]:
        keys[box + "_box"] = "secondary"
    for role in ["temp", "cpu", "free", "cached", "available", "used", "download",
                 "upload"]:
        for suffix, color in zip(["start", "mid", "end"], ["secondary", "primary", "tertiary"]):
            keys[f"{role}_{suffix}"] = "error" if role == "temp" and suffix == "end" else color
    return "".join(f'theme[{k}]="{c[v]}"\n' for k, v in keys.items())


def render(path, templates=None, saved=None, *, source=None):
    if templates is None:
        templates = RICE / "templates"
    if saved is None:
        saved = preferences()
    appearance = saved.get("appearance", {})
    lock = saved.get("lock", {})
    path = path.absolute()
    # First install renders from a private temporary file before committing
    # the wallpaper together with the rest of the validated configuration.
    source = source or path
    # Matugen v4 JSON only. No user-supplied template hooks run.
    data = json.loads(sp.check_output([
        "matugen", "--dry-run", "--source-color-index", "0", "--mode", "dark",
        "--type", "scheme-" + appearance.get("scheme", "tonal-spot"), "--json", "hex", "image", source
    ], timeout=30))
    c = {key: value["dark"]["color"] for key, value in data["colors"].items()}
    accent = appearance.get("accent", "")
    if re.fullmatch(r"#[a-fA-F0-9]{6}", accent):
        c["primary"] = accent
        def linear(i):
            v = int(accent[i:i + 2], 16) / 255
            return v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4
        lightness = sum(linear(i) * k for i, k in zip((1, 3, 5), (.2126, .7152, .0722)))
        c["on_primary"] = "#000000" if lightness > .179 else "#ffffff"
    output = {
        "umbriel/palette.toml": "palette.toml",
        "waybar/palette.css": "palette.css",
        "kitty/palette.conf": "kitty.conf",
        "nicerice/cava.conf": "cava.conf",
        "gtklock/style.css": "lock.css",
        "gtk-3.0/nicerice.css": "gtk3.css",
        "gtk-4.0/nicerice.css": "gtk4.css",
    }
    backdrop = DATA / "nicerice/lock.jpg"
    files = {CFG / dst: Template((templates / src).read_text()).substitute(c, wall=backdrop.as_uri())
             for dst, src in output.items()}
    style = CFG / "gtklock/style.css"
    size = lock.get("size", 154)
    files[style] = files[style].replace("154px", f"{size}px").replace("-54px", f"-{round(size * .35)}px")
    font = appearance.get("font")
    if font in ("Onest", "Adwaita Sans", "SF Pro Rounded", "Sans Serif"):
        files[style] = files[style].replace('"Onest"', f'"{font}"')
    background = source
    if lock.get("wallpaper"):
        background = next((p for p in choices() if p.name == lock["wallpaper"]), source)
    blur = lock.get("blur", 4.5)
    # Prepare a private, downsampled blur for gtklock once per palette.
    # Do not decode or filter a full-size image during the lock handoff.
    files[backdrop] = sp.check_output([
        "magick", "-limit", "thread", "3", str(background) + "[0]", "-auto-orient",
        "-resize", "960x540^", "-gravity", "center", "-extent", "960x540",
        *(["-blur", f"0x{blur}"] if blur else []), "-strip", "-quality", "92", "jpg:-"
    ], timeout=30)
    files[DATA / "color-schemes/NiceRice.colors"] = merge_setting(kde_palette(c), "General", "Name", "NiceRice")
    files[CFG / "qt6ct/colors/nicerice.conf"] = qt_palette(c)
    files[CFG / "btop/themes/nicerice.theme"] = btop_palette(c)
    telegram = Template((templates / "telegram.palette").read_text()).substitute(c)
    archive = io.BytesIO()
    with zipfile.ZipFile(archive, "w") as theme:
        theme.writestr(zipfile.ZipInfo("colors.tdesktop-theme"), telegram)
    files[RICE / "NiceRice.tdesktop-theme"] = archive.getvalue()
    files[PALETTE] = json.dumps(dict(colors=c, path=str(path), url=path.as_uri(), font=font or "",
                                    speed=saved.get("motion", {}).get("speed", 100),
                                    autoLock=lock.get("timeout", 0) * 60,
                                    reduceMotion=reduced_motion(saved)), indent=2) + "\n"
    return {p: text.encode() if isinstance(text, str) else text for p, text in files.items()}


def wallpaper(path, instant=False, *, origin=(.5, .5), replay=False):
    x, y = origin
    if not (0 <= x <= 1 and 0 <= y <= 1):
        raise ValueError("Координаты перехода должны быть между 0 и 1")
    for _ in range(50):
        if sp.run(["awww", "query"], capture_output=True).returncode == 0:
            break
        time.sleep(0.1)
    else:
        raise RuntimeError("awww-daemon не запущен")

    def show(image, transition, *args):
        sp.run(["awww", "img", str(image.resolve()), "--resize", "crop",
                "--transition-fps", "60", "--transition-type", transition, *args],
               check=True, timeout=20)

    if instant:
        show(path, "none")
    elif reduced_motion():
        show(path, "fade", "--transition-duration", "0.12")
    else:
        blur = DATA / "nicerice/lock.jpg"
        if replay and blur.is_file():
            show(blur, "fade", "--transition-duration", "0.22",
                 "--transition-bezier", "0.23,1,0.32,1")
            # awww returns after dispatch. Let the blur settle before the reveal.
            time.sleep(.18)
        # Fractional coordinates scale independently on each output. awww uses
        # a bottom-left origin, Qt uses a top-left origin.
        show(path, "grow", "--transition-pos", f"{x:.5f},{1-y:.5f}",
             "--transition-duration", "1.05", "--transition-step", "20",
             "--transition-bezier", "0.77,0,0.175,1")


def sync_outputs(names):
    """Wait for awww to see the new screens. Leave matching outputs alone."""
    for _ in range(20):
        state = sp.run(["awww", "query", "--json"], capture_output=True, timeout=3)
        if not state.returncode:
            outputs = {o["name"]: o["displaying"] for o in json.loads(state.stdout)[""]}
            if set(names) <= outputs.keys():
                break
        time.sleep(.1)
    else:
        return
    with (STATE / "theme.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        image = str(current().resolve())
        changed = [name for name in names if outputs[name].get("image") != image]
        if changed:
            sp.run(["awww", "img", image, "--outputs", ",".join(changed),
                    "--resize", "crop", "--transition-type", "none"], check=True, timeout=20)


def refresh():
    # Waybar and Umbriel watch their includes. GTK/Qt clients may cache palettes.
    qt = CFG / "qt6ct/qt6ct.conf"
    if qt.exists():
        qt.touch()


def apply(path, origin=(.5, .5)):
    if path not in choices():
        raise ValueError("Выбери файл в папке обоев")
    files = render(path)
    old = current()
    before = {p: p.read_bytes() if p.exists() else None for p in files}
    changed = {p: data for p, data in files.items() if before[p] != data}
    written = []
    try:
        wallpaper(path, origin=origin, replay=path == old)
        for dest, data in changed.items():
            atomic(dest, data)
            written.append(dest)
    except Exception:
        for dest in reversed(written):
            data = before[dest]
            if not dest.is_symlink():
                if data is None:
                    dest.unlink(missing_ok=True)
                else:
                    atomic(dest, data)
        wallpaper(old, instant=True)
        raise
    return bool(changed)


def session(*, launch_apps=True):
    units = ["nicerice-shell.service", "nicerice-lock.service", "nicerice-waybar.service"]
    if sp.run(["awww", "query"], capture_output=True).returncode:
        units.append("nicerice-wallpaper.service")
    # A failed panel or lock unit must not prevent a working daemon from
    # painting the wallpaper. Preserve the service failure for diagnostics.
    started = sp.run([*SYSTEMCTL, "start", *units], timeout=30)
    wallpaper(current(), True)
    started.check_returncode()
    if not launch_apps:
        return
    for item in preferences().get("startup", []):
        if not item.get("enabled"):
            continue
        try:
            from gi.repository import GioUnix
            app = GioUnix.DesktopAppInfo.new(item["id"].removesuffix(".desktop") + ".desktop")
            if app and not app.get_is_hidden():
                sp.Popen(["systemd-run", "--user", "--scope", "--quiet", "--collect",
                          "--expand-environment=no", "--", "gio", "launch", app.get_filename()],
                         start_new_session=True)
        except (ImportError, OSError, TypeError, KeyError) as error:
            print(f"Автозапуск: {error}", file=sys.stderr)


def settings():
    windows = json.loads(sp.check_output(["umbriel", "windows", "--json"], timeout=3))
    for w in windows:
        if w["app_id"] == "nicerice-settings":
            sp.run(["umbriel", "msg", "window-focus", w["id"]], check=True)
            return
    os.execlp("qs", "qs", "-n", "-c", "nicerice-settings")


def show(panel):
    output = os.getenv("WAYBAR_OUTPUT_NAME")
    if not output:
        spaces = json.loads(sp.check_output(["umbriel", "workspaces", "--json"]))
        output = next((w["output"] for w in spaces if w["focused"]), "auto")
    sp.run(["qs", "-c", "nicerice", "ipc", "call", "shell", "toggle", panel, output], check=True)


def shot(all_outputs):
    cmd = ["grim"]
    if not all_outputs:
        region = sp.run(["slurp"], capture_output=True, text=True)
        if region.returncode or not region.stdout.strip():
            return
        cmd += ["-g", region.stdout.strip()]
    png = sp.check_output(cmd + ["-"])
    sp.run(["wl-copy", "--type", "image/png"], input=png, check=True)
    sp.run(["notify-send", "-t", "1800", "Снимок в буфере обмена"])


def main(args):
    match args:
        case ["browser"]:
            from gi.repository import Gio
            browser = Gio.AppInfo.get_default_for_uri_scheme("https")
            if browser:
                browser.launch([], None)
            else:
                sp.run(["notify-send", "NiceRice", "Выбери браузер по умолчанию в системе."], check=True)
        case ["visualizer"]:
            os.execlp("kitty", "kitty", "--class", "nicerice-audio", "--title", "Cava",
                      "-o", "font_size=11.0", "cava", "-p", str(RICE / "cava.conf"))
        case ["settings"]:
            settings()
        case ["show", panel]:
            show(panel)
        case ["list"]:
            print(json.dumps([dict(path=str(p), url=p.as_uri(), name=p.stem) for p in choices()]))
        case ["directory"]:
            print(directory())
        case ["wallpaper", path, *coords] if len(coords) in (0, 2):
            origin = tuple(map(float, coords)) if coords else (.5, .5)
            STATE.mkdir(parents=True, exist_ok=True)
            with (STATE / "theme.lock").open("w") as lock:
                fcntl.flock(lock, fcntl.LOCK_EX)
                changed = apply(Path(path).expanduser().absolute(), origin)
                print("applied", flush=True)
                if changed:
                    refresh()
        case ["session"]:
            session()
        case ["sync-outputs", first, *rest]:
            sync_outputs([first, *rest])
        case ["lock"]:
            os.execlp("gtklock", "gtklock", "-d", *lock_options())
        case ["shot"] | ["shot", "all"]:
            shot(len(args) == 2)
        case _:
            sys.exit("nicerice show search|controls|calendar|music|network|bluetooth|wallpapers\n"
                     "nicerice settings | list | directory | wallpaper FILE [X Y] | lock | shot [all] | session | browser | visualizer")


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except (OSError, ValueError, RuntimeError, sp.SubprocessError) as error:
        print(error, file=sys.stderr)
        sys.exit(1)
