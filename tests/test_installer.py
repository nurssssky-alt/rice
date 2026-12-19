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
        self.invoke(reply="n")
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
