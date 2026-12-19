"""One JSON request per invocation from the NiceRice Settings window."""
import contextlib
from ctypes import c_float
import fcntl
import hashlib
import io
import json
import os
from pathlib import Path
import re
import secrets
import subprocess as sp
import sys
import time
import tomllib
from urllib.parse import unquote, urlsplit

import install
import nicerice as nr
import preferences as pref
from preferences import require

ROOT = Path(__file__).resolve().parent
PROFILES = nr.STATE / "profiles"
PENDING = nr.STATE / "display-pending.json"
CONFIRM_SECONDS = 15
ICONS = nr.RICE / "icons.json"
STYLE = nr.CFG / "gtklock/style.css"
LAYOUT = nr.CFG / "gtklock/layout.ui"
WINDOW_GROUPS = {"displays", "keyboard", "windows", "motion"}


def encode(obj):
    return (json.dumps(obj, ensure_ascii=False, indent=2, allow_nan=False) + "\n").encode()


def run(args, timeout=5, **kwargs):
    result = sp.run(args, timeout=timeout, text=True, capture_output=True, **kwargs)
    if result.returncode:
        raise ValueError((result.stderr or result.stdout).strip()[:450] or f"Не удалось выполнить {args[0]}")
    return result.stdout


def revision():
    digest = hashlib.sha256()
    for path in (pref.PREFS, pref.WM, pref.KEYS, pref.BAR, pref.CSS, pref.LOCK, ICONS, nr.PALETTE):
        digest.update(nr.read(path).encode() + b"\0")
    return digest.hexdigest()


def monitors():
    screens = {}
    outputs = []
    saved = {o["name"]: o for o in pref.read_prefs().get("displays", [])}
    for out in json.loads(run(["umbriel", "outputs", "--json"])):
        if not out["enabled"]:
            continue
        name = out["name"]
        make = (out.get("make") or "").split(" ")[0]
        model = out.get("model") or ""
        if model.casefold().startswith(make.casefold()):
            model = model[len(make):].strip()
        label = " ".join(filter(None, (make, model))) if make != "headless" else ""
        modes = []
        current = None
        for mode in out["modes"]:
            item = dict(width=mode["width"], height=mode["height"], hz=mode["refresh_mhz"])
            if item not in modes:
                modes.append(item)
            if mode.get("current"):
                current = item
        size = dict(out["logical_size"])
        if out["transform"].endswith(("90", "270")):
            size["height"], size["width"] = size["width"], size["height"]
        if not current:
            current = dict(width=round(size["width"] * out["scale"]),
                           height=round(size["height"] * out["scale"]), hz=0)
            modes.insert(0, current)
        screens[name] = dict(label=label or name, modes=modes, focused=out["focused"])
        previous = saved.get(name, {})
        # Toggling sharpness alone should not turn a saved 0.8 into 0.800000011920929.
        scale = previous.get("scale", out["scale"])
        if c_float(scale).value != out["scale"]:
            scale = out["scale"]
        outputs.append(dict(name=name, **current, **out["position"], scale=scale,
                            transform=out["transform"], sharpen=previous.get("sharpen", False)))
    # Keep monitor numbers stable when two physical screens trade places.
    return screens, sorted(outputs, key=lambda o: o["name"])


def keyboard():
    cfg = tomllib.loads(nr.read(pref.WM)).get("input", {}).get("keyboard", {})
    system = {}
    if not cfg.get("layout"):
        try:
            output = run(["localectl", "status"], timeout=2, env={**os.environ, "LC_ALL": "C"})
            system = {k.lower(): v for k, v in re.findall(r"X11 (\w+):[ \t]*(.+)", output)}
        except (ValueError, OSError, sp.SubprocessError):
            pass
    ids = (cfg.get("layout") or system.get("layout") or "us").split(",")
    variants = cfg.get("variant", system.get("variant", "")).split(",") + [""] * len(ids)
    options = list(filter(None, cfg.get("options", system.get("options", "")).split(",")))
    layouts = [dict(id=key, variant=variants[i]) for i, key in enumerate(ids)]
    return dict(layouts=layouts, track=cfg.get("track_layout", "global"),
                switch=next((x for x in options if x.startswith("grp:")), ""),
                extra=[x for x in options if not x.startswith("grp:")])


