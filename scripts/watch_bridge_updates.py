"""Read public Forever listing metadata. Never install or execute a provider."""
from pathlib import Path
import json
import sys
from urllib.request import Request, urlopen

PROJECTS = Path(__file__).resolve().parents[1] / "docs/bridge-publishers.json"


def releases(project):
    url = f"https://www.curseforge.com/api/v1/mods/{int(project)}/files?pageIndex=0&pageSize=50"
    with urlopen(Request(url, headers={"User-Agent": "Offhand-release-check"}), timeout=15) as response:
        if not response.geturl().startswith("https://"):
            raise ValueError("insecure redirect")
        data = response.read(1024 * 1024 + 1)
    if len(data) > 1024 * 1024:
        raise ValueError("large response")
    return json.loads(data)["data"]


def check(projects, fetch=releases):
    result = 0
    for name, record in sorted(projects.items()):
        try:
            rows = fetch(record["project"])
            channels = (1, 2) if record.get("includeBeta") is True else (1,)
            latest = max((r for r in rows if r.get("projectId") == record["project"]
                          and r.get("releaseType") in channels and 88568 in (r.get("gameVersionTypeIds") or [])
                          and not r.get("isEarlyAccessContent")), key=lambda r: (r["dateCreated"], r["id"]))
            current = int(latest["id"])
        except (OSError, ValueError, KeyError, TypeError, AttributeError):
            print(f"UNKNOWN {name} listing unavailable or no matching Forever release")
            result = 2
            continue
        if current != record["file"]:
            print(f"REVIEW {name} {record['file']} -> {current} (project {record['project']})")
            result = max(result, 1)
        else:
            print(f"UNCHANGED {name} {current}")
    return result if projects else 2


if __name__ == "__main__":
    sys.exit(check(json.loads(PROJECTS.read_text(encoding="utf-8"))))
