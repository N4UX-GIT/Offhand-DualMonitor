"""Publish a short-lived measurement for the addon's next UI load."""
from pathlib import Path
import os
import time
import uuid

from . import topology

MARKER = b"-- Offhand Companion window coverage (schema 1)."
EMPTY = MARKER + b"\nOffhandCompanionWindowCoverage = nil\n"
FILENAME = "CompanionWindowCoverage.lua"


def fields(client, monitors):
    if client is None or min(client.width, client.height) <= 0 or not 1 <= len(monitors) <= 64:
        return None
    rows = []
    for monitor in monitors:
        rect = monitor.frame
        if min(rect.width, rect.height) <= 0:
            return None
        rows.append("{x=%d,y=%d,width=%d,height=%d}" %
                    (rect.x-client.x, client.bottom-rect.bottom, rect.width, rect.height))
    return "width=%d,height=%d,displays={%s}" % (client.width, client.height, ",".join(rows))


def marked_file(path):
    if path.is_symlink() or not path.is_file():
        return None
    data = path.read_bytes()
    return data if data.splitlines()[:1] == [MARKER] else None


def suspend_trial(folder):
    # GUI and CLI share the placement lock. A CLI trial can start while the
    # background watcher owns the measurement for the same installation.
    path = Path(folder) / "Interface/AddOns/Offhand/Core" / FILENAME
    current = marked_file(path)
    if current and current.splitlines()[-1].startswith(b"-- Linux coverage writer "):
        topology.write_bytes(str(path), EMPTY)


class Publisher:
    def __init__(self):
        self.tag = uuid.uuid4().hex
        self.path = self.record = self.geometry = None
        self.last = 0

    def withdraw(self):
        if self.path and marked_file(self.path) == self.record:
            topology.write_bytes(str(self.path), EMPTY)
        self.path = self.record = self.geometry = None

    def update(self, path, geometry, now=None):
        if path != self.path or geometry is None:
            self.withdraw()
        if geometry is None or path is None:
            return
        now = int(time.time() if now is None else now)
        if geometry == self.geometry and 0 <= now-self.last < 15:
            return
        current = marked_file(path)
        if current is None:
            self.path = self.geometry = self.record = None
            return
        line = "OffhandCompanionWindowCoverage = {schema=1,observedAt=%d,%s}\n" % (now, geometry)
        record = MARKER + b"\n" + (line + "-- Linux coverage writer " + self.tag + "\n").encode("ascii")
        topology.write_bytes(os.fspath(path), record)
        self.path, self.record, self.geometry, self.last = path, record, geometry, now