def visual(saved):
    values = {k: {**pref.DEFAULTS[k], **saved.get(k, {})} for k in pref.VISUAL}
    values["appearance"].update(icons=json.loads(nr.read(ICONS))["style"], wallpaper=nr.current().name)
    return values


def snapshot(catalog=False):
    saved = pref.read_prefs()
    screens, outputs = monitors()
    values = dict(visual(saved), displays=outputs, keys=pref.key_rows(nr.read(pref.KEYS)),
                  keyboard=keyboard(), startup=saved.get("startup", []))
    data = dict(values=values, screens=screens, revision=revision(), pending=pending(),
                profiles=profile_list(), folder=str(nr.directory()), forceReduce=nr.reduced_motion({}),
                wallpapers=[dict(name=p.name, url=p.as_uri()) for p in nr.choices()])
    if catalog:
        data["catalog"], data["switches"] = pref.xkb_catalog()
    return data


def startup(items):
    require(isinstance(items, list) and len(items) <= 256, "Проверь список автозапуска")
    result = []
    known = set()
    for row in items:
        identifier = pref.string(row["id"]).removesuffix(".desktop")
        require(identifier and "/" not in identifier and identifier not in known, "Проверь имя приложения или повтор")
        require(type(row["enabled"]) is bool, "Проверь автозапуск")
        known.add(identifier)
        result.append(dict(id=identifier, name=pref.string(row["name"]), enabled=row["enabled"]))
    return result


def build_bar(saved, style):
    files = {nr.CFG / p.relative_to(ROOT / "config"): p.read_text()
             for p in (ROOT / "config/waybar").rglob("*") if p.is_file()}
    files[nr.RICE / "solar.json"] = (ROOT / "config/nicerice/solar.json").read_text()
    pref.configure(files, saved)
    if nr.reduced_motion(saved):
        files[pref.CSS] += "\n#workspaces button { transition: background-color 120ms ease-out; }\n"
    fonts = install.icon_files(files, style)
    return {**fonts, **{p: v.encode() for p, v in files.items()}}


def prepare(changes):
    saved = pref.read_prefs()
    saved.update(changes)
    files = {}
    groups = changes.keys()
    for key in groups & set(pref.VISUAL):
        pref.validate_visual(key, changes[key])
    if "startup" in changes:
        saved["startup"] = startup(changes["startup"])
    if "displays" in changes:
        pref.validate_outputs(changes["displays"], monitors()[0])
        # Retain saved positions of currently unplugged displays.
        attached = {o["name"] for o in changes["displays"]}
        saved["displays"] = changes["displays"] + [
            o for o in pref.read_prefs().get("displays", []) if o["name"] not in attached]
    if "keyboard" in changes:
        xkb = pref.keyboard_values(changes["keyboard"])
        run(["xkbcli", "compile-keymap", "--test", "--layout", xkb["layout"],
             "--variant", xkb["variant"], "--options", xkb["options"]])
    if "keys" in changes:
        files[pref.KEYS] = pref.key_text(changes["keys"]).encode()
    if groups & WINDOW_GROUPS:
        text = pref.window_config(nr.read(pref.WM), changes)
        if "motion" in changes and nr.reduced_motion(saved):
            text = nr.merge_setting(text, "animation", "enabled", "false")
        files[pref.WM] = text.encode()
    if "lock" in changes:
        files[pref.LOCK] = pref.lock_config(nr.read(pref.LOCK), changes).encode()
        files[LAYOUT] = pref.lock_layout((ROOT / "config/gtklock/layout.ui").read_text(), changes).encode()
    if groups & {"bar", "appearance", "motion"}:
        style = changes.get("appearance", {}).get("icons")
        files.update(build_bar(saved, style))
    current = nr.current()
    next_wall = current
    if groups & {"appearance", "lock"}:
        paths = {p.name: p for p in nr.choices()}
        for name in ("appearance", "lock"):
            wall = changes.get(name, {}).get("wallpaper")
            if wall:
                require(wall in paths, f"Добавь «{wall}» в папку обоев или выбери другой фон")
                if name == "appearance":
                    next_wall = paths[wall]
        rendered = nr.render(next_wall, saved=saved)
        if "appearance" in changes:
            files.update(rendered)
        else:
            for path in (nr.PALETTE, STYLE, nr.DATA / "nicerice/lock.jpg"):
                files[path] = rendered[path]
    elif "motion" in changes:
        palette = json.loads(nr.read(nr.PALETTE))
        palette.update(reduceMotion=nr.reduced_motion(saved), speed=changes["motion"]["speed"])
        files[nr.PALETTE] = (json.dumps(palette, indent=2) + "\n").encode()
    files[pref.PREFS] = encode(saved)
    return files, current, next_wall


