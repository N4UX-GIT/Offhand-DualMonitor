"""A timed preview holds its placement lock until Keep or Undo has finished."""
import hashlib
import json
import math
import time
from dataclasses import asdict

from . import session_state, topology

DURATION = 20


def pending_path(state, folder):
    return session_state.state_path(state, folder).with_suffix(".trial.json")


def hold_path(state, folder, plan, displays):
    # Keep the hold stable over a package update or a reordered RandR output list.
    layout = [plan.mode, plan.schema, plan.mainhand.output, plan.workspace.output, asdict(plan.frame),
              asdict(plan.game), asdict(plan.workspace_rect), plan.profile_id, plan.primary_region,
              sorted((key, display.output, asdict(rect)) for key, (display, rect) in plan.regions.items()),
              sorted((d.output, d.name, asdict(d.frame)) for d in displays)]
    key = hashlib.sha256(json.dumps(layout, sort_keys=True).encode()).hexdigest()
    return session_state.state_path(state, folder).with_suffix("." + key + ".hold")


def prepare(state, folder, identity, before, target, style):
    path = pending_path(state, folder)
    record = {"client": identity, "before": asdict(before), "observed": asdict(target), "style": style}
    save(path, record)
    return path, record


def save(path, record):
    topology.write_atomic(str(path), json.dumps(record))


def confirm(poll, current, geometry, clock=time.monotonic, sleep=time.sleep):
    deadline = clock() + DURATION
    while True:
        if not current():
            raise ValueError("WoW, its window or the displays changed during the test.")
        remaining = deadline - clock()
        if remaining <= 0:
            raise ValueError("Span test expired.")
        decision = poll(math.ceil(remaining), geometry)
        if decision is False:
            raise ValueError("Span test undone.")
        if decision is True:
            if not current() or clock() >= deadline:
                raise ValueError("The span test expired or the layout changed before Keep.")
            return
        sleep(min(.25, remaining))
