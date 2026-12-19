"""Small integration suite with a private XDG tree, no Wayland or session changes."""
import configparser
import hashlib
import json
import os
from pathlib import Path
import subprocess as sp
import tempfile
import tomllib
import unittest
from unittest.mock import patch
from xml.etree import ElementTree
import zipfile

import install
import nicerice


class Deployment(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        home = self.home = Path(tmp.name)
        cfg = self.cfg = home / ".config"
        state = home / ".local/state/nicerice"
        self.env = {**os.environ, "HOME": str(home), "XDG_CONFIG_HOME": str(cfg),
                    "XDG_DATA_HOME": str(home / ".local/share"),
                    "XDG_STATE_HOME": str(home / ".local/state"), "XDG_CACHE_HOME": str(home / ".cache")}
        for key in ["DISPLAY", "WAYLAND_DISPLAY", "UMBRIEL_SOCKET", "DBUS_SESSION_BUS_ADDRESS"]:
            self.env.pop(key, None)
        config = cfg / "nicerice"
        for path in [config, cfg / "kitty", cfg / "btop", home / "Мои обои"]:
            path.mkdir(parents=True)
        self.wall = home / "Мои обои/Синий фон.png"
        sp.run(["magick", "-size", "32x32", "gradient:#123456-#7cb1ee", str(self.wall)], check=True)
        (config / "wallpaper-dir").write_text(str(self.wall.parent))
        (cfg / "kitty/kitty.conf").write_text("map ctrl+a copy_to_clipboard\n")
        (cfg / "btop/btop.conf").write_text('theme_background = true\nshown_boxes = "cpu"\n')
        (cfg / "dolphinrc").write_text("[MainWindow]\nMenuBar=Disabled\n")
        (cfg / "kdeglobals").write_text("[General]\nBrowserApplication=example.desktop\n")
        self.base = dict(HOME=home, STATE=state, CFG=cfg, RICE=config)
        self.backups = state / "backups"

    def run_install(self, *args, check=True):
        return sp.run([install.ROOT / "install.py", *args], env=self.env, check=check,
                      text=True, capture_output=True)

    def run_icons(self, *args, check=True):
        return sp.run([install.ROOT / "icons", *args], cwd=self.home, env=self.env,
                      check=check, text=True, capture_output=True)

    def state(self):
        return {p: hashlib.sha256(p.read_bytes()).digest() for p in self.home.rglob("*")
                if p.is_file() and not p.is_relative_to(self.home / ".local/state")
                and not p.is_relative_to(self.home / ".cache")}

    def test_roundtrip(self):
        initial = self.state()
        self.run_install("--check")
        self.assertEqual(self.state(), initial)
        self.run_install()
        self.assertEqual(len(list(self.backups.iterdir())), 1)
        files = self.state()
        self.run_install()
        self.assertEqual(len(list(self.backups.iterdir())), 1)
        self.assertEqual(files, self.state())
        self.assertIn("map ctrl+a", (self.cfg / "kitty/kitty.conf").read_text())
        self.assertIn("BrowserApplication", (self.cfg / "kdeglobals").read_text())
        self.assertIn("MenuBar=Disabled", (self.cfg / "dolphinrc").read_text())
        palette = json.loads((self.cfg / "nicerice/palette.json").read_text())
        self.assertEqual(palette["url"], self.wall.as_uri())
        self.assertIn(palette["colors"]["primary"], (self.cfg / "waybar/palette.css").read_text())
        with zipfile.ZipFile(self.cfg / "nicerice/NiceRice.tdesktop-theme") as theme:
            self.assertIn(b"windowBg:", theme.read("colors.tdesktop-theme"))
        self.run_install("restore", next(self.backups.iterdir()))
        self.assertEqual(self.state(), initial)

    def test_restore_keeps_manually_edited_files(self):
        self.run_install()
        target = self.cfg / "kitty/kitty.conf"
        target.write_text("# custom\n")
        self.run_install("restore", next(self.backups.iterdir()))
        self.assertEqual(target.read_text(), "# custom\n")

    def test_window_shortcuts(self):
        self.run_install()
        keys = tomllib.loads((self.cfg / "umbriel/keys.toml").read_text())["keybinds"]
        for chord, action in {
            "Mod+T": "spawn kitty",
            "Mod+Return": "spawn kitty",
            "Mod+V": "window-toggle-floating",
            "Mod+F": "window-toggle-maximize",
            "Mod+Shift+F": "window-toggle-fullscreen",
        }.items():
            self.assertEqual(keys[chord], {"action": action, "repeat": False}, chord)
        self.assertEqual(keys["Mod+B"], "spawn $HOME/.local/bin/nicerice browser")

    def test_lock_layout_and_background(self):
        self.run_install()
        lock = self.cfg / "gtklock"
        ini = configparser.ConfigParser(interpolation=None)
        ini.read(lock / "config.ini")
        main = ini["main"]
        self.assertEqual(Path(main["layout"]), lock / "layout.ui")
        self.assertEqual(main["time-format"], "%H")
        self.assertTrue(main["date-format"].startswith(r"%M\n"))
        self.assertTrue(main.getboolean("start-hidden"))
        layout = ElementTree.parse(main["layout"])
        entry = layout.find('.//object[@id="input-field"]')
        self.assertEqual(entry.findtext('property[@name="visibility"]'), "False")
        self.assertEqual(entry.find('signal[@name="activate"]').get("handler"), "window_pw_check")
        self.assertIsNone(layout.find('.//object[@id="body-revealer"]//object[@id="input-field"]'))
        self.assertEqual(layout.findtext('.//object[@id="body-grid"]/property[@name="name"]'), "body-grid")
        backdrop = self.home / ".local/share/nicerice/lock.jpg"
        self.assertTrue(backdrop.read_bytes().startswith(b"\xff\xd8"))
        self.assertIn(backdrop.as_uri(), (lock / "style.css").read_text())
        with patch.object(nicerice, "DOTS", self.home / "missing"), patch.object(nicerice.os, "execlp") as run:
            nicerice.main(["lock"])
        run.assert_called_once_with("gtklock", "gtklock", "-d")

    def test_optional_lock_module(self):
        module = self.home / "dots.so"
        module.touch(mode=0o600)
        with patch.multiple(nicerice, **self.base, DOTS=module), \
             patch.dict(os.environ, NICERICE_REDUCE_MOTION="0"), \
             patch.object(nicerice.sp, "check_output", return_value="gtklock v5.0.1\n") as version, \
             patch.object(nicerice.os, "execlp") as run:
            nicerice.main(["lock"])
            run.assert_called_once_with("gtklock", "gtklock", "-d", "-m", str(module))
            version.return_value = "gtklock v6.0.0"
            self.assertEqual(nicerice.lock_options(), [])
            version.side_effect = sp.TimeoutExpired("gtklock", 1)
            self.assertEqual(nicerice.lock_options(), [])
            version.side_effect = None
            version.return_value = "gtklock v5.0.0"
            module.chmod(0o622)
            self.assertEqual(nicerice.lock_options(), [])
            module.chmod(0o600)
            (self.cfg / "nicerice/reduce-motion").touch()
            self.assertEqual(nicerice.lock_options(), [])

    def test_tray_and_visualizer(self):
        cava = self.cfg / "cava/config"
        cava.parent.mkdir()
        cava.write_text("# existing settings\n")
        self.run_install()
        config = json.loads((self.cfg / "waybar/config.jsonc").read_text())
        self.assertEqual(config["height"], 28)
        self.assertNotIn("{symbol:", json.dumps(config))
        solar = json.loads((self.cfg / "nicerice/solar.json").read_text())
        self.assertEqual(config["network"]["format-ethernet"], solar["wired"])
        font = self.home / ".local/share/fonts/nicerice/NiceRiceSolar.ttf"
        self.assertTrue(font.read_bytes().startswith(b"\x00\x01\x00\x00"))
        self.assertEqual(config["tray"]["icons"], {})
        for path in (self.cfg / "waybar/icons").glob("*.svg"):
            self.assertTrue(path.is_relative_to(self.cfg / "waybar/icons"))
            self.assertTrue(ElementTree.parse(path).getroot().tag.endswith("svg"))
        colors = json.loads((self.cfg / "nicerice/palette.json").read_text())["colors"]
        self.assertIn(colors["primary"], (self.cfg / "nicerice/cava.conf").read_text())
        self.assertEqual(cava.read_text(), "# existing settings\n")

    def test_symlink_is_preserved(self):
        target = self.cfg / "fish/functions/fish_prompt.fish"
        target.parent.mkdir(parents=True)
        target.symlink_to(self.cfg / "kitty/kitty.conf")
        initial = self.state()
        self.assertNotEqual(self.run_install(check=False).returncode, 0)
        self.assertTrue(target.is_symlink())
        self.assertEqual(initial, self.state())
        self.assertFalse(self.backups.exists())

    def test_icon_switch_preserves_unrelated_changes(self):
        self.run_install()
        local = self.cfg / "umbriel/config.toml"
        local.write_text("# local changes\n")
        initial = self.state()
        self.env["NICERICE_SF_FONT"] = str(self.wall)
        result = self.run_install("--icons", "sf", check=False)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("NICERICE_SF_FONT", result.stderr)
        self.assertEqual(self.state(), initial)
        self.run_install("--icons", "solar")
        self.assertEqual(self.state(), initial)

    def test_lucide_switch_and_reinstall(self):
        catalog = self.cfg / "nicerice/icons.json"
        waybar = self.cfg / "waybar"
        assets = install.ROOT / "assets/lucide"
        self.run_install()
        solar = json.loads(catalog.read_text())
        self.assertEqual(solar["style"], "solar")
        initial = self.state()
        self.run_install("--icons", "lucide", "--check")
        self.assertEqual(self.state(), initial)

        self.run_icons("lucide")
        current = json.loads(catalog.read_text())
        self.assertEqual(current["style"], "lucide")
        self.assertEqual(current["font"], "NiceRiceLucide.ttf")
        font = self.home / ".local/share/fonts/nicerice" / current["font"]
        self.assertEqual(font.read_bytes(), (assets / current["font"]).read_bytes())
        glyphs = current["glyphs"]
        self.assertEqual(glyphs.keys(), solar["glyphs"].keys())
        self.assertEqual(len(set(glyphs.values())), 41)
        self.assertTrue(set(glyphs.values()).isdisjoint(solar["glyphs"].values()))
        self.assertIn("NiceRice Lucide", (waybar / "style.css").read_text())
        bar = json.loads((waybar / "config.jsonc").read_text())
        self.assertEqual(bar["height"], 28)
        self.assertNotIn("{symbol:", json.dumps(bar))
        self.assertEqual(bar["network"]["format-ethernet"], glyphs["wired"])
        self.assertIn(glyphs["music"], bar["mpris"]["format"])
        self.assertIn(glyphs["terminal"], bar["wlr/taskbar"]["rewrite"].values())
        self.assertEqual(bar["pulseaudio"]["format-icons"]["default"][-1], glyphs["sound"])
        tray = list((waybar / "icons").glob("*.svg"))
        self.assertEqual(bar["tray"]["icons"], {})
        self.assertEqual(len(tray), 5)
        for path in tray:
            self.assertEqual(path.read_bytes(), (assets / path.name).read_bytes())
            self.assertTrue(ElementTree.parse(path).getroot().tag.endswith("svg"))

        selected = self.state()
        self.run_install()
        self.run_icons("lucide")
        self.assertEqual(len(list(self.backups.iterdir())), 2)
        self.assertEqual(self.state(), selected)
        font.unlink()
        (waybar / "style.css").unlink()
        self.run_install()
        self.assertEqual(self.state(), selected)
        for args in [(), ("other",), ("lucide", "solar")]:
            self.assertEqual(self.run_icons(*args, check=False).returncode, 2)
        self.assertEqual(self.state(), selected)
        self.run_icons("solar")
        self.assertEqual(self.state(), {**initial, font: selected[font]})

    def test_lucide_glyph_coverage(self):
        try:
            from fontTools.ttLib import TTFont
        except ImportError:
            self.skipTest("Inspecting the bundled font requires fontTools")
        assets = install.ROOT / "assets/lucide"
        glyphs = json.loads((assets / "glyphs.json").read_text())
        with TTFont(assets / "NiceRiceLucide.ttf") as font:
            self.assertEqual(font["name"].getDebugName(1), "NiceRice Lucide")
            self.assertEqual(font.getBestCmap(), {ord(c): name for name, c in glyphs.items()})
            for name in glyphs:
                self.assertGreater(font["glyf"][name].numberOfContours, 0, name)

    def test_icons_never_stops_the_launcher(self):
        # Stand in for the two session commands without contacting a real user bus.
        commands = self.home / "bin"
        commands.mkdir()
        self.env.update(WAYLAND_DISPLAY="test", PATH=f"{commands}:{self.env['PATH']}")
        (commands / "systemctl").write_text("""#!/bin/sh
case "$*" in
    '--user is-active --quiet '*) exit 0 ;;
    '--user restart nicerice-waybar.service') echo waybar >> "$HOME/restarts" ;;
    *) echo "$*" >> "$HOME/restarts"; exit 1 ;;
esac
""")
        (commands / "qs").write_text("""#!/bin/sh
test "$*" = '-c nicerice ipc call icons style' || exit 1
if [ "$LOADED_STYLE" = timeout ]; then exit 124; fi
echo "$LOADED_STYLE"
""")
        for path in commands.iterdir():
            path.chmod(0o755)
        self.env["LOADED_STYLE"] = "Target not found."
        result = self.run_icons("lucide", check=False)
        self.assertEqual(result.returncode, 1)
        self.assertIn("при следующем входе", result.stderr)
        self.assertEqual(json.loads((self.cfg / "nicerice/icons.json").read_text())["style"], "lucide")
        self.env["LOADED_STYLE"] = "solar"
        self.run_icons("solar")
        self.env["LOADED_STYLE"] = "timeout"
        self.assertEqual(self.run_icons("lucide", check=False).returncode, 1)
        self.assertEqual((self.home / "restarts").read_text().splitlines(), ["waybar"] * 3)

    def test_icon_variant_matches_all_consumers(self):
        from assets import sf
        solar = json.loads((install.ROOT / "config/nicerice/solar.json").read_text())
        self.assertEqual(set(sf.CODES), set(solar))
        files = {self.cfg / p.relative_to(install.ROOT / "config"): p.read_text()
                 for p in (install.ROOT / "config").rglob("*") if p.is_file()}
        mapping = {name: chr(0xF5100 + i) for i, name in enumerate(sf.CODES)}
        tray = {name: "<svg/>" for name in sf.TRAY}
        with patch.multiple(install, **self.base, DATA=self.home / ".local/share"), \
             patch.object(sf, "build", return_value=(b"test", mapping, tray)):
            fonts = install.icon_files(files, "sf")
            catalog = json.loads(files[self.cfg / "nicerice/icons.json"])
            self.assertEqual(catalog["style"], "sf")
            self.assertEqual(catalog["glyphs"], mapping)
            self.assertIn(self.home / ".local/share/fonts/nicerice" / catalog["font"], fonts)
            self.assertIn("NiceRice SF", files[self.cfg / "waybar/style.css"])
            bar = json.loads(files[self.cfg / "waybar/config.jsonc"])
            self.assertEqual(bar["network"]["format-wifi"], mapping["wifi"])
            self.assertTrue(all(files[self.cfg / f"waybar/icons/{name}.svg"] == "<svg/>" for name in sf.TRAY))

    def test_failed_palette_write_rolls_back(self):
        self.run_install()
        warm = self.wall.with_name("Персик.png")
        sp.run(["magick", "-size", "32x32", "gradient:#c66832-#ffb0ac", warm], check=True)
        initial = self.state()
        actual = nicerice.atomic
        def fail_once(path, data):
            if path.name == "style.css" and data != path.read_bytes():
                raise OSError("test")
            actual(path, data)
        with patch.multiple(nicerice, **self.base, DATA=self.home / ".local/share",
                            PALETTE=self.cfg / "nicerice/palette.json"), \
             patch.object(nicerice, "wallpaper") as wallpaper, \
             patch.object(nicerice, "atomic", side_effect=fail_once):
            with self.assertRaises(OSError):
                nicerice.apply(warm)
            self.assertEqual(wallpaper.call_args.args[0], self.wall)
        self.assertEqual(self.state(), initial)

    def test_skip_external_files(self):
        with patch.multiple(nicerice, **self.base):
            with self.assertRaises(ValueError):
                nicerice.apply(self.home / "outside.png")

    def test_wallpaper_transition(self):
        data = self.home / ".local/share"
        blur = data / "nicerice/lock.jpg"
        blur.parent.mkdir(parents=True)
        blur.touch()
        with patch.multiple(nicerice, **self.base, DATA=data), \
             patch.dict(os.environ, NICERICE_REDUCE_MOTION="0"), \
             patch.object(nicerice.sp, "run", return_value=sp.CompletedProcess([], 0)) as run, \
             patch.object(nicerice.time, "sleep"):
            nicerice.wallpaper(self.wall, origin=(.2, .65), replay=True)
            calls = [c.args[0] for c in run.call_args_list]
            self.assertEqual(calls[1][2], str(blur))
            self.assertIn("fade", calls[1])
            self.assertIn("grow", calls[2])
            self.assertIn("0.20000,0.35000", calls[2])
            nicerice.wallpaper(self.wall, instant=True)
            self.assertIn("none", run.call_args.args[0])
            with self.assertRaises(ValueError):
                nicerice.wallpaper(self.wall, origin=(float("nan"), .1))

    def test_reduced_motion(self):
        (self.cfg / "nicerice/reduce-motion").touch()
        self.run_install()
        self.assertIn("[animation]\nenabled=false", (self.cfg / "umbriel/config.toml").read_text())
        self.assertTrue(json.loads((self.cfg / "nicerice/palette.json").read_text())["reduceMotion"])
        with patch.multiple(nicerice, **self.base), \
             patch.object(nicerice.sp, "run", return_value=sp.CompletedProcess([], 0)) as run:
            nicerice.wallpaper(self.wall, replay=True)
            self.assertEqual(run.call_count, 2)
            self.assertIn("fade", run.call_args.args[0])


if __name__ == "__main__":
    unittest.main()
