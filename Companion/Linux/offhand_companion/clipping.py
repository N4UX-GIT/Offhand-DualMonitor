"""Use the X bounding shape to keep gaps in custom layouts visible and clickable."""
from .window import X11


def rectangles(plan, outer):
    regions = [plan.game] + ([r for _, r in plan.regions.values()] if plan.regions else [plan.workspace_rect])
    return [(int(plan.content.x-outer.x+r.x), int(plan.content.bottom-outer.y-r.y-r.height), r.width, r.height)
            for r in regions]


def owned(wid):
    from .window import _with_x
    return bool(_with_x(lambda x: x.words(x.window(wid), "_OFFHAND_REGION", x.Xatom.CARDINAL), []))


def snapshot(wid):
    if not owned(wid):
        return None
    from Xlib.ext import shape
    with X11() as x:
        w = x.window(wid)
        rows = w.shape_get_rectangles(shape.SK.Bounding).rectangles
        return [(r.x, r.y, r.width, r.height) for r in rows]


def apply(wid, rects=None):
    try:
        _apply(wid, rects)
    except Exception as e:
        raise ValueError("Could not change WoW's X11 region: " + str(e)) from e


def _apply(wid, rects=None):
    from Xlib.ext import shape
    with X11() as x:
        w = x.window(wid)
        marker = x.atom("_OFFHAND_REGION")
        prior = w.get_full_property(marker, x.Xatom.CARDINAL)
        if prior is None and rects is None:
            return
        if not x.d.has_extension("SHAPE"):
            raise ValueError("This session does not expose X11 window clipping.")
        def current():
            rows = w.shape_get_rectangles(shape.SK.Bounding).rectangles
            return [int(v) & 0xffffffff for r in rows for v in (r.x, r.y, r.width, r.height)]
        if prior is not None and list(prior.value) != current():
            w.delete_property(marker)
            if rects is not None:
                raise ValueError("WoW changed its own window region. Restore and try again.")
            return
        if rects is None:
            w.shape_mask(shape.SO.Set, shape.SK.Bounding, 0, 0, x.X.NONE)
            w.delete_property(marker)
        else:
            if prior is None and w.shape_query_extents().bounding_shaped:
                raise ValueError("WoW already owns a custom window shape.")
            w.shape_rectangles(shape.SO.Set, shape.SK.Bounding, x.X.Unsorted, 0, 0, rects)
            if not w.shape_query_extents().bounding_shaped:
                raise ValueError("The compositor did not accept the requested window region.")
            w.change_property(marker, x.Xatom.CARDINAL, 32, current())
        x.d.sync()
