"""Summarize disposable Mac projection traces, including an injected control."""
import json
import sys
from pathlib import Path


def gaps(times, minimum):
    return [(a, b) for a, b in zip(times, times[1:]) if b - a >= minimum]


def longest_run(intervals, period):
    # Use consecutive long gaps: don't cherry-pick a periodic subset of noise.
    run = best = 0
    previous = None
    for start, _ in intervals:
        aligned = previous is not None and abs(start - previous - period) <= 0.25
        run = run + 1 if aligned else 1
        best = max(best, run)
        previous = start
    return best


def summary(data):
    start = data["start"]
    frames = data["frames"]
    draws = data["submissions"]
    times = [frame[0] for frame in frames]
    delays = gaps(times, 0.100)
    stalls = gaps(times, 0.200)
    holds = gaps(draws, 0.200)
    matched = sum(any(abs(a - s) <= 0.2 and min(b, t) > max(a, s)
                      for s, t in holds) for a, b in stalls)
    polls = [p[0] for p in data["polls"]]
    near = sum(any(a <= p <= b for p in polls) for a, b in delays)
    worst = max(range(1, len(times)), key=lambda i: times[i] - times[i-1])
    end, entry, step, pending, latest, arrivals = frames[worst]
    return {
        "name": data["name"], "renderer": data["renderer"],
        "seconds": round(data["stop"] - start, 2), "draws": len(draws),
        "delivered": len(times), "gaps100": len(delays), "gaps200": len(stalls),
        "source200": len(holds), "matched200": matched,
        "polls": len(polls), "gaps100CoveringPoll": near,
        "run2s": longest_run(delays, 2), "run3s": longest_run(delays, 3),
        "run3s200": longest_run(stalls, 3),
        "peakMS": round((end-times[worst-1])*1000, 1),
        "firstCallbackMS": round((entry-times[worst-1])*1000, 1),
        "firstSourceStepMS": round(step*1000, 1) if step >= 0 else None,
        "pendingMS": round((end-pending)*1000, 1),
        "starts200": [round(a-start, 2) for a, b in stalls],
    }


if __name__ == "__main__":
    records = {}
    for name in ("defaultPoll", "defaultQuiet", "systemQuiet", "systemPoll", "control"):
        path = Path(sys.argv[1]) / ("scene-" + name + ".json")
        data = json.loads(path.read_text())
        if data["name"] != name or data["control"] != (name == "control"):
            raise ValueError("Unexpected trace identity")
        records[name] = summary(data)
        print("CADENCE-RESULT", json.dumps(records[name]), flush=True)
    if records["control"]["matched200"] < 4:
        raise RuntimeError("Fewer than four injected stalls reached projection")
