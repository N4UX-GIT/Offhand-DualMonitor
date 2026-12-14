"""For test modules that save settings or write the log: `from isolated_home import setUpModule, tearDownModule`
points the Companion's settings, state and log at a temporary folder, never the tester's own."""
import os
import shutil
import tempfile

from offhand_companion import core

_saved = {}
NAMES = ("CONFIG_DIR", "CONFIG_FILE", "STATE_DIR", "LOG_FILE", "ORIGINAL_FILE")


def setUpModule():
    home = tempfile.mkdtemp(prefix="offhand-tests-")
    _saved.update({name: getattr(core, name) for name in NAMES}, home=home)
    core.CONFIG_DIR = os.path.join(home, "config")
    core.CONFIG_FILE = os.path.join(core.CONFIG_DIR, "settings.json")
    core.STATE_DIR = os.path.join(home, "state")
    core.LOG_FILE = os.path.join(core.STATE_DIR, "companion.log")
    core.ORIGINAL_FILE = os.path.join(core.STATE_DIR, "original-window.json")


def tearDownModule():
    home = _saved.pop("home")
    for name in NAMES:
        setattr(core, name, _saved.pop(name))
    shutil.rmtree(home, ignore_errors=True)