def refresh(wm, bar):
    if wm:
        run(["umbriel", "msg", "config-reload"])
    if bar:
        run([*nr.SYSTEMCTL, "reload", "nicerice-waybar.service"], timeout=8)


def center_confirmation():
    # Umbriel 1.1 preserves a floating window's absolute coordinates when its
    # output moves. Keep the confirmation reachable without moving other apps.
    for window in json.loads(run(["umbriel", "windows", "--json"])):
        if window.get("app_id") == "nicerice-settings" and window.get("floating"):
            run(["umbriel", "msg", "window-move-to", "center", "0", "0", "--window", window["id"]])


def apply(changes, expected_revision):
    require(changes and changes.keys() <= (WINDOW_GROUPS | set(pref.VISUAL) | {"startup", "keys"}),
            "Неизвестный раздел")
    files, old, new = prepare(changes)
    wm = bool({pref.KEYS, pref.WM, nr.CFG / "umbriel/palette.toml"} & files.keys())
    bar = any(p in files and files[p] != p.read_bytes() for p in (pref.BAR, ICONS))
    require(revision() == expected_revision, "Настройки изменились в другом месте. Обнови данные и повтори.")
    folder = None
    displays = changes.get("displays")
    try:
        folder = install.commit(files, before_write=start_countdown if displays else None)
        if folder:
            refresh(wm, bar)
            if displays:
                center_confirmation()
            if old != new:
                nr.wallpaper(new)
    except Exception:
        if folder:
            install.restore(folder)
            with contextlib.suppress(ValueError, OSError, sp.SubprocessError):
                refresh(wm, bar)
            if old != new:
                nr.wallpaper(old, instant=True)
        if displays:
            PENDING.unlink(missing_ok=True)
        raise


def pending():
    return json.loads(nr.read(PENDING) or "null")


def start_countdown(folder):
    # Arm the external rollback before writing even the first setting.
    token = secrets.token_hex(16)
    nr.atomic(PENDING, encode(dict(token=token, snapshot=folder.name, previous=monitors()[1],
                                   expires=time.time() + CONFIRM_SECONDS)))
    sp.Popen([sys.executable, "-B", str(Path(__file__).resolve()), "watch", token], start_new_session=True,
             stdin=sp.DEVNULL, stdout=sp.DEVNULL, stderr=sp.DEVNULL, close_fds=True)


def rollback(info):
    folder = install.BACKUPS / info["snapshot"]
    install.restore(folder)
    PENDING.unlink(missing_ok=True)
    refresh(True, False)
    restore_geometry(folder, info["previous"])
    center_confirmation()


def restore_geometry(folder, previous):
    # Umbriel retains a live rotation when the original file omitted transform.
    # Explicitly restore the former mode, then put the user's exact file back.
    connected, active = monitors()
    if active == previous or set(connected) != {o["name"] for o in previous}:
        return
    records = json.loads((folder / "manifest.json").read_text())
    entry = next((r for r in records if r["path"] == str(pref.WM)), None)
    if not entry or entry["mode"] is None:
        return
    original = (folder / entry["copy"]).read_bytes()
    if original != pref.WM.read_bytes():
        return
    temporary = pref.window_config(original.decode(), {"displays": previous}).encode()
    install.validate({pref.WM: temporary})
    try:
        nr.atomic(pref.WM, temporary)
        refresh(True, False)
    finally:
        if pref.WM.read_bytes() == temporary:
            nr.atomic(pref.WM, original)
            refresh(True, False)


