"""Run the actual QML with a private bus, an offscreen display and stub executables."""
import json
from pathlib import Path
import shutil
import subprocess as sp
import tempfile
import unittest

from install import ROOT


@unittest.skipUnless(all(shutil.which(x) for x in ("qs", "dbus-run-session", "dbus-daemon")),
                     "Quickshell and dbus-run-session required")
class Shell(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        home = self.home = Path(tmp.name)
        shutil.copytree(ROOT / "config/quickshell/nicerice", home / "shell")
        for path in ["run", "bin", "data/applications", ".config/nicerice", "work dir"]:
            (home / path).mkdir(mode=0o700, parents=True)
        for file in ["palette.json", "icons.json"]:
            (home / ".config/nicerice" / file).write_text("{}")
        self.env = dict(HOME=str(home), PATH=str(home / "bin"), LANG="C.UTF-8",
                        XDG_DATA_HOME=str(home / "data"), XDG_DATA_DIRS=str(home / "empty"),
                        XDG_RUNTIME_DIR=str(home / "run"), QT_QPA_PLATFORM="offscreen",
                        QT_QUICK_BACKEND="software", DBUS_SYSTEM_BUS_ADDRESS="unix:path=/nonexistent")

    def run_shell(self, body, **env):
        (self.home / "shell/shell.qml").write_text("""
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
ShellRoot {
    Timer { running: true; interval: 3000; onTriggered: Qt.exit(1) }
""" + body + "\n}\n")
        result = sp.run([shutil.which("dbus-run-session"), "--dbus-daemon=" + shutil.which("dbus-daemon"),
                         "--", shutil.which("qs"), "--no-color", "-p", self.home / "shell"],
                        env={**self.env, **env}, text=True, capture_output=True, timeout=8)
        output = result.stdout + result.stderr
        self.assertEqual(result.returncode, 0, output)
        return output

    def test_hot_reload_keeps_ipc_available(self):
        # Offscreen Qt has no layer-shell backend. Keep the actual reload
        # handlers but leave both Wayland PanelWindows to the desktop test.
        source = (self.home / "shell/shell.qml").read_text()
        controls = source.split("ShellRoot {", 1)[1].split("    PanelWindow {", 1)[0]
        self.run_shell(controls + """
    Connections {
        target: Quickshell
        function onReloadCompleted() {
            reloadTimer.stop()
            statusTimer.start()
        }
    }
    Timer { id: reloadTimer; interval: 80; running: true; onTriggered: client.call("reload") }
    Timer { id: statusTimer; interval: 100; onTriggered: client.call("status") }
    Process {
        id: client
        function call(name) {
            exec([Quickshell.env("QS"), "-p", Quickshell.env("HOME") + "/shell",
                  "ipc", "call", "shell", name])
        }
        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("@")) Qt.quit()
                else if (line) { console.error(line); Qt.exit(2) }
            }
        }
    }
""", QS=shutil.which("qs"))

    def test_launch_from_search_and_player(self):
        # The private PATH deliberately excludes the real systemd-run and kitty.
        mock = self.home / "bin/systemd-run"
        mock.write_text('#!/bin/sh\n{ pwd; printf "%s\\n" "$@"; } > "$HOME/command"\n')
        mock.chmod(0o700)
        for source, terminal in [("search", True), ("player", False)]:
            with self.subTest(source=source):
                command = self.home / "command"
                command.unlink(missing_ok=True)
                working_dir = self.home / "work dir"
                (self.home / "data/applications/player.desktop").write_text(
                    '[Desktop Entry]\nType=Application\nName=Probe\nCategories=Audio;Player;\nExec=probe "two words" --arg\n'
                    f'Path={working_dir}\nTerminal={str(terminal).lower()}\n')
                self.run_shell("""
    Search { id: search; width: 400 }
    Player { id: player; width: 320 }
    Timer {
        running: search.results.length === 1 && !!player.launcher
        interval: 1
        onTriggered: {
            if (Quickshell.env("SOURCE") === "player") player.openPlayer()
            else search.select(0)
            Qt.callLater(Qt.quit)
        }
    }
""", SOURCE=source, INVOCATION_ID="test")
                folder, *args = command.read_text().splitlines()
                self.assertEqual(folder, str(working_dir))
                split = args.index("--")
                for flag in ["--user", "--scope", "--expand-environment=no"]:
                    self.assertIn(flag, args[:split])
                prefix = ["kitty", "-e"] if terminal else []
                self.assertEqual(args[split + 1:], [*prefix, "probe", "two words", "--arg"])

    def test_flyout_fades_as_one_layer(self):
        for reduced in (False, True):
            with self.subTest(reduced=reduced):
                log = self.run_shell("""
    Window {
        visible: true
        width: 320
        height: 224
        Flyout {
            id: panel
            preferredWidth: Theme.menuWidth
            views: ({ search: "Search" })
            onRevealChanged: Qt.callLater(sample)
            function sample() {
                console.log("FRAME", JSON.stringify([shown, reveal, distance, color.a, layer.enabled,
                                                    visible, front.page, width, height]))
                if (shown && reveal === 1) Hub.close()
                else if (!shown && reveal === 0) Qt.quit()
            }
        }
    }
    Component.onCompleted: Qt.callLater(() => Hub.page = "search")
""", NICERICE_REDUCE_MOTION=str(int(reduced)))
                frames = [json.loads(line.split("FRAME ", 1)[1]) for line in log.splitlines() if "FRAME " in line]
                self.assertEqual(frames[-1][4:7], [False, False, ""])
                self.assertEqual({f[0] for f in frames if 0 < f[1] < 1}, {True, False})
                for _, progress, distance, alpha, layer, visible, page, width, height in frames[:-1]:
                    self.assertEqual((layer, visible, page), (True, True, "search"))
                    self.assertLessEqual(width, 304)
                    self.assertLessEqual(height, 208)
                    self.assertAlmostEqual(distance, 0 if reduced else 1 - progress)
                    self.assertAlmostEqual(progress * alpha, min(progress, .81), places=4)
