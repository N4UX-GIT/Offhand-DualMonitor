"""The window (GTK 4), laid out and coloured as N4UX's Windows Offhand Companion and the Mac Companion built from
it: the header, Setup and Advanced tabs, System Status, Configuration, Display Diagnostics, the Activity Log and
the footer, in obsidian black, forged-iron cards, burnished gold borders and Warcraft gold headings."""
from __future__ import annotations

import os
from dataclasses import replace
import subprocess
import threading

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Gdk", "4.0")
from gi.repository import Gdk, Gio, GLib, Gtk  # noqa: E402

from . import __version__, addon, core, displays, helper, window  # noqa: E402
from .geometry import PlanError, Rect, partial_problem  # noqa: E402

APP_ID = "com.offhand.LinuxCompanion"
WEBSITE = "https://www.offhandwow.com/"
DISCORD = "https://discord.gg/J2P3SM6pAY"
CURSEFORGE = "https://www.curseforge.com/wow/addons/offhand"
METHODS = [("auto", "Automatic"), ("borderless", "Borderless window"),
           ("fullscreen", "Full screen over the displays"), ("kwin", "KWin script (KDE)")]
ICON_PATHS = ["/usr/share/icons/hicolor/256x256/apps/offhand-companion.png",
              os.path.expanduser("~/.local/share/icons/hicolor/256x256/apps/offhand-companion.png"),
              os.path.join(os.path.dirname(__file__), "..", "packaging", "offhand-companion.png")]
GUIDE_PATHS = ["/usr/share/doc/offhand-companion/GETTING_STARTED.md",
               os.path.join(os.path.dirname(__file__), "..", "docs", "GETTING_STARTED.md")]


def rgb(r, g, b):
    return (r / 255.0, g / 255.0, b / 255.0)


# The Mac Companion's Theme (taken from the Windows Companion's colours)
GAME_AREA = rgb(55, 105, 74)          # the game in N4UX's layout diagrams
WORKSPACE_AREA = rgb(175, 130, 44)    # the workspace in N4UX's layout diagrams
FIELD = rgb(28, 28, 34)
BORDER = rgb(145, 115, 55)
BORDER_DIM = rgb(65, 52, 28)
TEXT = rgb(235, 230, 215)

CSS = """
window.offhand, window.offhand > * { background-color: #0c0c0e; color: #ebe6d7; }
.offhand label { color: #ebe6d7; }
.header { background-color: #0f0f12; border-bottom: 2px solid #917337; padding: 10px 14px; }
.title { font-family: Georgia, "DejaVu Serif", serif; font-weight: bold; font-size: 22px; }
.offhand label.title { color: #f0b836; }
.tagline { font-weight: bold; font-size: 12px; }
.offhand label.subtitle { color: #b9913c; font-size: 11px; }
.offhand label.version { color: #9b9182; font-style: italic; font-size: 10px; }
.card { background-color: #141418; border: 1px solid #41341c; padding: 12px 14px; }
.offhand label.card-title { color: #f0b836; font-weight: bold; font-size: 12px; }
.offhand label.muted { color: #9b9182; }
.offhand label.amber { color: #f0b937; }
.offhand label.dot-good { color: #48cc78; }
.offhand label.dot-attention { color: #f0b937; }
.offhand label.dot-idle { color: #9b9182; }
.field { background-color: #1c1c22; padding: 6px 8px; }
.small { font-size: 11px; }
.offhand button {
  background-color: #1c1c22; background-image: none; color: #ebe6d7; border: 1px solid #917337;
  border-radius: 0; box-shadow: none; text-shadow: none; font-weight: 600; padding: 4px 12px; min-height: 22px; }
.offhand button:hover { background-color: #26262d; }
.offhand button:active { background-color: #453920; }
.offhand button.primary { background-color: #241e14; border: 2px solid #f0b836; font-weight: bold; }
.offhand button.primary label { color: #ffd750; font-weight: bold; }
.offhand button.quiet { border-color: #41341c; }
.offhand button.quiet label { color: #9b9182; }
.offhand button.danger { background-color: #2c1010; border-color: #8c2d2d; }
.offhand button.danger label { color: #eb8282; }
.offhand button.update { background-color: #12261a; border: 2px solid #48cc78; }
.offhand button.update label { color: #7ee2a3; font-weight: bold; }
.offhand button.tab { background-color: #1c1c22; border-color: #41341c; font-weight: bold; min-height: 28px; }
.offhand button.tab label { color: #9b9182; font-weight: bold; }
.offhand button.tab.selected { background-color: #141418; border-color: #917337; border-bottom: 3px solid #f0b836; }
.offhand button.tab.selected label { color: #ebe6d7; }
.offhand button.link-button { min-height: 20px; font-size: 11px; }
.offhand button.help { font-family: Georgia, "DejaVu Serif", serif; font-size: 18px; min-width: 22px; }
.offhand dropdown > button, .offhand spinbutton, .offhand entry {
  background-color: #1c1c22; background-image: none; color: #ebe6d7; border: 1px solid #41341c;
  border-radius: 0; box-shadow: none; }
.offhand .stepper button { min-width: 30px; padding: 2px 6px; border-color: #41341c; }
.offhand .stepper entry { border-left: none; border-right: none; min-width: 0; }
.offhand popover > contents { background-color: #141418; color: #ebe6d7; border: 1px solid #917337; }
.offhand checkbutton check { border-radius: 0; min-width: 16px; min-height: 16px; background-color: #1c1c22;
  background-image: none; border: 1px solid #917337; box-shadow: none; -gtk-icon-source: none; }
.offhand checkbutton check:checked { background-color: #1c1c22; border-color: #917337; color: #48cc78;
  -gtk-icon-source: -gtk-icontheme("object-select-symbolic"); -gtk-icon-size: 14px; }
.offhand checkbutton:hover check { border-color: #f0b836; }
.offhand checkbutton label { color: #ebe6d7; }
.offhand textview.log, .offhand textview.log > text { background-color: #08080a; color: #c3beaf;
  font-family: monospace; font-size: 10px; }
.offhand scrolledwindow.log { border: 1px solid #41341c; }
.offhand label.dialog-step { color: #f0b836; font-weight: bold; font-size: 14px; }
"""


