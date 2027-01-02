"""Opens the Companion's window for a few seconds (the styles, both tabs, the dialogs) and fails on any error.
Run with a display, e.g.: xvfb-run -a python3 tests/gui-smoke.py [/usr/lib/offhand-companion]"""
import os
import sys
import traceback

sys.path.insert(0, sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), ".."))
os.environ.setdefault("GTK_A11Y", "none")
from gi.repository import GLib  # noqa: E402

from offhand_companion import gui  # noqa: E402
import gi  # noqa: E402
from gi.repository import Gtk  # noqa: E402  (version 4, required by gui)

errors = []
_hook = sys.excepthook
sys.excepthook = lambda *e: (errors.append(e), traceback.print_exception(*e))

app = gui.App()


def check_mark(dialog):
    """A ticked box shows a green check mark, whatever the theme (Yaru draws its own mark as a picture, which the
    Companion's styling once switched off). Reads the rendered pixels where GTK can hand them over (4.10+)."""
    try:
        gi.require_version("Gdk", "4.0")
        from gi.repository import Gdk
        if hasattr(Gdk, "TextureDownloader"):
            check = dialog.use_check
            w, h = check.get_width(), check.get_height()
            snap = Gtk.Snapshot.new()
            Gtk.WidgetPaintable.new(check).snapshot(snap, w, h)
            texture = dialog.get_native().get_renderer().render_texture(snap.to_node(), None)
            down = Gdk.TextureDownloader.new(texture)
            down.set_format(Gdk.MemoryFormat.R8G8B8A8)
            data, stride = down.download_bytes()
            data = data.get_data()
            green = 0
            for y in range(texture.get_height()):
                for x in range(min(40, texture.get_width())):      # the box sits at the left
                    r, g, b, a = data[y * stride + 4 * x: y * stride + 4 * x + 4]
                    if a > 128 and g > 150 and r < 140 and b < 170 and g > r + 40:
                        green += 1
            assert green >= 6, "no green check mark in the ticked box (%d green pixels)" % green
            print("ticked box: green check mark (%d green pixels)" % green)
        else:
            print("ticked box: pixels not checked (GTK older than 4.10)")
    except Exception:  # noqa: BLE001
        errors.append(sys.exc_info())
        traceback.print_exc()
    return False


def exercise():
    try:
        win = app.props.active_window
        assert win.version_label.get_text().endswith("Crafted by N4UX. Linux by Abysmal Kabal.")
        win.show_tab(True)
        win.show_tab(False)
        from offhand_companion.geometry import Display, Rect
        from unittest.mock import patch
        win.displays = [Display(1, "A", Rect(0, 0, 1900, 1080)), Display(2, "B", Rect(1900, 0, 1700, 1080))]
        with patch.object(gui.core.Settings, "save") as save, patch.object(gui.core, "span") as span:
            win.fill_configuration()
            win.refresh_status()
            assert win.setup_map.get_visible() and win.swap_button.get_sensitive()
            assert win.preview_summary.get_text() == "Game on Display 1 · Workspace on Display 2"
            win.swap_button.emit("clicked")
            assert win.preview_summary.get_text() == "Game on Display 2 · Workspace on Display 1"
            assert save.called and not span.called
            win.swap_button.emit("clicked")
            win.settings = gui.core.Settings.load()
        win.refresh(True)
        win.status_card.set_expanded(True)
        for visible in (False, True):
            win.span_guidance.toggle.emit("clicked")
            assert win.span_guidance.body.get_visible() == visible
        from offhand_companion import advanced_ui
        advanced_ui.open_tools(win).close()
        dialog = gui.LayoutDialog(win)
        dialog.present()
        # the custom layout's tick box is there and visible (with its own border, not the theme's)
        assert dialog.use_check.get_visible() and dialog.use_check.get_label() == "Use this layout"
        assert ".offhand checkbutton check:checked" in gui.CSS
        dialog.use_check.set_active(True)
        GLib.timeout_add(600, check_mark, dialog)
        help_dialog = gui.HelpDialog(win)
        assert help_dialog.support_link.get_uri() == "https://www.offhandwow.com/support.html"
        help_dialog.present()
        win.refresh(True)
        # the update button: green with what's newer, back to normal when nothing is
        win.show_updates({"companion": "v99.0.0", "addon": ("2.1.5-beta.99", "https://example.invalid")})
        assert win.update_button.get_label() == "Update Available" and win.update_button.has_css_class("update")
        assert "Companion v99.0.0" in win.update_button.get_tooltip_text()
        win.show_updates({"companion": None, "addon": None})
        assert win.update_button.get_label() == "Check for Updates" and not win.update_button.has_css_class("update")
    except Exception:  # noqa: BLE001
        errors.append(sys.exc_info())
        traceback.print_exc()
    GLib.timeout_add(1500, app.quit)
    return False


GLib.timeout_add(1500, exercise)
app.run([])
if errors:
    sys.exit(1)
print("window opens: both tabs, the layout and help dialogs, the update button")
