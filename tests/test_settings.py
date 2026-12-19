"""Exercise the installed settings helper with a private XDG tree and no live IPC."""
import json
import os
from pathlib import Path
import shutil
import subprocess as sp
import tempfile
import tomllib
import unittest
from unittest.mock import patch

import install
import nicerice
import preferences as pref


class Editor(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        home = self.home = Path(tmp.name)
        cfg = self.cfg = home / ".config"
        self.lib = home / ".local/lib/nicerice"
        self.files = cfg / "nicerice"
        self.values = self.files / "settings.json"
        self.state = home / ".local/state/nicerice"
        self.wm = cfg / "umbriel/config.toml"
        self.bin = home / ".local/bin"
        self.log = home / "activity"
        self.env = dict(HOME=str(home), XDG_CONFIG_HOME=str(cfg), XDG_STATE_HOME=str(home / ".local/state"),
                        XDG_DATA_HOME=str(home / ".local/share"), XDG_CACHE_HOME=str(home / ".cache"),
                        XDG_RUNTIME_DIR=str(home / "run"), LANG="C.UTF-8", PATH=f"{self.bin}:/usr/bin")
        for path in (self.files, self.bin, home / "images", home / "run"):
            path.mkdir(mode=0o700, parents=True)
        (self.files / "wallpaper-dir").write_text(str(home / "images"))
        for color, name in [("#1250ac", "wallpaper.jpg"), ("#ac5012", "Песок 1.png")]:
            sp.run(["magick", "-size", "24x24", "xc:" + color, home / "images" / name], check=True)
        screens = [dict(name=name, make=make, model="Screen", enabled=True, focused=(i == 0),
                        modes=[dict(width=1920, height=1080, refresh_mhz=60000, current=True)],
                        position=dict(x=i * 1920, y=0), logical_size=dict(width=1920, height=1080),
                        scale=1, transform="normal")
                   for i, (name, make) in enumerate([("TEST-1", "Left"), ("TEST-2", "Right")])]
        (home / "screens").write_text(json.dumps(screens))
        (home / "windows").write_text("[]")
        self.stub("umbriel", """
case "$*" in
   "outputs --json") cat "$HOME/screens";;
   "windows --json") cat "$HOME/windows";;
   "msg config-reload") echo reload >> "$HOME/activity"; test ! -f "$HOME/fail";;
   "msg window-focus "*|"msg window-move-to "*) echo "$*" >> "$HOME/activity";;
   "config validate "*) exec /usr/bin/umbriel "$@";;
   *) exit 99;;
esac
""")
        self.stub("localectl", 'echo "X11 Layout: us,de"; echo "X11 Options: grp:win_space_toggle"')
        self.stub("systemctl", 'test "$*" = "--user reload nicerice-waybar.service" && echo waybar >> "$HOME/activity"')
        self.stub("qs", 'echo "qs $*" >> "$HOME/activity"')
        self.stub("awww", 'echo "awww $*" >> "$HOME/activity"')
        self.deploy()
        self.data = self.request(op="read")

    def stub(self, name, text):
        path = self.bin / name
        path.write_text("#!/bin/sh\n" + text + "\n")
        path.chmod(0o700)

    def deploy(self, *args):
        return sp.run([install.ROOT / "install.py", *args], env=self.env, cwd=self.home, check=True,
                      capture_output=True, text=True, timeout=20).stdout

    def request(self, error=False, **request):
        reply = sp.run(["/usr/bin/python3", "-B", self.lib / "settings.py"], env=self.env,
                       cwd=self.home, input=json.dumps(request) + "\n", text=True, capture_output=True,
                       check=True, timeout=15)
        result = json.loads(reply.stdout)
        self.assertEqual(result["ok"], not error, result.get("error", reply.stderr))
        if error:
            return result["error"]
        self.data = result["data"]
        return self.data

    def apply(self, group, value, **kwargs):
        return self.request(op="apply", group=group, value=value,
                            revision=self.data["revision"], **kwargs)

    def test_launch_or_raise_existing_settings(self):
        entry = self.home / ".local/share/applications/nicerice-settings.desktop"
        self.assertIn(f'Exec="{self.bin}/nicerice" settings', entry.read_text())
        if shutil.which("desktop-file-validate"):
            sp.run(["desktop-file-validate", entry], check=True)
        for windows in ([], [dict(app_id="nicerice-settings", id="abc")]):
            (self.home / "windows").write_text(json.dumps(windows))
            sp.run([self.bin / "nicerice", "settings"], cwd=self.home, env=self.env, check=True)
        self.assertEqual(self.log.read_text().splitlines(), ["qs -n -c nicerice-settings", "msg window-focus abc"])
        files = self.cfg / "quickshell/nicerice-settings"
        for name in ("shell", "Theme", "Motion", "Glyph", "Store", "Profiles", "Shortcuts"):
            self.assertTrue((files / (name + ".qml")).is_file())
        for variant in ("Solar", "Lucide"):
            self.assertTrue((self.home / f".local/share/fonts/nicerice/NiceRice{variant}.ttf").is_file())

    def test_rollback_restores_an_implicit_display_rotation(self):
        # A compositor may retain the last rotation when transform is omitted.
        original = self.wm.read_bytes()
        left, right = self.data["values"]["displays"]
        info = self.apply("displays", [left, dict(right, transform="90")])["pending"]
        outputs = json.loads((self.home / "screens").read_text())
        outputs[1]["transform"] = "90"
        (self.home / "screens").write_text(json.dumps(outputs))
        wrapper = self.bin / "umbriel"
        wrapper.write_text(wrapper.read_text().replace('echo reload >> "$HOME/activity"',
            'cat "$XDG_CONFIG_HOME/umbriel/config.toml" >> "$HOME/reloads"'))
        self.request(op="undo", token=info["token"])
        self.assertIn('transform = "normal"', (self.home / "reloads").read_text())
        self.assertEqual(self.wm.read_bytes(), original)
        self.assertFalse(self.values.exists())

    @unittest.skipUnless(shutil.which("qs") and shutil.which("dbus-run-session"), "Quickshell required")
    def test_installed_window_loads_all_pages(self):
        # Walk the real Loader, not a second list of pages in the test.
        shell = self.cfg / "quickshell/nicerice-settings/shell.qml"
        shell.write_text(shell.read_text().replace("ShellRoot {", """import "Scale.js" as ScaleValue
import "Geometry.js" as Geo
ShellRoot {
    Timer {
        running: true
        interval: 100
        repeat: true
        property int ticks: 0
        function sharpnessSwitch(item) {
            if (item instanceof SwitchButton && item.text === "Повысить резкость") return item
            for (const child of item.children) {
                const match = sharpnessSwitch(child)
                if (match) return match
            }
            return null
        }
        onTriggered: {
            if (++ticks > 65 || Store.error || page.status === Loader.Error) {
                console.error(Store.error, Store.page)
                Qt.exit(2)
            } else if (Store.ready && page.status === Loader.Ready) {
                if (Store.page === "displays") {
                    for (const text of ["87.5%", "87,5", "0,875", ".875x"]) {
                        if (ScaleValue.parse(text) !== .875) { Qt.exit(3); return }
                    }
                    for (const text of ["", "24%", "401", "0.15", "85,5,5", "NaN", "5x"]) {
                        if (isFinite(ScaleValue.parse(text))) { Qt.exit(4); return }
                    }
                    const outputs = Geo.change(Store.drafts.displays, 0, {scale:.875})
                    if (ScaleValue.format(.875) !== "87,5%" || outputs[1].x !== 2194 ||
                        Geo.rect(outputs[0]).w !== outputs[1].x ||
                        Geo.change(outputs, 0, {scale:1})[1].x !== 1920) {
                        Qt.exit(5); return
                    }
                    const toggle = sharpnessSwitch(page.item)
                    if (!toggle || toggle.visible) { Qt.exit(6); return }
                    page.item.change({scale:.8})
                    if (!toggle.visible || toggle.value) { Qt.exit(7); return }
                    toggle.click()
                    if (!page.item.output.sharpen || page.item.outputs[1].sharpen ||
                        page.item.logical.w !== 2400 || page.item.logical.h !== 1350) {
                        Qt.exit(8); return
                    }
                    page.item.change({scale:1})
                    if (toggle.visible) { Qt.exit(9); return }
                    page.item.change({scale:.8})
                    if (!toggle.visible || !toggle.value) { Qt.exit(10); return }
                    Store.put(Store.data.values.displays)
                }
                console.log("loaded-page", Store.page)
                if (Store.index + 1 === Store.sections.length) Qt.quit()
                else Store.navigate(Store.index + 1)
            }
        }
    }
""", 1))
        env = dict(self.env, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software",
                   DBUS_SYSTEM_BUS_ADDRESS="unix:path=/nonexistent")
        res = sp.run(["dbus-run-session", "--", shutil.which("qs"), "--no-color", "-p", shell.parent],
                     cwd=self.home, env=env, text=True, capture_output=True, timeout=12)
        logs = res.stdout + res.stderr
        self.assertEqual(res.returncode, 0, logs)
        self.assertEqual(logs.count("loaded-page"), 10, logs)
        self.assertNotRegex(logs, r"(ReferenceError|TypeError|Binding loop|Cannot assign|Unable to assign)")

    def test_displays_confirm_undo_and_stale_changes(self):
        self.assertEqual([o["x"] for o in self.data["values"]["displays"]], [0, 1920])
        before = self.wm.read_bytes()
        left, right = self.data["values"]["displays"]
        self.apply("displays", [left, dict(right, x=42)], error=True)
        self.apply("displays", [left, dict(right, hz=144000)], error=True)
        self.assertEqual(before, self.wm.read_bytes())
        order = [dict(left, x=1920), dict(right, x=0)]
        info = self.apply("displays", order)["pending"]
        self.assertEqual(tomllib.loads(self.wm.read_text())["output"]["TEST-1"]["position"], [1920, 0])
        self.apply("startup", [], error=True)
        self.request(op="confirm", token="not-mine", error=True)
        self.request(op="undo", token=info["token"])
        self.assertEqual(before, self.wm.read_bytes())
        self.assertFalse(self.values.exists())
        info = self.apply("displays", order)["pending"]
        self.request(op="confirm", token=info["token"])
        self.assertFalse((self.state / "display-pending.json").exists())
        self.deploy()
        parsed = tomllib.loads(self.wm.read_text())
        self.assertEqual(parsed["output"]["TEST-1"]["position"], [1920, 0])
        self.assertEqual(parsed["output"]["TEST-2"]["position"], [0, 0])
        self.wm.write_text(self.wm.read_text() + "\n# manual")
        self.assertIn("Обнови", self.apply("windows", pref.DEFAULTS["windows"], error=True))
        self.assertTrue(self.wm.read_text().endswith("# manual"))

    def test_fractional_scale_matches_umbriel_logical_pixels(self):
        left, right = self.data["values"]["displays"]
        left = dict(left, scale=.875)
        self.assertEqual(pref.geometry(left), (0, 0, 2194, 1234))
        self.assertEqual(pref.geometry(dict(left, width=1280, height=720, scale=.72)), (0, 0, 1777, 999))
        for scale in (.2499, 4.001):
            self.apply("displays", [left, dict(right, x=2194, scale=scale)], error=True)
        info = self.apply("displays", [left, dict(right, x=2194)])["pending"]
        self.request(op="confirm", token=info["token"])
        self.deploy()
        outputs = tomllib.loads(self.wm.read_text())["output"]
        self.assertEqual(outputs["TEST-1"]["scale"], .875)
        self.assertEqual(outputs["TEST-2"]["position"], [2194, 0])

    def test_sharpness_is_per_monitor_and_preserves_scale(self):
        left, right = self.data["values"]["displays"]
        self.assertFalse(left["sharpen"] or right["sharpen"])
        left = dict(left, scale=.8, sharpen=True)
        right = dict(right, scale=.8, x=2400)
        self.assertEqual(pref.geometry(left), (0, 0, 2400, 1350))
        self.apply("displays", [left, dict(right, sharpen="yes")], error=True)
        pending = self.apply("displays", [left, right])["pending"]
        # Umbriel reports the buffer scale as a single-precision float.
        screens = json.loads((self.home / "screens").read_text())
        for item, output in zip(screens, [left, right]):
            item.update(scale=.800000011920929, position=dict(x=output["x"], y=0),
                        logical_size=dict(width=2400, height=1350))
        (self.home / "screens").write_text(json.dumps(screens))
        self.request(op="confirm", token=pending["token"])
        self.deploy()
        self.assertEqual(self.request(op="read")["values"]["displays"], [left, right])
        config = tomllib.loads(self.wm.read_text())
        self.assertEqual(config["output"]["TEST-1"]["screen_effect"], pref.CLARITY)
        self.assertNotIn("screen_effect", config["output"]["TEST-2"])
        preset = config["effects"]["preset"][pref.CLARITY]
        self.assertEqual(preset["kind"], "screen")
        self.assertIn("vec4 screen(", self.wm.with_name(preset["shader"]).read_text())
        original = self.wm.read_bytes()
        pending = self.apply("displays", [dict(left, sharpen=False), right])["pending"]
        self.assertNotIn("screen_effect", tomllib.loads(self.wm.read_text())["output"]["TEST-1"])
        self.request(op="undo", token=pending["token"])
        self.assertEqual(self.wm.read_bytes(), original)
        self.assertEqual(self.data["values"]["displays"], [left, right])

    def test_sharpness_only_runs_below_one_and_respects_other_effects(self):
        output = dict(self.data["values"]["displays"][0], sharpen=True, scale=.8)

        def render(text, **changes):
            return pref.window_config(text, {"displays": [dict(output, **changes)]})

        source = self.wm.read_text()
        active = render(source)
        for scale in (1, 1.25, 2):
            native = render(active, scale=scale)
            self.assertNotIn("screen_effect", tomllib.loads(native)["output"]["TEST-1"])
            self.assertEqual(render(native), active)
        custom = source + '\n[output.TEST-1]\nscreen_effect = "vignette"\n'
        self.assertIn('screen_effect = "vignette"', render(custom, sharpen=False))
        with self.assertRaisesRegex(ValueError, "другой эффект"):
            render(custom)

    @unittest.skipUnless(shutil.which("glslangValidator"), "GLSL validator unavailable")
    def test_installed_sharpness_shader_compiles_as_glsl_es_100(self):
        preset = tomllib.loads(self.wm.read_text())["effects"]["preset"][pref.CLARITY]
        shader = self.wm.with_name(preset["shader"]).read_text()
        # Umbriel config validation checks the path but doesn't compile the GLSL.
        source = """#version 100
precision highp float;
uniform vec2 umbriel_size;
uniform float umbriel_scale;
uniform sampler2D scene;
varying vec2 uv;
vec4 umbriel_sample(vec2 p) { return texture2D(scene, p); }
""" + shader + "\nvoid main() { gl_FragColor = screen(uv); }\n"
        result = sp.run(["glslangValidator", "--stdin", "-S", "frag"], input=source, text=True,
                        capture_output=True, timeout=5)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_keyboard_and_custom_chords_survive_reinstall(self):
        keyboard = self.data["values"]["keyboard"]
        self.assertEqual([o["id"] for o in keyboard["layouts"]], ["us", "de"])
        self.assertIn("fr", [o["id"] for o in self.data["catalog"]])
        keyboard["layouts"].insert(1, dict(id="fr", variant=""))
        keyboard.update(track="window", switch="grp:ctrl_shift_toggle", extra=["compose:ralt"])
        self.apply("keyboard", keyboard)
        self.apply("keyboard", dict(keyboard, layouts=keyboard["layouts"] * 2), error=True)
        self.apply("keyboard", dict(keyboard, switch="not-a-switch"), error=True)
        rows = self.data["values"]["keys"]
        self.assertEqual(next(row["action"] for row in rows if row["key"] == "Mod+I"),
                         "spawn $HOME/.local/bin/nicerice settings")
        old = self.wm.with_name("keys.toml").read_bytes()
        for key, action in [("win+T", "spawn true"), ("Mod+Missing_Key_9", "spawn true"),
                            ("Mod+F6", "invalid-action"), ("Mod+F6", "spawn ok\nfail")]:
            self.apply("keys", rows + [dict(key=key, action=action)], error=True)
        self.assertEqual(self.wm.with_name("keys.toml").read_bytes(), old)
        rows.append(dict(key="Mod+F6", action='spawn echo "Клавиша"', repeat=False))
        self.apply("keys", rows)
        self.deploy()
        self.assertEqual(self.request(op="read")["values"]["keys"], rows)
        keyboard = tomllib.loads(self.wm.read_text())["input"]["keyboard"]
        self.assertEqual(keyboard["layout"], "us,fr,de")
        self.assertEqual(keyboard["options"], "compose:ralt,grp:ctrl_shift_toggle")
        self.assertEqual(keyboard["track_layout"], "window")
        self.assertNotIn("numlock_toggle", keyboard)

    def test_reload_failure_rolls_back_without_stopping_services(self):
        before = self.wm.read_bytes()
        (self.home / "fail").touch()
        self.apply("windows", dict(pref.DEFAULTS["windows"], radius=20), error=True)
        self.assertFalse(self.values.exists())
        self.assertEqual(before, self.wm.read_bytes())
        self.assertEqual(self.log.read_text().splitlines(), ["reload", "reload"])

    def test_visual_options_and_icon_command(self):
        self.apply("windows", dict(pref.DEFAULTS["windows"], radius=18, gap=9, opacity=85, blur=False))
        self.apply("motion", dict(speed=125, spring=90, reduce=True))
        bar = dict(pref.DEFAULTS["bar"], height=32, workspaces="numbers", clock="seconds",
                   left=["wlr/taskbar"], center=["umbriel/workspaces"])
        self.apply("bar", bar)
        self.apply("bar", dict(bar, center=["wlr/taskbar"]), error=True)
        self.apply("appearance", dict(pref.DEFAULTS["appearance"], scheme="vibrant", icons="lucide",
                                       font="Adwaita Sans", accent="#BDFEE0", wallpaper="Песок 1.png"))
        self.apply("lock", dict(pref.DEFAULTS["lock"], clock24=False, size=132, date=False, blur=0,
                                 timeout=5, wallpaper="wallpaper.jpg"))
        self.assertIn("Уже актуально", self.deploy("--check"))
        self.deploy("--icons", "solar")
        self.deploy()
        values = self.request(op="read")["values"]
        self.assertEqual(values["appearance"]["icons"], "solar")
        self.assertEqual(values["bar"], bar)
        palette = json.loads((self.files / "palette.json").read_text())
        self.assertEqual((palette["speed"], palette["reduceMotion"], palette["autoLock"]), (125, True, 300))
        self.assertEqual(palette["colors"]["primary"], "#BDFEE0")
        self.assertEqual(palette["path"], str(self.home / "images/Песок 1.png"))
        parsed = tomllib.loads(self.wm.read_text())
        self.assertEqual(parsed["layout"]["gap"], 9)
        self.assertEqual(parsed["appearance"]["corner_radius"], 18)
        self.assertEqual(parsed["window_rule"][0]["opacity"], .85)
        self.assertFalse(parsed["animation"]["enabled"])
        out = json.loads((self.cfg / "waybar/config.jsonc").read_text())
        self.assertEqual(out["height"], 32)
        self.assertEqual(out["umbriel/workspaces"]["format"], "{index}")
        self.assertEqual(out["clock"]["interval"], 1)
        self.assertIn("time-format=%I", (self.cfg / "gtklock/config.ini").read_text())
        self.assertIn("132px", (self.cfg / "gtklock/style.css").read_text())
        self.assertIn('name="scale" value="6"', (self.cfg / "gtklock/layout.ui").read_text())

    def test_profile_is_visual_only(self):
        items = [dict(name="kitty", id="kitty", enabled=True)]
        self.apply("startup", items)
        self.assertFalse(self.log.exists())
        self.apply("lock", dict(pref.DEFAULTS["lock"], timeout=20))
        self.request(op="profile-save", name="Работа")
        exported = self.home / "Профиль.json"
        self.request(op="profile-export", name="Работа", url=exported.as_uri())
        data = json.loads(exported.read_text())
        self.assertEqual(set(data["visual"]), set(pref.VISUAL))
        self.assertEqual(data["visual"]["lock"]["timeout"], 0)
        self.request(op="profile-export", name="Работа", url=exported.as_uri(), error=True)
        self.request(op="profile-save", name="../unsafe", error=True)
        self.request(op="profile-delete", name="Работа")
        self.request(op="profile-import", url=exported.as_uri())
        self.apply("windows", dict(pref.DEFAULTS["windows"], gap=24))
        restored = self.request(op="profile-apply", name="Работа", revision=self.data["revision"])["values"]
        self.assertEqual(restored["lock"]["timeout"], 20)
        self.assertEqual(restored["startup"], items)
        self.assertEqual(restored["windows"]["gap"], 7)
        data["name"] = "Unsafe"
        for group, bad in [("startup", items), ("keys", []), ("appearance", {"wallpaper":"../photo.jpg"}),
                           ("bar", {"left":["custom/command"]}), ("motion", {"speed":0})]:
            original = data["visual"]
            edited = {**original, group: {**original[group], **bad} if group in original else bad}
            exported.write_text(json.dumps(dict(data, visual=edited)))
            self.request(op="profile-import", url=exported.as_uri(), error=True)
        self.assertEqual(self.request(op="read")["profiles"], ["Работа"])

    def test_startup_is_deferred_and_isolated(self):
        enabled = dict(name="kitty", id="kitty", enabled=True)
        self.apply("startup", [enabled, enabled], error=True)
        self.apply("startup", [enabled, dict(name="Skip", id="skip", enabled=False)])
        self.assertFalse(self.log.exists())
        from gi.repository import GioUnix
        with patch.object(nicerice, "preferences", return_value=json.loads(self.values.read_text())), \
             patch.object(nicerice, "current"), patch.object(nicerice, "wallpaper"), \
             patch.object(nicerice.sp, "run", return_value=sp.CompletedProcess([], 0)), \
             patch.object(nicerice.sp, "Popen") as launch, \
             patch.object(GioUnix.DesktopAppInfo, "new") as lookup:
            lookup.return_value.get_is_hidden.return_value = False
            lookup.return_value.get_filename.return_value = "/path with spaces/kitty.desktop"
            nicerice.session()
            lookup.assert_called_once_with("kitty.desktop")
            launch.assert_called_once()
            args = launch.call_args.args[0]
            self.assertIn("--scope", args)
            self.assertEqual(args[-3:], ["gio", "launch", "/path with spaces/kitty.desktop"])