def install_css():
    provider = Gtk.CssProvider()
    if hasattr(provider, "load_from_string"):            # GTK 4.12 and later
        provider.load_from_string(CSS)
    else:                                                # Debian 12 (GTK 4.8)
        try:
            provider.load_from_data(CSS.encode("utf-8"))
        except TypeError:
            provider.load_from_data(CSS, -1)
    Gtk.StyleContext.add_provider_for_display(Gdk.Display.get_default(), provider,
                                              Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
    settings = Gtk.Settings.get_default()
    if settings is None:
        return
    scheme = getattr(Gtk, "InterfaceColorScheme", None)
    if scheme is not None and settings.find_property("gtk-interface-color-scheme") is not None:   # GTK 4.20+
        settings.set_property("gtk-interface-color-scheme", scheme.DARK)
    else:
        settings.set_property("gtk-application-prefer-dark-theme", True)


# --- small building blocks -----------------------------------------------------------------------------------

def label(text="", css=(), xalign=0.0, wrap=False, selectable=False):
    lab = Gtk.Label(label=text, xalign=xalign, wrap=wrap, selectable=selectable)
    if wrap:
        lab.set_max_width_chars(60)
    for c in css:
        lab.add_css_class(c)
    return lab


def header_version(addon_status) -> str:
    """Show the installed versions and project credits."""
    if addon_status is not None and addon_status.installed:
        addon_text = ("v" + addon_status.version) if addon_status.version else "found"
    else:
        addon_text = "not found"
    return "v%s for Linux | Addon: %s | Crafted by N4UX. Linux by Abysmal Kabal." % (__version__, addon_text)


UPDATE_TIP = ("Look for a newer Linux Companion release and install it: the download is checked against the release's "
              "checksums, system packages ask for your password, and the Companion restarts on the new version. "
              "A newer Offhand addon is installed into the selected WoW's AddOns folder the same way (with WoW "
              "closed). Also checked every few hours; the button turns green when either has a newer version.")
UPDATE_EVERY = 6 * 3600          # seconds between background checks (and one shortly after opening)


def button(text, kind=None, on_click=None, tooltip=None, height=30, fill=False):
    b = Gtk.Button(label=text, hexpand=fill)
    if kind:
        b.add_css_class(kind)
    b.set_size_request(-1, height)
    if tooltip:
        b.set_tooltip_text(tooltip)
    if on_click:
        b.connect("clicked", lambda *_: on_click())
    return b


class Stepper(Gtk.Box):
    """A number between its − and + buttons (GTK's spin button puts both after the number)."""

    def __init__(self, lo, hi, step, value, on_change=None):
        super().__init__(spacing=0)
        self.add_css_class("stepper")
        self.lo, self.hi, self.step, self.on_change = int(lo), int(hi), int(step), on_change
        self.minus = Gtk.Button(label="\u2212")
        chars = max(3, len(str(hi)))
        self.entry = Gtk.Entry(width_chars=chars, max_width_chars=chars, xalign=0.5)
        self.set_halign(Gtk.Align.START)
        self.entry.set_input_purpose(Gtk.InputPurpose.DIGITS)
        self.plus = Gtk.Button(label="+")
        for w in (self.minus, self.entry, self.plus):
            self.append(w)
        self.minus.connect("clicked", lambda *_: self.set_value(self.value - self.step))
        self.plus.connect("clicked", lambda *_: self.set_value(self.value + self.step))
        self.entry.connect("changed", self._typed)
        self.entry.connect("activate", lambda *_: self.set_value(self.value))
        focus = Gtk.EventControllerFocus()
        focus.connect("leave", lambda *_: self.set_value(self._parsed(self.value)))
        self.entry.add_controller(focus)
        self.value = None
        self.set_value(value, notify=False)

    def _parsed(self, fallback):
        try:
            return int(self.entry.get_text().replace(",", "").strip())
        except ValueError:
            return fallback

    def _typed(self, *_):
        v = self._parsed(None)
        if v is not None and self.lo <= v <= self.hi and v != self.value:
            self.value = v
            if self.on_change:
                self.on_change(v)

    def get_value(self):
        return self.value

    def set_value(self, v, notify=True):
        v = max(self.lo, min(self.hi, int(v)))
        changed = v != self.value
        self.value = v
        if self.entry.get_text() != str(v):
            self.entry.set_text(str(v))
        self.minus.set_sensitive(v > self.lo)
        self.plus.set_sensitive(v < self.hi)
        if notify and changed and self.on_change:
            self.on_change(v)


def open_uri(uri):
    try:
        Gio.AppInfo.launch_default_for_uri(uri, None)
    except GLib.Error:
        pass


class Card(Gtk.Box):
    """One of the Companion's cards: a gold uppercase title, an optional Hide/Show, and its content."""

    def __init__(self, title, collapsible=False, expanded=True):
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        self.add_css_class("card")
        head = Gtk.Box(spacing=10)
        head.append(label(title.upper(), ("card-title",)))
        self.summary = Gtk.Box(spacing=6, margin_start=20)
        head.append(self.summary)
        head.append(Gtk.Box(hexpand=True))                 # pushes Hide/Show to the right edge
        self.toggle = None
        if collapsible:
            self.toggle = button("Hide", height=22, on_click=lambda: self.set_expanded(not self.expanded))
            self.toggle.add_css_class("small")
            head.append(self.toggle)
        self.append(head)
        self.body = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        self.append(self.body)
        self.expanded = True
        self.set_expanded(expanded)

    def set_expanded(self, expanded):
        self.expanded = expanded
        self.body.set_visible(expanded)
        self.summary.set_visible(not expanded)
        if self.toggle:
            self.toggle.set_label("Hide" if expanded else "Show")


def status_dot(level):
    return label("●", ("dot-" + level,))


def set_dot(dot, level):
    for c in ("dot-good", "dot-attention", "dot-idle"):
        dot.remove_css_class(c)
    dot.add_css_class("dot-" + level)


def draw_areas(cr, width, height, areas, numbers=True):
    """The displays as N4UX's layout diagrams draw them: game green, workspace gold, free desktop unfilled."""
    if not areas:
        return
    box = Rect.union([a[0] for a in areas])
    if box.width <= 0 or box.height <= 0:
        return
    k = min((width - 8) / box.width, (height - 8) / box.height)
    ox = (width - box.width * k) / 2
    oy = (height - box.height * k) / 2
    for rect, kind, d in areas:
        x, y = ox + (rect.x - box.x) * k, oy + (rect.y - box.y) * k
        w, h = rect.width * k, rect.height * k
        if kind == "free":
            cr.set_source_rgb(*BORDER_DIM)
            cr.set_line_width(1)
            cr.rectangle(x + 1.5, y + 1.5, max(1, w - 3), max(1, h - 3))
            cr.stroke()
            continue
        cr.set_source_rgb(*(GAME_AREA if kind == "game" else WORKSPACE_AREA if kind == "workspace" else FIELD))
        cr.rectangle(x + 1, y + 1, max(1, w - 2), max(1, h - 2))
        cr.fill()
        cr.set_source_rgb(*(BORDER if kind in ("game", "workspace") else BORDER_DIM))
        cr.set_line_width(1)
        cr.rectangle(x + 1.5, y + 1.5, max(1, w - 3), max(1, h - 3))
        cr.stroke()
        lines = ["Display %d" % d.number] if numbers else []
        lines.append({"game": "Mainhand (game)" if numbers else "Game",
                      "workspace": "Offhand workspace" if numbers else "Workspace"}.get(kind, ""))
        if kind == "other":
            lines.append("%d×%d" % (rect.width, rect.height))
        lines = [t for t in lines if t]
        cr.set_source_rgb(*TEXT)
        cr.select_font_face("Sans", 0, 1)
        size = max(7.0, min(11.0, h / 6))
        total = len(lines) * (size + 3)
        for i, text in enumerate(lines):
            cr.set_font_size(size)
            ext = cr.text_extents(text)
            if ext.width > w - 6 and ext.width > 0:
                cr.set_font_size(max(6.0, size * (w - 6) / ext.width))
                ext = cr.text_extents(text)
            cr.move_to(x + (w - ext.width) / 2, y + (h - total) / 2 + (i + 1) * (size + 3) - 2)
            cr.show_text(text)


GOLD = rgb(240, 184, 54)
GOLD_BRIGHT = rgb(255, 215, 80)
MUTED_RGB = rgb(155, 145, 130)


def _centered(cr, text, cx, y, size, color, width, serif=False):
    """One line of text centred on cx, shrunk to fit width."""
    cr.select_font_face("Georgia" if serif else "Sans", 0, 1)
    cr.set_font_size(size)
    ext = cr.text_extents(text)
    if ext.width > width and ext.width > 0:
        cr.set_font_size(max(8.0, size * width / ext.width))
        ext = cr.text_extents(text)
    cr.set_source_rgb(*color)
    cr.move_to(cx - ext.width / 2 - ext.x_bearing, y)
    cr.show_text(text)


def draw_identify(cr, width, height, d, own, number):
    """One screen of Identify Displays: the game and workspace areas where they really are, labelled."""
    cr.set_source_rgb(*rgb(12, 12, 14))
    cr.paint()
    if d is None or not own:
        _centered(cr, "DISPLAY %d" % (d.number if d else number), width / 2, height / 2 - 10, 64, GOLD_BRIGHT,
                  width - 40, serif=True)
        _centered(cr, "Not in the span", width / 2, height / 2 + 40, 30, TEXT, width - 40)
    else:
        sx, sy = width / d.frame.width, height / d.frame.height
        for r, kind in own:
            x, y = (r.x - d.frame.x) * sx, (r.y - d.frame.y) * sy
            w, h = r.width * sx, r.height * sy
            cx, cy = x + w / 2, y + h / 2
            size = "%d \u00d7 %d" % (r.width, r.height)
            if kind == "free":
                cr.set_source_rgb(*BORDER_DIM)
                cr.set_line_width(2)
                cr.set_dash([10, 8])
                cr.rectangle(x + 6, y + 6, w - 12, h - 12)
                cr.stroke()
                cr.set_dash([])
                _centered(cr, "Free desktop", cx, cy, 26, MUTED_RGB, w - 30)
                _centered(cr, size, cx, cy + 34, 18, MUTED_RGB, w - 30)
                continue
            fill = GAME_AREA if kind == "game" else WORKSPACE_AREA if kind == "workspace" else FIELD
            cr.set_source_rgba(fill[0], fill[1], fill[2], 0.45)
            cr.rectangle(x, y, w, h)
            cr.fill()
            cr.set_source_rgb(*(GOLD if kind in ("game", "workspace") else BORDER_DIM))
            cr.set_line_width(4)
            cr.rectangle(x + 2, y + 2, w - 4, h - 4)
            cr.stroke()
            title, role = {"game": ("MAINHAND", "Game"), "workspace": ("OFFHAND", "Workspace")}.get(
                kind, ("DISPLAY %d" % d.number, "Not in the span"))
            _centered(cr, title, cx, cy - 6, 64, GOLD_BRIGHT, w - 40, serif=True)
            _centered(cr, role, cx, cy + 42, 30, TEXT, w - 40)
            _centered(cr, size, cx, cy + 76, 19, TEXT, w - 40)
        _centered(cr, "DISPLAY %d \u2022 %s \u2022 %d \u00d7 %d" % (d.number, d.name or d.output, d.frame.width,
                                                                  d.frame.height), width / 2, 40, 20, GOLD, width - 40)
    _centered(cr, "Closes automatically \u2022 Click to close now", width / 2, height - 40, 13, GOLD, width - 40)


# --- the window -----------------------------------------------------------------------------------------------

class Companion(Gtk.ApplicationWindow):
    def __init__(self, app):
        super().__init__(application=app, title="Offhand Companion " + __version__)
        self.add_css_class("offhand")
        self.set_default_size(548, -1)
        self.set_resizable(False)
        self.settings = core.Settings.load()
        self.displays = []
        self.checks = {}
        self.main_choices = []
        self.folder, self.addon_status, self.wid = None, None, None
        self.folder_issue = "Choose the installed WoW folder."
        self.busy = False
        self.trial_open = False
        self.updating = False
        self.updating_app = False
        self.ticks = 0
        self.log_size = -1
        self.lock = core.single_watcher_lock()
        self.watcher = core.Watcher(lambda: self.settings, say=self.say, do_span=self.span_in_background)

        root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        self.set_child(root)
        root.append(self.build_header())
        page = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12, margin_top=16, margin_bottom=16,
                       margin_start=16, margin_end=16)
        page_scroll = Gtk.ScrolledWindow()
        page_scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        page_scroll.set_propagate_natural_height(True)
        monitors = self.get_display().get_monitors()
        if monitors.get_n_items():
            shortest = min(monitors.get_item(i).get_geometry().height for i in range(monitors.get_n_items()))
            page_scroll.set_max_content_height(max(240, shortest - 160))
        page_scroll.set_child(page)
        root.append(page_scroll)

        tabs = Gtk.Box(spacing=12, homogeneous=True)
        self.tab_setup = button("Setup", "tab", lambda: self.show_tab(False), height=32)
        self.tab_advanced = button("Advanced", "tab", lambda: self.show_tab(True), height=32)
        tabs.append(self.tab_setup)
        tabs.append(self.tab_advanced)
        page.append(tabs)

        self.setup_page = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        self.setup_page.append(self.build_actions())
        self.action_feedback = label("", wrap=True)
        self.action_feedback.set_max_width_chars(64)
        self.action_feedback.set_visible(False)
        self.setup_page.append(self.action_feedback)
        self.span_guidance = Card("Span guidance", collapsible=True)
        self.span_guidance.body.append(label("In WoW, type /offhand guide and choose Use Companion. Check the "
                                            "preview, then try Test WoW Span for 20 seconds or use Span WoW Now. "
                                            "Reload when prompted and confirm Mainhand. On supported Forever setups, "
                                            "choose Confirm & open map to try your workspace.", wrap=True))
        self.span_guidance.body.append(label("Login, character selection and loading screens fill the WoW window. "
                                            "In the world, your character should be centered on Mainhand.", wrap=True))
        self.span_guidance.body.append(label("Blurry image? Click Restore Window, set WoW's display mode to "
                                            "Windowed, then click Span WoW Now.", wrap=True))
        self.setup_page.append(self.build_status())
        self.setup_page.append(self.build_configuration())
        self.setup_page.append(self.span_guidance)
        page.append(self.setup_page)

        self.advanced_page = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        self.advanced_page.append(self.build_startup())
        from . import advanced_ui
        self.advanced_page.append(button("Clients, workspace plans and recovery…", on_click=lambda: advanced_ui.open_tools(self)))
        self.advanced_page.append(self.build_diagnostics())
        self.advanced_page.append(self.build_log())
        page.append(self.advanced_page)

        page.append(self.build_footer())
        self.show_tab(False)

        sess = window.session()
        self.say("Offhand Companion %s for Linux started (%s)." % (__version__, sess.label))
        need = window.missing_tools()
        if need:
            self.say("Missing packages: %s (install: %s)." % (", ".join(need), " ".join(need)))
        if self.lock is None:
            self.say("The background watcher is running and handles auto-span; this window shows its activity. "
                     "Exit Companion stops both.")
        self.refresh(True)
        self.refresh_log()
        GLib.timeout_add_seconds(2, self.on_timer)
        self.found_updates = {"companion": None, "addon": None}
        GLib.timeout_add_seconds(30, lambda: self.scan_updates() and False)     # once, soon after opening
        GLib.timeout_add_seconds(UPDATE_EVERY, self.scan_updates)

    # --- header and tabs ---

    def build_header(self):
        head = Gtk.Box(spacing=14)
        head.add_css_class("header")
        for p in ICON_PATHS:
            if os.path.exists(p):
                logo = Gtk.Image.new_from_file(p)
                logo.set_pixel_size(74)
                logo.set_valign(Gtk.Align.START)
                head.append(logo)
                break
        text = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3, hexpand=True)
        text.append(label("OFFHAND", ("title",)))
        text.append(label("Dual-Wield Your Monitors", ("tagline",)))
        text.append(label("Multi-Monitor Companion for World of Warcraft", ("subtitle",)))
        self.version_label = label(header_version(None), ("version",))
        text.append(self.version_label)
        links = Gtk.Box(spacing=8, margin_top=4)
        for name, uri in (("Website", WEBSITE), ("Discord", DISCORD), ("CurseForge", CURSEFORGE)):
            links.append(button(name, "link-button", lambda u=uri: open_uri(u), height=25))
        text.append(links)
        head.append(text)
        helpb = button("?", "primary", self.show_help, tooltip="Companion Help and Setup Guide", height=34)
        helpb.add_css_class("help")
        helpb.set_valign(Gtk.Align.START)
        head.append(helpb)
        return head

    def show_tab(self, advanced):
        self.setup_page.set_visible(not advanced)
        self.advanced_page.set_visible(advanced)
        for b, on in ((self.tab_setup, not advanced), (self.tab_advanced, advanced)):
            if on:
                b.add_css_class("selected")
            else:
                b.remove_css_class("selected")

    # --- Setup tab ---

    def build_actions(self):
        row = Gtk.Box(spacing=12, homogeneous=True)
        self.span_button = button("Span WoW Now", "primary", lambda: self.run_job(core.span), height=44, fill=True,
                                  tooltip="Move the WoW window to the selected display layout. Then type /reload "
                                          "in WoW to load the layout in Offhand.")
        row.append(self.span_button)
        row.append(button("Test WoW Span", None, self.test_span, height=44, fill=True,
                          tooltip="Try this window for 20 seconds. Keep writes the addon layout. Undo restores the window."))
        row.append(button("Restore Window", None, lambda: self.run_job(core.restore), height=44, fill=True,
                          tooltip="Restore your previous layout file and return WoW to a normal window where "
                                  "it was."))
        return row

    def build_status(self):
        self.status_card = Card("System Status", collapsible=True, expanded=False)
        self.summary_dot = status_dot("idle")
        self.summary_text = label("", ("muted",))
        self.summary_text.set_ellipsize(3)               # Pango.EllipsizeMode.END
        self.status_card.summary.append(self.summary_dot)
        self.status_card.summary.append(self.summary_text)
        self.status_rows = {}
        for key in ("wow", "addon", "layout", "watcher"):
            row = Gtk.Box(spacing=8)
            dot = status_dot("idle")
            dot.set_valign(Gtk.Align.START)
            text = label("", wrap=True)
            text.set_hexpand(True)
            row.append(dot)
            row.append(text)
            self.status_rows[key] = (row, dot, text)
            self.status_card.body.append(row)
        choose = button("Choose Folder…", None, self.choose_folder, height=22)
        choose.add_css_class("small")
        choose.set_valign(Gtk.Align.START)
        self.status_rows["addon"][0].append(choose)
        return self.status_card

    def build_configuration(self):
        card = Card("Configuration", collapsible=True, expanded=True)
        self.setup_map = self.display_preview()
        card.body.append(self.setup_map)
        self.preview_summary = label("", ("small",), wrap=True)
        card.body.append(self.preview_summary)
        cols = Gtk.Box(spacing=14, homogeneous=True)
        left = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        left.append(label("Span displays"))
        self.display_checks_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        self.display_checks_box.add_css_class("field")
        self.display_checks_box.set_size_request(-1, 86)
        self.display_checks_box.set_tooltip_text("Select the two displays WoW's window should cover, or one "
                                                 "super-ultrawide with the single-display split.")
        display_scroll = Gtk.ScrolledWindow()
        display_scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        display_scroll.set_propagate_natural_height(True)
        display_scroll.set_max_content_height(128)
        display_scroll.set_child(self.display_checks_box)
        left.append(display_scroll)
        left.append(button("Identify Displays", None, self.identify, fill=True,
                           tooltip="Label every connected screen with the same Display number and role Offhand uses."))
        self.split_check = Gtk.CheckButton(label="Single-display 32:9 split")
        self.split_check.set_tooltip_text("One super-ultrawide: the game on one half, the workspace on the other.")
        self.split_check.connect("toggled", self.on_split_toggled)
        left.append(self.split_check)
        self.side_row = Gtk.Box(spacing=10)
        self.side_row.append(label("Game side"))
        self.side_pick = Gtk.DropDown.new_from_strings(["Right", "Left"])
        self.side_pick.set_hexpand(True)
        self.side_pick.connect("notify::selected", self.on_side)
        self.side_row.append(self.side_pick)
        left.append(self.side_row)

        right = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        right.append(label("Mainhand (game)"))
        self.main_pick = Gtk.DropDown()
        self.main_pick.set_tooltip_text("The display with the 3D game view and Blizzard's combat UI. The other "
                                        "selected display becomes the Offhand workspace.")
        self.main_pick.connect("notify::selected", self.on_mainhand)
        right.append(self.main_pick)
        self.swap_button = button("Swap screens", on_click=self.swap_screens, fill=True,
                                  tooltip="Exchange the game and workspace in the preview before spanning.")
        right.append(self.swap_button)
        self.config_problem = label("", ("amber", "small"), wrap=True)
        right.append(self.config_problem)
        right.append(Gtk.Box(vexpand=True))
        self.layout_button = button("Workspace layout (standard)…", None, self.show_layout_dialog, fill=True,
                                    tooltip="One monitor: let WoW cover only part of it, with the workspace and game "
                                            "widths you choose.")
        right.append(self.layout_button)
        cols.append(left)
        cols.append(right)
        card.body.append(cols)
        self.aim_check = Gtk.CheckButton(label="Align Gamepad Aim")
        self.aim_check.set_active(self.settings.controller_aim)
        self.aim_check.connect("toggled", self.on_aim)
        self.aim_note = label("", ("small", "amber"), wrap=True)
        card.body.append(self.aim_check)
        card.body.append(self.aim_note)
        return card

    # --- Advanced tab ---

    def build_startup(self):
        card = Card("Workspace and Startup")
        self.auto_check = Gtk.CheckButton(label="Auto-span WoW on launch")
        self.auto_check.set_active(self.settings.auto_span)
        self.auto_check.set_tooltip_text("When on, the Companion spans WoW each time it starts, and again when "
                                         "displays change. Span WoW Now stays available either way.")
        self.auto_check.connect("toggled", self.on_auto)
        card.body.append(self.auto_check)
        delay_row = Gtk.Box(spacing=10)
        delay_row.append(label("Auto-span delay (sec)"))
        self.delay_spin = Stepper(0, 60, 1, core.start_delay(self.settings), self.on_delay)
        self.delay_spin.set_tooltip_text("Wait time after WoW's window appears before spanning it (0–60 seconds).")
        delay_row.append(self.delay_spin)
        card.body.append(delay_row)
        self.login_check = Gtk.CheckButton(label="Start watching when I log in")
        self.login_check.set_active(core.autostart_enabled())
        self.login_check.set_tooltip_text("Keeps auto-span working with this window closed (a small background "
                                          "watcher that starts at login).")
        self.login_check.connect("toggled", self.on_login)
        card.body.append(self.login_check)
        method_row = Gtk.Box(spacing=10)
        method_row.append(label("Window placement"))
        self.method_pick = Gtk.DropDown.new_from_strings([m[1] for m in METHODS])
        self.method_pick.set_hexpand(True)
        keys = [m[0] for m in METHODS]
        self.method_pick.set_selected(keys.index(self.settings.method) if self.settings.method in keys else 0)
        self.method_pick.connect("notify::selected", self.on_method)
        method_row.append(self.method_pick)
        card.body.append(method_row)
        self.placement_note = label("", ("muted", "small"), wrap=True)
        card.body.append(self.placement_note)
        self.border_check = Gtk.CheckButton(label="Hide Wine's title bar and border just off the screen")
        self.border_check.set_active(self.settings.hide_wine_frame)
        self.border_check.connect("toggled", self.on_border)
        card.body.append(self.border_check)
        self.frame_label = label("", ("muted", "small"))
        card.body.append(self.frame_label)
        frame_row = Gtk.Box(spacing=8)
        frame_row.append(label("WoW's size after a span", ("small",)))
        frame_row.append(Gtk.Box(hexpand=True))
        self.frame_entry = Gtk.Entry(placeholder_text="5112x1406", width_chars=11)
        self.frame_entry.set_tooltip_text("WoW's size after a span, from /run print(GetPhysicalScreenSize()) in game.")
        frame_row.append(self.frame_entry)
        frame_row.append(button("Set", None, self.set_frame, height=26))
        frame_row.append(button("Forget", "quiet", self.forget_frame, height=26))
        card.body.append(frame_row)
        self.helper_label = label("", ("muted", "small"), wrap=True)
        card.body.append(self.helper_label)
        helper_row = Gtk.Box(spacing=8, homogeneous=True)
        helper_row.append(button("Set Up Frame Helper", None, lambda: self.run_job(core.helper_install),
                                 fill=True, height=26,
                                 tooltip="One click: takes the title bar and border off WoW's window from inside "
                                         "Wine and has Lutris start it with the game. Quit Lutris first."))
        helper_row.append(button("Remove Frame Helper", "quiet", lambda: self.run_job(core.helper_remove),
                                 fill=True, height=26))
        card.body.append(helper_row)
        self.bars_check = Gtk.CheckButton(label="Hide GNOME's dock and top bar while WoW runs")
        self.bars_check.set_active(self.settings.hide_bars_while_playing)
        self.bars_check.set_tooltip_text("For WoW's full height on GNOME with a custom layout over part of a display: "
                                         "they hide when WoW starts and come back when it closes. Two displays and "
                                         "the 32:9 split go full screen, which covers them anyway, so nothing is "
                                         "hidden there. Keep the app open or start watching at login; "
                                         "the top bar uses the Hide Top Bar extension.")
        self.bars_check.connect("toggled", self.on_bars)
        card.body.append(self.bars_check)
        card.body.append(label("Test your layout with Span WoW Now before turning on automatic spanning.",
                               ("muted", "small"), wrap=True))
        self.update_frame_label()
        return card

    def display_preview(self):
        area = Gtk.DrawingArea()
        area.set_content_height(130)
        area.set_draw_func(lambda a, cr, w, h: draw_areas(cr, w, h, core.layout_areas(self.settings, self.displays)))
        return area

    def build_diagnostics(self):
        card = Card("Display Diagnostics")
        self.map = self.display_preview()
        card.body.append(self.map)
        self.plan_text = label("", ("muted", "small"), wrap=True, selectable=True)
        card.body.append(self.plan_text)
        row = Gtk.Box(spacing=10, homogeneous=True)
        row.append(button("Display Troubleshooting", None, self.show_help, fill=True))
        row.append(button("Copy Display Diagnostics", None, self.copy_diagnostics, fill=True))
        card.body.append(row)
        row2 = Gtk.Box(spacing=10, homogeneous=True)
        row2.append(button("Write Layout From Window", None, lambda: self.run_job(core.write_from_window),
                           fill=True, tooltip="Write the layout from wherever WoW's window is now (when you "
                                              "placed it yourself)."))
        row2.append(button("Refresh Displays", None, lambda: self.refresh(True), fill=True))
        card.body.append(row2)
        return card

    def build_log(self):
        card = Card("Activity Log")
        scroller = Gtk.ScrolledWindow()
        scroller.add_css_class("log")
        scroller.set_size_request(-1, 140)
        self.log_view = Gtk.TextView(editable=False, cursor_visible=False, monospace=True,
                                     wrap_mode=Gtk.WrapMode.WORD_CHAR)
        self.log_view.add_css_class("log")
        self.log_view.set_left_margin(6)
        self.log_view.set_right_margin(6)
        scroller.set_child(self.log_view)
        self.log_scroller = scroller
        card.body.append(scroller)
        return card

    def build_footer(self):
        row = Gtk.Box(spacing=12, homogeneous=True, margin_top=4)
        row.append(button("Close Window", "quiet", self.close, fill=True,
                          tooltip="Close this window. With 'Start watching when I log in' on, the background "
                                  "watcher keeps auto-span working."))
        self.update_button = button("Check for Updates", None, self.check_updates, fill=True, tooltip=UPDATE_TIP)
        row.append(self.update_button)
        row.append(button("Exit Companion", "danger", self.exit_companion, fill=True,
                          tooltip="Stop watching (the background watcher too) and quit. WoW's window stays where it "
                                  "is. With 'Start watching when I log in' on, watching starts again at your next "
                                  "login."))
        return row

    # --- reading the state ---

    def say(self, text):
        core.log(text)
        GLib.idle_add(self.refresh_log)

    def refresh(self, displays_too=False, wid=False):
        self.ticks += 1
        if displays_too:
            self.displays = displays.current()
            self.fill_configuration()
        if displays_too or self.ticks % 15 == 1:
            self.refresh_folder()
        self.wid = core.find_client(self.settings) if wid is False else wid
        self.refresh_status()
        self.map.queue_draw()

    def refresh_folder(self):
        try:
            self.folder = core.wow_folder(self.settings)
            self.addon_status = addon.AddonInstall(self.folder).status()
        except core.Problem as e:
            self.folder_issue = str(e)
            self.folder, self.addon_status = None, None
        if hasattr(self, "version_label"):
            self.version_label.set_text(header_version(self.addon_status))
        if hasattr(self, "helper_label"):
            self.helper_label.set_text(helper.describe(helper.status(helper.prefix_of(self.folder or ""))))

    def refresh_status(self):
        lines = {}
        eligible = core.aim_supported(self.settings) and not core.splitting(self.settings, self.displays)
        self.aim_check.set_visible(eligible)
        self.aim_note.set_visible(eligible)
        if eligible:
            try:
                normal = core.preview(replace(self.settings, controller_aim=False), self.displays)
                self.aim_note.set_text(core.aim_cost(normal, core.aim_bounds(normal)) +
                                       " Try Test WoW Span before keeping this layout.")
                self.aim_check.set_sensitive(not self.busy)
            except (core.Problem, PlanError) as exc:
                self.aim_note.set_text(str(exc))
                self.aim_check.set_sensitive(not self.busy and self.settings.controller_aim)
        if self.wid is None:
            try:
                core.find_client(self.settings, strict=True)
            except window.MultipleWindows as exc:
                lines["wow"] = ("attention", str(exc))
            else:
                reason = window.missing_reason()
                lines["wow"] = ("idle", "WoW: Not running") if reason == window.NOT_RUNNING else ("attention", reason)
        else:
            lines["wow"] = ("good", "WoW: Running (window at %s)" % window.geometry(self.wid))
        st = self.addon_status
        if self.folder is None or st is None:
            lines["addon"] = ("attention", "Offhand addon: " + self.folder_issue)
        elif not st.installed:
            lines["addon"] = ("attention", "Offhand addon: not installed in this WoW folder")
        elif st.incompatibility:
            lines["addon"] = ("attention", st.incompatibility)
        elif not st.supports_dual_display:
            lines["addon"] = ("attention", "Offhand addon: %s is too old for the Companion's layout" % st.label)
        else:
            lines["addon"] = ("good", "Offhand addon: %s, ready\n%s" % (st.label, self.folder))
        try:
            p = core.preview(self.settings, self.displays)
            if p.regions:
                summary = "Game on Display %d · " % p.mainhand.number + ", ".join(
                    "%s on Display %d" % (key, d.number) for key, (d, _) in p.regions.items())
            elif p.split:
                summary = "Display %d · Game %s · Workspace %s" % (
                    p.mainhand.number, "left" if self.settings.game_on_left else "right",
                    "right" if self.settings.game_on_left else "left")
            else:
                summary = "Game on Display %d · Workspace on Display %d" % (p.mainhand.number, p.workspace.number)
            self.preview_summary.set_text(summary)
            self.swap_button.set_sensitive(not self.busy and not p.regions and not self.config_problem.get_visible())
            single = " (single display)" if p.split else ""
            lines["layout"] = ("good", "Selected display layout\nGame %d × %d • Workspace %d × %d%s"
                               % (p.game.width, p.game.height, p.workspace_rect.width, p.workspace_rect.height,
                                  single))
            self.plan_text.set_text(self.plan_summary(p) + ("\nWoW folder: " + self.folder if self.folder else ""))
        except (core.Problem, PlanError) as e:
            self.preview_summary.set_text(str(e))
            self.swap_button.set_sensitive(False)
            lines["layout"] = ("attention", "Selected display layout: " + str(e))
            self.plan_text.set_text(str(e))
        self.setup_map.queue_draw()
        if self.lock is None:
            lines["watcher"] = ("good", "Auto-span: the background watcher is handling it")
        elif self.settings.auto_span:
            lines["watcher"] = ("good", "Auto-span: on (%d s after WoW starts)" % core.start_delay(self.settings))
        else:
            lines["watcher"] = ("idle", "Auto-span: off")
        for key, (level, text) in lines.items():
            _, dot, lab = self.status_rows[key]
            set_dot(dot, level)
            lab.set_text(text)
        # Collapsed: the first thing needing attention, else whether WoW is running
        level, text = next(((lv, t) for lv, t in lines.values() if lv == "attention"), lines["wow"])
        set_dot(self.summary_dot, level)
        self.summary_text.set_text(text.split("\n")[0])

    def plan_summary(self, p):
        if p.regions:
            return "%s: %d workspace(s), primary %s. WoW %d × %d." % (
                p.profile_name, len(p.regions), p.primary_region, p.physical_width, p.physical_height)
        names = ", ".join("Display %d (%s)" % (d.number, d.output) for d in p.displays)
        return ("%s over %s: WoW %d × %d. Game %d,%d %d×%d; workspace %d,%d %d×%d. %s."
                % ("Single-display layout" if p.split else "Two displays", names,
                   p.physical_width, p.physical_height, p.game.x, p.game.y, p.game.width, p.game.height,
                   p.workspace_rect.x, p.workspace_rect.y, p.workspace_rect.width, p.workspace_rect.height,
                   window.session().label))

    def refresh_log(self):
        try:
            size = os.path.getsize(core.LOG_FILE)
        except OSError:
            return False
        if size == self.log_size:
            return False
        self.log_size = size
        try:
            with open(core.LOG_FILE, encoding="utf-8", errors="replace") as f:
                lines = f.readlines()[-200:]
        except OSError:
            return False
        self.log_view.get_buffer().set_text("".join(lines).rstrip("\n"))
        adj = self.log_scroller.get_vadjustment()
        GLib.idle_add(lambda: adj.set_value(adj.get_upper()) or False)
        return False

    def on_timer(self):
        with window.shared_connection():        # the check and the status refresh: one X connection, not ~10
            self.timer_step()
        return True

    def timer_step(self):
        wid, seen = False, None
        if self.lock is not None and not self.busy:
            try:
                self.watcher.tick()
                wid, seen = self.watcher.wid if self.settings.auto_span else False, self.watcher.last_displays
            except Exception as e:  # noqa: BLE001 - keep the timer alive whatever happens
                core.log("watcher: %s" % e)
        if seen is None:
            seen = displays.current(names=False)
        self.refresh(displays.signature(seen) != displays.signature(self.displays), wid)
        self.refresh_log()

    # --- Configuration: span displays, Mainhand, split ---

    def checked_outputs(self):
        ds = self.displays
        if self.settings.layout == "regions":
            try:
                return [d.output for d in core.preview(self.settings, ds).displays]
            except (PlanError, core.Problem):
                return []
        if not ds:
            return []
        if core.splitting(self.settings, ds):
            return [core.split_display(self.settings, ds)]
        main, work = core.chosen(self.settings, ds)
        return [o for o in (main, work) if o]

    def fill_configuration(self):
        self.updating = True
        while self.display_checks_box.get_first_child() is not None:
            self.display_checks_box.remove(self.display_checks_box.get_first_child())
        checked = self.checked_outputs()
        self.checks = {}
        for d in self.displays:
            cb = Gtk.CheckButton(label="Display %d: %d×%d%s" % (d.number, d.frame.width, d.frame.height,
                                                                     " (Primary)" if d.primary else ""))
            cb.set_tooltip_text(d.output + ((", " + d.name) if d.name else ""))
            cb.set_active(d.output in checked)
            cb.connect("toggled", self.on_display_toggled)
            self.checks[d.output] = cb
            self.display_checks_box.append(cb)
        self.update_placement_note()
        self.split_check.set_active(core.splitting(self.settings, self.displays))
        self.side_pick.set_selected(1 if self.settings.game_on_left else 0)
        self.fill_mainhand()
        self.updating = False
        self.update_config_state()

    def fill_mainhand(self):
        checked = set(self.checked_outputs())
        chosen_displays = [d for d in self.displays if d.output in checked]
        self.main_choices = [d.output for d in chosen_displays]
        self.main_pick.set_model(Gtk.StringList.new(["Display %d — %d×%d" % (d.number, d.frame.width,
                                                                                       d.frame.height)
                                                     for d in chosen_displays]))
        if not self.displays:
            return
        main = (core.split_display(self.settings, self.displays) if core.splitting(self.settings, self.displays)
                else core.chosen(self.settings, self.displays)[0])
        if main in self.main_choices:
            self.main_pick.set_selected(self.main_choices.index(main))

    def update_config_state(self):
        split = self.split_check.get_active()
        self.side_row.set_visible(split)
        custom = self.settings.layout == "partial"
        named = self.settings.layout == "regions"
        self.layout_button.set_label("Workspace layout (%s)…" % (self.settings.active_profile if named else
                                                               "custom" if custom else "standard"))
        ticked = [o for o, cb in self.checks.items() if cb.get_active()]
        problem = ""
        if not ticked:
            problem = "Select the displays to span."
        elif len(ticked) == 1 and not split and not custom:
            problem = "Select two displays, or turn on Single-display 32:9 split for one super-ultrawide."
        elif len(ticked) > 2:
            problem = "Offhand supports exactly two displays, or one super-ultrawide in split mode."
        elif len(ticked) == 2 and split:
            problem = "The single-display split uses one display: tick only it."
        if self.settings.layout == "regions":
            problem = ""
        self.config_problem.set_text(problem)
        self.config_problem.set_visible(bool(problem))

    def on_aim(self, check):
        self.settings.controller_aim = check.get_active()
        self.settings.save()
        self.refresh_status()

    def swap_screens(self):
        if self.busy or self.trial_open or self.updating_app or self.config_problem.get_visible():
            return
        try:
            swapped = core.swapped_settings(self.settings, self.displays)
            swapped.save()
        except (OSError, core.Problem, PlanError) as exc:
            self.action_feedback.set_text(str(exc))
            self.action_feedback.set_visible(True)
            return
        self.settings = swapped
        self.fill_configuration()
        self.after_change()

    def on_display_toggled(self, *_):
        if self.updating:
            return
        ticked = [d.output for d in self.displays if self.checks[d.output].get_active()]
        if len(ticked) == 2:
            main = self.settings.mainhand if self.settings.mainhand in ticked else \
                next((d.output for d in self.displays if d.primary and d.output in ticked), ticked[0])
            self.settings.layout = "dual"
            self.settings.mainhand = main
            self.settings.workspace = ticked[1] if ticked[0] == main else ticked[0]
            self.updating = True
            self.split_check.set_active(False)
            self.updating = False
        elif len(ticked) == 1:
            self.settings.mainhand = ticked[0]
            if self.split_check.get_active() and self.settings.layout != "partial":
                self.settings.layout = "split"
        self.settings.save()
        self.after_change()

    def on_split_toggled(self, *_):
        if self.updating:
            return
        ticked = [d.output for d in self.displays if self.checks[d.output].get_active()]
        if self.split_check.get_active():
            target = self.settings.mainhand if self.settings.mainhand in ticked else \
                (ticked[0] if ticked else core.split_display(self.settings, self.displays))
            self.settings.layout = "split"
            self.settings.mainhand = target
            self.updating = True
            for o, cb in self.checks.items():
                cb.set_active(o == target)
            self.updating = False
        else:
            self.settings.layout = "dual" if len(self.displays) > 1 else "auto"
        self.settings.save()
        self.after_change()

    def on_side(self, *_):
        if self.updating:
            return
        self.settings.game_on_left = self.side_pick.get_selected() == 1
        self.settings.save()
        self.after_change()

    def on_mainhand(self, *_):
        if self.updating or not self.main_choices:
            return
        i = self.main_pick.get_selected()
        if i >= len(self.main_choices):
            return
        main = self.main_choices[i]
        others = [o for o in self.main_choices if o != main]
        if others:
            self.settings.workspace = others[0]
        self.settings.mainhand = main
        self.settings.save()
        self.after_change()

    def after_change(self):
        self.updating = True
        self.fill_mainhand()
        self.updating = False
        self.update_config_state()
        self.update_placement_note()
        self.refresh_status()
        self.map.queue_draw()

    # --- Advanced: startup, placement, Wine's frame ---

    def on_auto(self, cb):
        self.settings.auto_span = cb.get_active()
        self.settings.save()
        self.refresh_status()

    def on_delay(self, value):
        self.settings.start_delay = int(value)
        self.settings.save()
        self.refresh_status()

    def on_login(self, cb):
        core.set_autostart(cb.get_active())

    def on_method(self, dd, *_):
        self.settings.method = METHODS[dd.get_selected()][0]
        self.settings.save()
        self.update_placement_note()

    def on_bars(self, cb):
        self.settings.hide_bars_while_playing = cb.get_active()
        self.settings.save()                    # the watcher reads it on its next check and acts

    def on_border(self, cb):
        self.settings.hide_wine_frame = cb.get_active()
        self.settings.save()
        self.update_placement_note()

    def update_placement_note(self):
        note = core.placement_note(self.settings, self.displays)
        self.placement_note.set_text(note)
        self.placement_note.set_visible(bool(note))

    def update_frame_label(self):
        f = self.settings.wine_frame
        self.frame_label.set_text("Wine's frame: left %d, top %d, right %d, bottom %d" % tuple(f) if any(f)
                                  else "Wine's frame: none set")

    def set_frame(self):
        text = self.frame_entry.get_text().lower().replace(" ", "")
        try:
            w, h = (int(v) for v in text.split("x"))
        except ValueError:
            self.say("Give WoW's size as WIDTHxHEIGHT, e.g. 5112x1406.")
            return
        wid = core.find_client(self.settings)
        g = window.geometry(wid) if wid else None
        if g is None:
            self.say("WoW isn't running (no window found). Start it, span, /reload, then set its size.")
            return
        try:
            self.settings.wine_frame = core.frame_from_report(g, w, h)
        except core.Problem as e:
            self.say(str(e))
            return
        self.settings.save()
        self.update_frame_label()
        self.update_placement_note()
        self.say("Wine's frame: left %d, top %d, right %d, bottom %d. Writing the layout again." %
                 tuple(self.settings.wine_frame))
        self.run_job(core.write_from_window)

    def forget_frame(self):
        self.settings.wine_frame = [0, 0, 0, 0]
        self.settings.save()
        self.update_frame_label()
        self.update_placement_note()
        self.say("Wine's frame forgotten.")

    # --- dialogs ---

    def choose_folder(self):
        start = self.settings.wow_folder or os.path.expanduser("~")
        if hasattr(Gtk, "FileDialog"):                    # GTK 4.10 and later
            dialog = Gtk.FileDialog(title="Choose the WoW edition folder")
            dialog.set_initial_folder(Gio.File.new_for_path(start))

            def done(d, result):
                try:
                    f = d.select_folder_finish(result)
                except GLib.Error:
                    return
                self.set_folder(f.get_path())
            dialog.select_folder(self, None, done)
        else:                                             # Debian 12 (GTK 4.8)
            dialog = Gtk.FileChooserNative(title="Choose the WoW edition folder", transient_for=self,
                                           action=Gtk.FileChooserAction.SELECT_FOLDER)

            def respond(d, response):
                if response == Gtk.ResponseType.ACCEPT:
                    self.set_folder(d.get_file().get_path())
            dialog.connect("response", respond)
            dialog.show()
            self._chooser = dialog

    def set_folder(self, path):
        if not path or not os.path.isdir(os.path.join(path, "Interface")):
            self.say("That isn't a WoW folder (no Interface folder inside). Choose the edition folder containing Interface.")
            return
        try:
            core.session_state.require_restored(self.settings)
        except ValueError as exc:
            self.say(str(exc))
            return
        self.settings.selected_client = {}
        self.settings.wow_folder = path
        self.settings.save()
        self.say("WoW folder: " + path)
        self.refresh_folder()
        self.refresh_status()

    def show_help(self):
        HelpDialog(self).present()

    def show_layout_dialog(self):
        LayoutDialog(self).present()

    def identify(self):
        """Each screen shows where the Mainhand game area and the Offhand workspace really are (and any free desktop),
        for five seconds or until clicked, in the other Companions' style."""
        mons = Gdk.Display.get_default().get_monitors()
        by_connector = {d.output: d for d in self.displays}
        areas = core.layout_areas(self.settings, self.displays)
        for i in range(mons.get_n_items()):
            mon = mons.get_item(i)
            d = by_connector.get(mon.get_connector() or "") or (self.displays[i] if i < len(self.displays) else None)
            own = [(r, kind) for r, kind, dd in areas if d is not None and dd.output == d.output]
            win = Gtk.Window(decorated=False)
            win.add_css_class("offhand")
            area = Gtk.DrawingArea(hexpand=True, vexpand=True)
            area.set_draw_func(lambda _a, cr, w, h, d=d, own=own, n=i + 1: draw_identify(cr, w, h, d, own, n))
            click = Gtk.GestureClick()
            click.connect("pressed", lambda *_a, w=win: w.destroy())
            area.add_controller(click)
            win.set_child(area)
            win.fullscreen_on_monitor(mon)
            win.present()
            GLib.timeout_add_seconds(5, lambda w=win: (w.destroy(), False)[1])

    # --- actions ---

    def test_span(self):
        if self.busy or self.updating_app or self.trial_open:
            return
        try:
            plan = core.preview(self.settings, self.displays)
        except (core.Problem, PlanError) as error:
            self.say(str(error))
            return
        self.trial_open = True
        dialog = Gtk.Window(title="Test WoW Span", transient_for=self, modal=True)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12, margin_top=16,
                      margin_bottom=16, margin_start=16, margin_end=16)
        dialog.set_child(box)
        message = label(self.plan_summary(plan) + "\n" + core.review_pixels(self.settings, plan), wrap=True)
        box.append(message)
        keep = threading.Event()
        undo = threading.Event()
        started = False
        start = button("Start Test", "primary", lambda: begin())
        box.append(start)
        yes = button("Keep Layout", "primary", keep.set)
        yes.set_sensitive(False)
        box.append(yes)
        yes.set_visible(False)
        cancel = button("Cancel", None, lambda: closing())
        box.append(cancel)
        def closing(*_):
            if not started:
                settled()
                return True
            undo.set()
            return True
        keys = Gtk.EventControllerKey()
        def key_pressed(controller, keyval, keycode, state):
            if keyval == Gdk.KEY_Escape:
                return closing()
            return False
        keys.connect("key-pressed", key_pressed)
        dialog.add_controller(keys)
        dialog.connect("close-request", closing)
        parent_close = self.connect("close-request", closing)
        dialog.present()
        shown = None
        def update(seconds, geometry):
            if self.trial_open:
                message.set_text(geometry + "\nKeep this layout? Undo in %d seconds." % seconds)
                yes.set_sensitive(True)
            return False
        def poll(seconds, geometry):
            nonlocal shown
            if seconds != shown:
                GLib.idle_add(update, seconds, geometry)
                shown = seconds
            return False if undo.is_set() else (True if keep.is_set() else None)
        def settled():
            self.trial_open = False
            self.disconnect(parent_close)
            dialog.destroy()
        def begin():
            nonlocal started
            if self.busy:
                settled()
                return
            started = True
            start.set_visible(False)
            yes.set_visible(True)
            cancel.set_label("Undo")
            message.set_text("Placing WoW's window...")
            self.run_job(lambda s, say: core.span(s, say, trial_poll=poll), settled)

    def run_job(self, fn, on_finish=None):
        if self.busy:
            return
        self.busy = True
        self.span_button.set_sensitive(False)
        self.swap_button.set_sensitive(False)
        self.aim_check.set_sensitive(False)
        self.action_feedback.set_visible(False)
        messages = []

        def report(message):
            messages.append(message)
            self.say(message)

        def work():
            try:
                ok = fn(self.settings, report)
            except Exception as e:  # noqa: BLE001 - report anything rather than freeze the window
                ok = False
                report("Something went wrong: %s" % e)
            GLib.idle_add(finish, ok)

        def finish(ok):
            if not ok:
                self.action_feedback.set_text("\n".join(messages))
                self.action_feedback.set_visible(True)
            self.busy = False
            self.span_button.set_sensitive(True)
            if on_finish:
                on_finish()
            self.refresh_folder()
            self.refresh(False)
            self.refresh_log()
            return False
        threading.Thread(target=work, daemon=on_finish is None).start()

    def span_in_background(self, settings):
        self.run_job(lambda s, say: core.span(s, say, automatic=True))

    def scan_updates(self):
        """Every few hours (and once soon after opening): is there a newer Companion or Offhand addon? Only looks;
        the button turns green when there is, and a click installs (Companion) or opens the download (addon)."""
        from . import updater
        status = self.addon_status
        def work():
            found = updater.scan(status)
            GLib.idle_add(self.show_updates, found)
        threading.Thread(target=work, daemon=True).start()
        return True                                    # keep the timer

    def show_updates(self, found):
        self.found_updates = found
        b = self.update_button
        news = []
        if found.get("companion"):
            news.append("Companion " + found["companion"])
        if found.get("addon"):
            news.append("Offhand addon v" + found["addon"][0])
        if news:
            b.add_css_class("update")
            b.set_label("Update Available")
            b.set_tooltip_text("Newer: " + " and ".join(news) + ". Click to install " + (
                "it" if len(news) == 1 else "them") + (" (close WoW first for the addon)" if found.get("addon") else "")
                + ".")
        else:
            b.remove_css_class("update")
            b.set_label("Check for Updates")
            b.set_tooltip_text(UPDATE_TIP)
        return False

    def check_updates(self):
        """One click: look for a newer release and, if there is one, download it, check it against the release's
        checksums, install it the way this copy was installed, and restart on the new version. A newer Offhand addon
        is downloaded, checked against its release's checksums and put in the selected WoW's Interface/AddOns (WoW
        closed; the old folder is kept in the Companion's state folder)."""
        from . import updater
        if self.updating_app or self.trial_open:
            return
        self.updating_app = True
        status = self.addon_status
        folder = self.folder
        def show(message):
            self.action_feedback.set_text(message)
            self.action_feedback.set_visible(True)
            self.show_tab(False)
            return False
        def say(message):
            core.log("Update: " + message)
            GLib.idle_add(show, message)
        def work():
            restart_with = None
            try:
                restart_with = updater.install_update(say)
            except updater.UpdateError as exc:
                say(str(exc))
            finally:
                self.updating_app = False
            if restart_with is not None:
                GLib.idle_add(self.restart_on, restart_with)
                return
            newer_addon = None
            if status is not None and folder:
                try:
                    if updater.install_addon(status, folder, os.path.join(core.STATE_DIR, "addon-backups"), say):
                        GLib.idle_add(self.addon_installed)
                except updater.UpdateError as exc:
                    say(str(exc))
                    try:
                        newer_addon = updater.addon_update(status)
                    except updater.UpdateError:
                        pass
            GLib.idle_add(self.show_updates, {"companion": None, "addon": newer_addon})
        say("Checking for updates...")
        threading.Thread(target=work, daemon=True).start()

    def addon_installed(self):
        self.refresh_folder()              # the header shows the new addon version
        self.refresh_status()
        return False

    def restart_on(self, launcher):
        """After an update: put things back as Exit does, then start the new version (the background watcher too,
        if one was running) in place of this window."""
        separate_watcher = self.lock is None and core.stop_watcher()
        if self.lock is not None:
            self.watcher.stopped()             # GNOME's dock and top bar back; the new version takes over
        if separate_watcher:
            subprocess.Popen([launcher, "watch"], start_new_session=True,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        core.log("Update installed: restarting on the new version.")
        try:
            os.execv(launcher, [launcher])
        except OSError as exc:
            self.say("Updated. Close and reopen the Companion to use the new version (%s)." % exc)
        return False

    def copy_diagnostics(self):
        self.get_clipboard().set(core.diagnostics(self.settings))
        self.say("Display diagnostics copied.")

    def exit_companion(self):
        """As on Windows and Mac: stop monitoring and quit, the background watcher included."""
        if self.lock is None and core.stop_watcher():
            core.log("Exit Companion: stopped the background watcher too.")
        elif self.lock is not None:
            self.watcher.stopped()             # GNOME's dock and top bar back if WoW had them hidden
        app = self.get_application()
        self.close()
        if app is not None:
            app.quit()


class HelpDialog(Gtk.Window):
    STEPS = [
        ("Start in WoW", "Enable Offhand, enter the world and type /offhand guide. Check your backup, choose "
                         "Use Companion and switch to Windowed when prompted."),
        ("Check the client", "Check the installed edition in System Status. Use Choose Folder to correct it. "
                             "For multiple windows, choose the client and installation in Advanced."),
        ("Preview your displays", "Choose the game display in Setup. Use Identify Displays to check the numbers. "
                                  "Swap screens exchanges the game and workspace. On a single wide display, "
                                  "use the split or set custom widths in Workspace layout."),
        ("Try a span", "Test WoW Span gives you 20 seconds. Keep Layout saves the layout. Undo or waiting "
                       "returns the window. If you are ready, use Span WoW Now."),
        ("Confirm in WoW", "Reload when prompted. Confirm the game is on Mainhand. On supported new Forever "
                           "setups, choose Confirm & open map. Follow the guide for the remaining HUD steps."),
        ("Custom workspaces", "In Advanced, open Clients, workspace plans and recovery to save a named plan "
                              "with up to three workspaces. Review the regions before spanning manually."),
        ("Wine's title bar", "If Offhand only shows the game after a span, read WoW's size in game with "
                             "/run print(GetPhysicalScreenSize()) and set it under Advanced (Wine's frame). The "
                             "Companion then also hides the title bar just off the screen."),
        ("Automatic spanning", "Enable Auto-span in Advanced to span after a delay. With it off, Companion can "
                               "recognize a single matching Forever restart and waits for Span WoW Now."),
        ("Display diagnostics", "In Advanced, use Copy Display Diagnostics to share the planned and measured edges."),
        ("Restore", "Restore Window returns WoW to its previous placement. Check your HUD separately in WoW."),
    ]

    def __init__(self, parent):
        super().__init__(title="Companion Help and Setup Guide", transient_for=parent, modal=True)
        self.add_css_class("offhand")
        self.set_default_size(500, 540)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10, margin_top=20, margin_bottom=20,
                      margin_start=20, margin_end=20)
        box.append(label("Companion Help and Setup Guide", ("dialog-step", "title-small")))
        scroll = Gtk.ScrolledWindow(vexpand=True)
        scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        steps = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        scroll.set_child(steps)
        box.append(scroll)
        for head, text in self.STEPS:
            steps.append(label(head, ("tagline",)))
            steps.append(label(text, ("muted",), wrap=True))
        row = Gtk.Box(spacing=10, halign=Gtk.Align.END, margin_top=6)
        guide = next((p for p in GUIDE_PATHS if os.path.exists(p)), None)
        if guide:
            row.append(button("Getting Started Guide", None,
                              lambda: open_uri(Gio.File.new_for_path(os.path.abspath(guide)).get_uri())))
        self.support_link = Gtk.LinkButton.new_with_label(WEBSITE + "support.html", "Support")
        row.append(self.support_link)
        row.append(button("Close", "primary", self.close))
        box.append(row)
        self.set_child(box)


