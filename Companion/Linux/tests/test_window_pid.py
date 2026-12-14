"""Unit tests for X-Resource host PID lookup and missing-window diagnostics."""
import os
import shutil
import sys
import tempfile
import unittest
from types import SimpleNamespace
from unittest.mock import patch

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from offhand_companion import window  # noqa: E402


class _FakeDisplay:
    def __init__(self, *, has_ext=True, major=1, minor=2, res_pids=None, raise_on_query=False):
        self._has_ext = has_ext
        self._major = major
        self._minor = minor
        self._res_pids = res_pids if res_pids is not None else []
        self._raise_on_query = raise_on_query
        self.version_calls = 0
        self.query_calls = 0

    def has_extension(self, name):
        return name == "X-Resource" and self._has_ext

    def res_query_version(self, major, minor):
        self.version_calls += 1
        return SimpleNamespace(server_major=self._major, server_minor=self._minor)

    def res_query_client_ids(self, specs):
        self.query_calls += 1
        if self._raise_on_query:
            raise RuntimeError("X-Resource error")
        return SimpleNamespace(ids=[
            SimpleNamespace(spec=SimpleNamespace(mask=1 << 1), value=self._res_pids),
        ])


def _make_x11(fake_display, net_wm_pids):
    x = window.X11.__new__(window.X11)
    x.d = fake_display
    x.root = None
    x._has_res_pid = None
    x.Xatom = SimpleNamespace(CARDINAL=6)
    x.window = lambda wid: wid
    x.words = lambda win, prop, kind: list(net_wm_pids) if prop == "_NET_WM_PID" else []
    return x


class HostPidTests(unittest.TestCase):
    def test_prefers_xresource_host_pid_over_flatpak_net_wm_pid(self):
        d = _FakeDisplay(has_ext=True, major=1, minor=2, res_pids=[98765])
        x = _make_x11(d, net_wm_pids=[2])
        self.assertEqual(x.pid(0x1234), 98765)
        self.assertEqual(x.pid(0x1234), 98765)
        self.assertEqual(d.version_calls, 1)
        self.assertEqual(d.query_calls, 2)

    def test_falls_back_when_xresource_absent(self):
        d = _FakeDisplay(has_ext=False, res_pids=[98765])
        x = _make_x11(d, net_wm_pids=[4321])
        self.assertEqual(x.pid(0x1234), 4321)
        self.assertEqual(d.query_calls, 0)

    def test_falls_back_when_xresource_version_too_old(self):
        d = _FakeDisplay(has_ext=True, major=1, minor=0, res_pids=[98765])
        x = _make_x11(d, net_wm_pids=[4321])
        self.assertEqual(x.pid(0x1234), 4321)
        self.assertEqual(d.query_calls, 0)

    def test_falls_back_when_xresource_query_raises_or_empty(self):
        d_err = _FakeDisplay(has_ext=True, major=1, minor=2, raise_on_query=True)
        self.assertEqual(_make_x11(d_err, net_wm_pids=[4321]).pid(0x1234), 4321)

        d_empty = _FakeDisplay(has_ext=True, major=1, minor=2, res_pids=[])
        self.assertEqual(_make_x11(d_empty, net_wm_pids=[4321]).pid(0x1234), 4321)

    def test_client_identity_queries_x11_pid(self):
        seen = []

        class _FakeX:
            def pid(self, wid):
                seen.append(wid)
                return None

        with patch.object(window, "_with_x", side_effect=lambda fn, default=None: fn(_FakeX())):
            self.assertEqual(window.client_identity(0x55), {})
        self.assertEqual(seen, [0x55])


class GamescopeReasonTests(unittest.TestCase):
    def setUp(self):
        self.dirs = []

    def tearDown(self):
        for d in self.dirs:
            shutil.rmtree(d, ignore_errors=True)

    def _proc(self, procs):
        root = tempfile.mkdtemp()
        self.dirs.append(root)
        for pid, (cmd, env) in procs.items():
            os.makedirs(os.path.join(root, pid))
            with open(os.path.join(root, pid, "cmdline"), "wb") as f:
                f.write(cmd.replace(" ", "\0").encode())
            with open(os.path.join(root, pid, "environ"), "wb") as f:
                f.write("\0".join(env).encode())
        return root

    def test_missing_reason_detects_wayland_and_gamescope(self):
        wow = r"Z:\mnt\Games\World of Warcraft\_forever_\Wow.exe"
        self.assertEqual(window.missing_reason(self._proc({"10": ("bash", [])})), window.NOT_RUNNING)
        self.assertIn("Wayland driver", window.missing_reason(self._proc({"11": (wow, ["PROTON_ENABLE_WAYLAND=1"])})))
        self.assertIn("gamescope", window.missing_reason(self._proc({"12": (wow, ["GAMESCOPE_WAYLAND_DISPLAY=gamescope-0"])})))
        other = window.missing_reason(self._proc({"13": (wow, ["DISPLAY=:0"])}))
        self.assertNotEqual(other, window.NOT_RUNNING)
        self.assertNotIn("Wayland", other)
        self.assertNotIn("gamescope", other)


if __name__ == "__main__":
    unittest.main()
