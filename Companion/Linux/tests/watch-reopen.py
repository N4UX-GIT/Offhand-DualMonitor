"""On a real X server (run by x-smoke.sh): the watcher spans WoW when it opens, and again after WoW is closed and
opened again, without restarting the Companion. Exits non-zero if either span doesn't happen."""
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, ".")
from offhand_companion import core, session_state, window  # noqa: E402

now = [1000.0]
said = []
watcher = core.Watcher(core.Settings.load, say=said.append, clock=lambda: now[0])
s = core.Settings.load()
s.auto_span = True
s.save()


def game():
    return subprocess.Popen([sys.executable, str(Path("tests/fake_wow_window.py").resolve()), "wowforever.exe"],
                            cwd=s.wow_folder, stderr=subprocess.DEVNULL)


def opened_and_spanned():
    time.sleep(2)
    watcher.tick()
    now[0] += 60                         # past the start delay
    watcher.tick()
    time.sleep(1)
    return window.geometry(window.find_wow())


fake = game()
try:
    time.sleep(2)
    session_state.select(s, window.find_wow(strict=True), s.wow_folder)
    first = opened_and_spanned()
    fake.terminate()
    fake.wait()
    time.sleep(1)
    for _ in range(3):                   # WoW closed: the watcher keeps watching
        watcher.tick()
        now[0] += 2
    fake = game()
    second = opened_and_spanned()
    spans = sum("Spanned" in m for m in said)
    if spans != 2 or first != second:
        print("watcher: %d spans, first %s, after reopening %s" % (spans, first, second))
        print("\n".join(said))
        sys.exit(1)
    subprocess.run([sys.executable, "-m", "offhand_companion", "restore"], stdout=subprocess.DEVNULL, check=True)
    fake.terminate()
    fake.wait()
    s.auto_span = False
    s.save()
    fake = game()
    time.sleep(2)
    before = window.geometry(window.find_wow())
    assert opened_and_spanned() == before
    assert core.find_client(s, strict=True) == window.find_wow()
    assert s.selected_client["pid"] == fake.pid
    assert sum("Spanned" in m for m in said) == 2
    print("ok: selected Forever restart waits for manual span with Auto-span off")
finally:
    fake.terminate()
    s = core.Settings.load()
    s.auto_span = False
    s.save()
print("ok: the watcher spans WoW again after it is closed and reopened")
