"""CachyOS entry point. No package writes or access to the user's systemd bus."""
import json
import os
from pathlib import Path
import pty
import subprocess as sp
import tempfile
import tomllib
import unittest
from unittest.mock import patch

import nicerice

ROOT = Path(__file__).resolve().parents[1]


class CleanInstall(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.home = self.root / "Test Home"
        self.cfg = self.home / ".config"
        self.data = self.home / ".local/share"
        self.state = self.home / ".local/state"
        self.bin = self.root / "bin"
        for folder in (self.home, self.bin, self.root / "runtime"):
            folder.mkdir(mode=0o700)
        self.env = dict(HOME=str(self.home), XDG_CONFIG_HOME=str(self.cfg),
                        XDG_DATA_HOME=str(self.data), XDG_STATE_HOME=str(self.state),
                        XDG_RUNTIME_DIR=str(self.root / "runtime"), XDG_CACHE_HOME=str(self.root / "cache"),
                        PATH=f"{self.bin}:/usr/bin", LANG="C.UTF-8")
        self.stub("pacman", """
case "$1" in
    -T) if [ -n "$MISSING" ] && [ ! -f "$HOME/packages" ]; then
            printf '%s\\n' "$MISSING"; exit 127
        fi ;;
    -Qoq) echo quickshell ;;
    -Qq) if [ "$2" = noctalia-qs ]; then test "$FORK" = 1; fi ;;
    *) echo unexpected > "$HOME/unsafe"; exit 77 ;;
esac
""")
        for command in ("sudo", "systemctl"):
            self.stub(command, 'echo unexpected > "$HOME/unsafe"; exit 77')

    def stub(self, name, script):
        dest = self.bin / name
        dest.write_text("#!/bin/sh\n" + script + "\n")
        dest.chmod(0o700)

    def invoke(self, *args, reply=None, code=0, **env):
        master, slave = pty.openpty()
        try:
            if reply is not None:
                os.write(master, (reply + "\n").encode())
            result = sp.run(["bash", ROOT / "install.sh", *args], cwd=self.root, env={**self.env, **env},
                            stdin=slave if reply is not None else sp.DEVNULL,
                            capture_output=True, text=True, timeout=30)
        finally:
            os.close(slave)
            os.close(master)
        self.assertEqual(result.returncode, code, result.stdout + result.stderr)
        self.assertFalse((self.home / "unsafe").exists())
        return result.stdout + result.stderr

    def test_from_empty_home_through_reinstall_and_restore(self):
        self.assertIn("Dusk.png", self.invoke("--check"))
        self.assertFalse(list(self.home.iterdir()))
        self.assertIn("не применены", self.invoke(reply="n"))
        self.assertFalse(list(self.home.iterdir()))
        self.invoke(reply="y")
        wm = tomllib.loads((self.cfg / "umbriel/config.toml").read_text())
        self.assertNotIn("output", wm)
        self.assertNotIn("keyboard", wm.get("input", {}))
        self.assertEqual(wm["general"]["autostart"], ["$HOME/.local/bin/nicerice session"])
        self.assertFalse((self.cfg / "nicerice/settings.json").exists())
        self.assertFalse((self.cfg / "umbriel/local.toml").exists())
        bar = json.loads((self.cfg / "waybar/config.jsonc").read_text())
        self.assertNotIn("locale", bar["clock"])
        self.assertEqual(bar["tray"]["icons"], {})
        self.assertFalse((self.cfg / "kdeglobals").exists())
        wallpaper = self.data / "nicerice/wallpapers/Dusk.png"
        self.assertTrue(wallpaper.read_bytes().startswith(b"\x89PNG"))
        palette = json.loads((self.cfg / "nicerice/palette.json").read_text())
        self.assertEqual(palette["path"], str(wallpaper))
        self.assertEqual(palette["url"], wallpaper.as_uri())
        listing = sp.check_output([self.home / ".local/bin/nicerice", "list"], env=self.env, cwd=self.root)
        self.assertEqual([x["path"] for x in json.loads(listing)], [str(wallpaper)])
        self.assertIn("Уже актуально", self.invoke("--yes"))
        backup, = (self.state / "nicerice/backups").iterdir()
        self.invoke("--restore", backup)
        self.assertFalse(wallpaper.exists())
        self.assertFalse((self.cfg / "umbriel/config.toml").exists())
        self.assertFalse((self.home / ".local/bin/nicerice").exists())

    def test_tty_with_empty_xdg_variables_uses_login_paths(self):
        empty = dict(XDG_CONFIG_HOME="", XDG_DATA_HOME="", XDG_STATE_HOME="")
        output = self.invoke("--yes", **empty)
        config = self.cfg / "umbriel/config.toml"
        self.assertIn(str(config), output)
        self.assertIn("Win + T открывает Kitty", output)
        self.assertTrue(config.is_file())
        self.assertTrue((self.data / "nicerice/wallpapers/Dusk.png").is_file())
        self.assertTrue((self.state / "nicerice/backups").is_dir())
        self.assertFalse((self.root / "umbriel").exists())
        self.assertIn(str(config), self.invoke("--doctor"))
        self.assertIn("абсолютный путь", self.invoke("--yes", code=1, XDG_CONFIG_HOME="rel"))
        self.assertFalse((self.root / "rel").exists())

    def test_detects_packaged_config_and_missing_executable_bit(self):
        self.invoke("--yes")
        binary = self.home / ".local/bin/nicerice"
        binary.chmod(0o600)
        self.assertIn("права", self.invoke("--doctor", code=1))
        self.invoke("--repair", reply="y")
        self.assertTrue(os.access(binary, os.X_OK))
        self.stub("umbriel", """
if [ "$*" = "config validate --json" ]; then
    echo '{"valid":true,"path":"/usr/share/umbriel/config.toml"}'
else
    exec /usr/bin/umbriel "$@"
fi
""")
        for args in (["--doctor"], ["--yes"], []):
            output = self.invoke(*args, code=1)
            self.assertIn("/usr/share/umbriel/config.toml", output)
            self.assertIn("XDG_CONFIG_HOME", output)
            self.assertNotIn("Файлы проверены", output)

    def test_live_repair_even_when_files_are_current(self):
        self.invoke("--yes")
        self.stub("umbriel", """
case "$1 $2" in
    "config validate") exec /usr/bin/umbriel "$@" ;;
    "config get")
        if [ -f "$HOME/replaced" ]; then
            echo '{"value":["$HOME/.local/bin/nicerice session"]}'
        else
            echo '{"value":[]}'
        fi ;;
    "config-replace "*) printf %s "$2" > "$HOME/replaced" ;;
    "layers --json") echo '[{"namespace":"waybar","mapped":true}]' ;;
    *) exit 88 ;;
esac
""")
        self.stub("systemctl", """
case "$*" in
    "--user start "*) echo "$*" >> "$HOME/start" ;;
    *) echo unexpected > "$HOME/unsafe"; exit 77 ;;
esac
""")
        self.stub("awww", """
case "$*" in
    "query") test -f "$HOME/start" ;;
    "query --json") printf '{"":[{"displaying":{"image":"%s"}}]}' "$XDG_DATA_HOME/nicerice/wallpapers/Dusk.png" ;;
    "img "*) touch "$HOME/painted" ;;
    *) exit 88 ;;
esac
""")
        self.stub("qs", 'test "$*" = "-c nicerice ipc call icons style" && echo solar')
        env = dict(WAYLAND_DISPLAY="wayland-test")
        self.assertIn("не загрузил", self.invoke("--doctor", code=1, **env))
        self.assertFalse((self.home / "replaced").exists())
        self.assertFalse((self.home / "start").exists())
        self.assertIn("NiceRice запущен", self.invoke("--repair", **env))
        self.assertEqual((self.home / "replaced").read_text(), str(self.cfg / "umbriel/config.toml"))
        self.assertIn("nicerice-wallpaper.service", (self.home / "start").read_text())
        self.assertTrue((self.home / "painted").exists())
        self.assertIn("[OK] Waybar", self.invoke("--doctor", **env))
        self.assertEqual(len((self.home / "start").read_text().splitlines()), 1)
        self.assertEqual(len(list((self.state / "nicerice/backups").iterdir())), 1)

    def test_repair_does_not_repeat_application_autostart(self):
        with patch.object(nicerice, "preferences") as prefs, \
             patch.object(nicerice, "current", return_value=self.home / "Dusk.png"), \
             patch.object(nicerice, "wallpaper") as paint, \
             patch.object(nicerice.sp, "run", return_value=sp.CompletedProcess([], 0)) as run:
            nicerice.session(launch_apps=False)
            prefs.assert_not_called()
            paint.assert_called_once()
            run.return_value = sp.CompletedProcess(["systemctl"], 1)
            with self.assertRaises(sp.CalledProcessError):
                nicerice.session(launch_apps=False)
            self.assertEqual(paint.call_count, 2)

    def test_missing_packages_never_trigger_unattended_install(self):
        for args in (["--check"], ["--yes"], []):
            result = self.invoke(*args, MISSING="umbriel>=1.1\nmatugen>=4", code=3)
            self.assertIn("sudo pacman -Syu --needed umbriel matugen", result)
        self.invoke(reply="", MISSING="quickshell>=0.3.2", code=3)
        self.assertIn("noctalia-qs", self.invoke("--yes", FORK="1", code=1))
        self.invoke("--unknown", code=2)
        self.assertFalse(list(self.home.iterdir()))

    def test_package_consent_does_not_authorize_config_changes(self):
        self.stub("sudo", 'printf "%s\\n" "$@" > "$HOME/packages"')
        self.invoke(reply="y\nn", MISSING="umbriel>=1.1\nmatugen>=4")
        self.assertEqual((self.home / "packages").read_text().splitlines(),
                         ["pacman", "-Syu", "--needed", "umbriel", "matugen"])
        self.assertFalse(self.cfg.exists())
        self.assertFalse(self.state.exists())

    def test_hotplug_only_updates_outputs_missing_the_current_image(self):
        image = self.home / "Dusk.png"
        status = {"": [{"name": "FIRST", "displaying": {"image": str(image)}},
                       {"name": "SECOND", "displaying": {"color": "000000"}}]}
        with patch.object(nicerice, "STATE", self.home), patch.object(nicerice, "current", return_value=image), \
             patch.object(nicerice.sp, "run", return_value=sp.CompletedProcess([], 0, json.dumps(status))) as run:
            nicerice.sync_outputs(["FIRST", "SECOND"])
            self.assertEqual(run.call_args.args[0], ["awww", "img", str(image), "--outputs", "SECOND",
                                                     "--resize", "crop", "--transition-type", "none"])
            run.reset_mock()
            nicerice.sync_outputs(["FIRST"])
            run.assert_called_once_with(["awww", "query", "--json"], capture_output=True, timeout=3)


if __name__ == "__main__":
    unittest.main()