@contextlib.contextmanager
def locked():
    nr.STATE.mkdir(parents=True, exist_ok=True)
    with (nr.STATE / "theme.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        yield


def watch(token):
    task = pending()
    if task and task["token"] == token:
        time.sleep(max(0, min(CONFIRM_SECONDS, task["expires"] - time.time())))
        if pending() != task:
            return
        with locked():
            if pending() == task:
                rollback(task)


def profile_path(name):
    name = pref.string(name, 64).strip()
    require(not name.startswith(".") and not re.search(r'[/\\]', name), "Выбери другое имя профиля")
    return PROFILES / (name + ".json")


def profile_list():
    return sorted((p.stem for p in PROFILES.glob("*.json") if p.is_file() and not p.is_symlink()), key=str.casefold)


def file_path(url):
    parsed = urlsplit(url)
    require(parsed.scheme == "file" and not parsed.netloc, "Выбери локальный файл")
    path = Path(unquote(parsed.path))
    require(path.is_absolute() and not path.is_symlink(), "Выбери обычный файл")
    return path


def read_profile(path):
    require(not path.is_symlink() and path.is_file() and path.stat().st_size <= 65536, "Проверь файл профиля")
    data = json.loads(path.read_text())
    require(set(data) == {"version", "name", "visual"} and data["version"] == 1
            and set(data["visual"]) == set(pref.VISUAL), "Нужен профиль оформления NiceRice")
    profile_path(data["name"])
    for k, v in data["visual"].items():
        pref.validate_visual(k, v)
    return data


def write_profile(path, profile):
    # Exclusive creation also protects files chosen in the export dialog.
    try:
        with path.open("xb") as f:
            os.fchmod(f.fileno(), 0o600)
            f.write(encode(profile))
    except FileExistsError:
        raise ValueError(f"«{path.stem}» уже существует. Выбери другое имя.") from None


def profile(request):
    op = request["op"]
    PROFILES.mkdir(mode=0o700, parents=True, exist_ok=True)
    if op == "profile-import":
        data = read_profile(file_path(request["url"]))
        write_profile(profile_path(data["name"]), data)
        return
    path = profile_path(request["name"])
    if op == "profile-save":
        values = visual(pref.read_prefs())
        # Never change someone else's lock policy on importing a theme.
        values["lock"]["timeout"] = 0
        write_profile(path, dict(name=path.stem, version=1, visual=values))
    elif op == "profile-delete":
        require(not path.is_symlink(), "Проверь файл профиля")
        path.unlink()
    elif op == "profile-export":
        target = file_path(request["url"])
        if target.suffix.lower() != ".json":
            target = target.with_name(target.name + ".json")
        write_profile(target, read_profile(path))
    elif op == "profile-apply":
        values = read_profile(path)["visual"]
        values["lock"]["timeout"] = pref.read_prefs().get("lock", {}).get("timeout", 0)
        # Keep the current wallpaper if the theme came from a different PC.
        available = {p.name for p in nr.choices()}
        for key in ("appearance", "lock"):
            if values[key]["wallpaper"] not in available:
                values[key]["wallpaper"] = ""
        apply(values, request["revision"])
    else:
        raise ValueError("Неизвестная команда профиля")


def handle(request):
    op = request["op"]
    task = pending()
    if task and (time.time() >= task["expires"] or task["expires"] > time.time() + CONFIRM_SECONDS + 1):
        rollback(task)
        task = None
    if op == "read":
        return snapshot(catalog=True)
    if op in ("confirm", "undo"):
        if task:
            require(task["token"] == request["token"], "Схема уже изменилась")
            if op == "confirm":
                PENDING.unlink()
            else:
                rollback(task)
        elif op == "confirm":
            raise ValueError("Время истекло. Возвращена предыдущая схема.")
    else:
        require(not task, "Сначала подтверди или отмени изменение экранов")
        if op == "apply":
            apply({request["group"]: request["value"]}, request["revision"])
        elif op.startswith("profile-"):
            profile(request)
        else:
            raise ValueError("Неизвестная команда")
    return snapshot()


def main():
    if len(sys.argv) == 3 and sys.argv[1] == "watch":
        watch(sys.argv[2])
        return
    try:
        request = json.loads(sys.stdin.readline(1024 * 1024))
        with locked(), contextlib.redirect_stdout(io.StringIO()):
            result = dict(ok=True, data=handle(request))
    except (OSError, ValueError, RuntimeError, TypeError, KeyError, AttributeError, sp.SubprocessError) as error:
        result = dict(ok=False, error=str(error)[:500])
    print(json.dumps(result, ensure_ascii=False, allow_nan=False))


if __name__ == "__main__":
    main()
