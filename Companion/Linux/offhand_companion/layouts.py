"""Named, monitor-local workspace plans shared by the editor and placement code."""
import re
import uuid

from .geometry import PlanError, Rect, SpanPlan, pixel_rect


def title(value):
    if not isinstance(value, str) or not 1 <= len(value.strip()) <= 64 or not value.isprintable():
        raise PlanError("Give the plan a printable name of 1 to 64 characters.")
    return value.strip()


def resolve(doc, displays, frame=None):
    if not isinstance(doc, dict) or doc.get("version") != 1:
        raise PlanError("Unsupported workspace plan version.")
    name = title(doc.get("name"))
    uid = doc.get("id")
    if not isinstance(uid, str) or not re.fullmatch("[a-f0-9]{32}", uid):
        raise PlanError("Invalid workspace plan ID.")
    outputs = {d.output: d for d in displays}
    used = {}
    sizes = doc.get("sizes", {})
    if not isinstance(sizes, dict):
        raise PlanError("Invalid saved monitor resolutions.")

    def region(row, min_width):
        if not isinstance(row, list) or len(row) != 5 or not isinstance(row[0], str):
            raise PlanError("Each rectangle needs an output, x, y, width and height.")
        output, x, y, w, h = row
        d = outputs.get(output)
        if d is None:
            raise PlanError("Reconnect display " + output + " or edit the plan.")
        if output in sizes and sizes[output] != [d.frame.width, d.frame.height]:
            raise PlanError("Resolution changed on " + output + ". Review the rectangles and save again.")
        if any(type(i) is not int for i in row[1:]) or min(x, y) < 0 or w < min_width or h < 600:
            raise PlanError("Invalid rectangle. Minimum size is %d by 600 pixels." % min_width)
        if x+w > d.frame.width or y+h > d.frame.height:
            raise PlanError("Rectangle extends beyond " + output)
        used[output] = d
        return d, Rect(d.frame.x + x, d.frame.y + y, w, h)

    main, game = region(doc.get("game"), 960)
    entries = doc.get("workspaces")
    if not isinstance(entries, dict) or not 1 <= len(entries) <= 3:
        raise PlanError("Choose one to three workspace regions.")
    regions = {}
    visible = [game]
    for key, row in entries.items():
        if not re.fullmatch(r"[A-Za-z0-9_-]{1,32}", key) or key == "game":
            raise PlanError("Invalid workspace ID.")
        d, rect = region(row, 480)
        if any(rect.intersection(r) for r in visible):
            raise PlanError("Workspace and game areas must be separate.")
        visible.append(rect)
        regions[key] = (d, rect)
    primary = doc.get("primary")
    if not isinstance(primary, str) or primary not in regions:
        raise PlanError("Choose a primary workspace from this plan.")
    bounds = Rect.union(visible)
    if max(bounds.width, bounds.height) > 16384 or bounds.area > game.area * 4:
        raise PlanError("The combined window exceeds the addon's supported dimensions.")
    if frame is not None and bounds != frame:
        raise PlanError("Custom regions require exact placement. Restore or revise the plan.")
    ds = list(used.values())
    for i, d in enumerate(ds):
        if any(d.frame.intersection(other.frame) for other in ds[:i]):
            raise PlanError("Mirrored displays cannot have separate workspace roles.")
    work, r = regions[primary]
    p = SpanPlan(main, work, bounds, bounds, 0, int(bounds.width), int(bounds.height),
                 pixel_rect(game, bounds), pixel_rect(r, bounds), mode="CUSTOM_REGIONS")
    p.schema = 2 if len(ds) == len(visible) and game == main.frame else 3
    p.regions = {k: (d, pixel_rect(rect, bounds)) for k, (d, rect) in regions.items()}
    p.primary_region = primary
    p.profile_id, p.profile_name = uid, name
    return p


def save(settings, name, document, displays):
    name = title(name)
    if not isinstance(document, dict):
        raise PlanError("The plan must be a JSON object.")
    previous = settings.profiles.get(name, {})
    doc = dict(document, name=name, version=1, id=previous.get("id") or uuid.uuid4().hex, sizes={})
    p = resolve(doc, displays)
    doc["sizes"] = {d.output: [int(d.frame.width), int(d.frame.height)] for d in p.displays}
    settings.profiles[name] = doc
    settings.active_profile = name
    settings.layout = "regions"
    settings.auto_span = False
    settings.save()