class LayoutDialog(Gtk.Window):
    """The Windows Companion's One-monitor workspace: choose a monitor, set the widths, review, save."""

    def __init__(self, parent):
        super().__init__(title="One-monitor workspace", transient_for=parent, modal=True)
        self.parent_window = parent
        self.add_css_class("offhand")
        self.set_default_size(620, -1)
        self.set_resizable(False)
        s = parent.settings
        self.displays = parent.displays
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10, margin_top=18, margin_bottom=18,
                      margin_start=22, margin_end=22)

        box.append(label("1. Choose a monitor", ("dialog-step",)))
        box.append(label("The game and workspace sit side by side at the full height of one monitor.",
                         ("muted",), wrap=True))
        self.use_check = Gtk.CheckButton(label="Use this layout")
        self.use_check.set_active(s.layout == "partial")
        self.monitor_pick = Gtk.DropDown.new_from_strings(
            ["Display %d: %d × %d%s" % (d.number, d.frame.width, d.frame.height,
                                             " (primary)" if d.primary else "") for d in self.displays])
        current = core.split_display(s, self.displays) if self.displays else None
        outs = [d.output for d in self.displays]
        if current in outs:
            self.monitor_pick.set_selected(outs.index(current))
        box.append(self.grid([("Layout", self.use_check), ("Monitor", self.monitor_pick)]))

        box.append(label("2. Set the game and workspace widths", ("dialog-step",)))
        box.append(label("Enter the widths below. The combined width is the workspace plus the game.",
                         ("muted",), wrap=True))
        # Combined = workspace + game: change the game or the workspace and the combined width follows;
        # change the combined width and the game takes the difference
        self.linking = False
        self.width_spin = Stepper(1440, 32768, 10, s.partial_width, lambda v: self.linked("combined"))
        self.ws_spin = Stepper(480, 32768, 10, s.partial_workspace, lambda v: self.linked("workspace"))
        self.game_spin = Stepper(960, 32768, 10, max(960, s.partial_width - s.partial_workspace),
                                 lambda v: self.linked("game"))
        self.edge_pick = Gtk.DropDown.new_from_strings(["Left", "Right"])
        self.edge_pick.set_selected(1 if s.partial_edge == "right" else 0)
        self.side_pick = Gtk.DropDown.new_from_strings(["Right", "Left"])
        self.side_pick.set_selected(1 if s.game_on_left else 0)
        box.append(self.grid([("Workspace width (px)", self.ws_spin), ("Game width (px)", self.game_spin),
                              ("Combined width (px)", self.width_spin),
                              ("Anchor combined area to", self.edge_pick),
                              ("Game side within area", self.side_pick)]))

        box.append(label("3. Review the layout", ("dialog-step",)))
        review = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        review.add_css_class("field")
        self.preview = Gtk.DrawingArea()
        self.preview.set_content_height(120)
        self.preview.set_draw_func(self.draw_preview)
        review.append(self.preview)
        review.append(label("Game (green)     Workspace (gold)     Free desktop (unfilled)", ("muted", "small"),
                            xalign=0.5))
        box.append(review)
        self.summary = label("", wrap=True)
        box.append(self.summary)
        box.append(label("Save plan updates your settings. Click Span WoW Now to apply, then reload the WoW UI.",
                         ("muted",), wrap=True))
        buttons = Gtk.Box(spacing=10, halign=Gtk.Align.END)
        self.save_button = button("Save plan", "primary", self.save, height=34)
        buttons.append(self.save_button)
        buttons.append(button("Cancel", None, self.close, height=34))
        box.append(buttons)
        self.set_child(box)
        for w in (self.edge_pick, self.side_pick, self.monitor_pick):
            w.connect("notify::selected", lambda *_: self.update())
        self.use_check.connect("toggled", lambda *_: self.update())
        self.update()

    @staticmethod
    def grid(rows):
        g = Gtk.Grid(column_spacing=16, row_spacing=8, column_homogeneous=True)
        for i, (name, widget) in enumerate(rows):
            g.attach(label(name), 0, i, 1, 1)
            widget.set_hexpand(True)
            g.attach(widget, 1, i, 1, 1)
        return g

    def linked(self, changed):
        """Keep combined = workspace + game as any of the three is edited."""
        if self.linking:
            return
        self.linking = True
        try:
            if changed == "combined":
                self.game_spin.set_value(self.width_spin.get_value() - self.ws_spin.get_value(), notify=False)
            else:
                self.width_spin.set_value(self.ws_spin.get_value() + self.game_spin.get_value(), notify=False)
        finally:
            self.linking = False
        self.update()

    def draft(self):
        """The settings this dialog would save."""
        import copy
        s = copy.copy(self.parent_window.settings)
        if self.displays:
            s.mainhand = self.displays[self.monitor_pick.get_selected()].output
        s.partial_width = int(self.width_spin.get_value())
        s.partial_workspace = int(self.ws_spin.get_value())
        s.partial_edge = "right" if self.edge_pick.get_selected() == 1 else "left"
        s.game_on_left = self.side_pick.get_selected() == 1
        s.layout = "partial"
        return s

    def update(self):
        s = self.draft()
        d = next((x for x in self.displays if x.output == s.mainhand), None)
        problem = partial_problem(d.frame, s.partial_width, s.partial_workspace) if d else "No display was read."
        if problem:
            self.summary.add_css_class("amber")
            self.summary.set_text(problem)
        else:
            self.summary.remove_css_class("amber")
            self.summary.set_text("Game %s px wide. Workspace %s px wide."
                                  % (format(s.partial_width - s.partial_workspace, ","),
                                     format(s.partial_workspace, ",")))
        self.save_button.set_sensitive(not problem or not self.use_check.get_active())
        self.preview.queue_draw()

    def draw_preview(self, area, cr, width, height):
        s = self.draft()
        areas = [a for a in core.layout_areas(s, self.displays) if a[2].output == s.mainhand]
        draw_areas(cr, width, height, areas, numbers=False)

    def save(self):
        parent = self.parent_window
        s = parent.settings
        if self.use_check.get_active():
            draft = self.draft()
            for name in ("mainhand", "partial_width", "partial_workspace", "partial_edge", "game_on_left", "layout"):
                setattr(s, name, getattr(draft, name))
            parent.say("Custom one-monitor layout saved: window %d wide at the %s edge, workspace %d, game %d."
                       % (s.partial_width, s.partial_edge, s.partial_workspace, s.partial_width - s.partial_workspace))
        elif s.layout == "partial":
            s.layout = "split"
            parent.say("Custom one-monitor layout off: the single-display split (halves) again.")
        s.save()
        parent.fill_configuration()
        parent.refresh_status()
        parent.map.queue_draw()
        self.close()


class App(Gtk.Application):
    def __init__(self):
        super().__init__(application_id=APP_ID, flags=Gio.ApplicationFlags.DEFAULT_FLAGS
                         if hasattr(Gio.ApplicationFlags, "DEFAULT_FLAGS") else Gio.ApplicationFlags.FLAGS_NONE)

    def do_activate(self):
        install_css()
        win = self.props.active_window or Companion(self)
        win.present()


def run() -> int:
    return App().run([])
