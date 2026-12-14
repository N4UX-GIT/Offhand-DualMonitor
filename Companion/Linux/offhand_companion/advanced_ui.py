"""Client selection and named multi-region layout editor for the GTK companion."""
from gi.repository import Gtk

from . import core, layouts, session_state, window
from .geometry import PlanError


def open_tools(parent):
    from .gui import button, label
    s = parent.settings
    dialog = Gtk.Window(title="Clients, workspaces and recovery", transient_for=parent, modal=True)
    box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8, margin_top=14, margin_bottom=14,
                  margin_start=14, margin_end=14)
    dialog.set_child(box)
    status = label("", wrap=True)

    def perform(fn):
        def click():
            try:
                status.set_text(fn() or "Saved.")
                parent.refresh(True)
            except (ValueError, OSError, PlanError, core.Problem) as exc:
                status.set_text(str(exc))
        return click

    def row(*widgets):
        line = Gtk.Box(spacing=6)
        for widget in widgets:
            line.append(widget)
        box.append(line)

    clients = window.wow_windows()
    identities = {wid: window.client_identity(wid) for wid in clients}
    descriptions = ["Automatic (single client)"] + [
        "%s  PID %s  %s" % (hex(w), identities[w].get("pid", "?"), session_state.client_folder(w) or "choose installation")
        for w in clients]
    picker = Gtk.DropDown.new_from_strings(descriptions)
    if s.selected_client and identities.get(s.selected_client.get("window")) == s.selected_client:
        picker.set_selected(clients.index(s.selected_client["window"])+1)
    folder = Gtk.Entry(text=s.wow_folder, placeholder_text="WoW installation folder", hexpand=True)
    def pick():
        index = picker.get_selected()
        if index:
            wid = clients[index-1]
            session_state.select(s, wid, session_state.client_folder(wid) or folder.get_text(), expected=identities[wid])
        else:
            session_state.require_restored(s)
            s.selected_client = {}
            s.save()
        return "Client selection saved."
    row(label("WoW client"), picker)
    row(folder, button("Use client", on_click=perform(pick)))

    ds = list(parent.displays)
    outputs = [d.output for d in ds]
    names = sorted(s.profiles)
    saved = Gtk.DropDown.new_from_strings(names)
    name = Gtk.Entry(placeholder_text="Plan name", hexpand=True)
    grid = Gtk.Grid(column_spacing=7, row_spacing=4)
    fields = []
    for i, caption in enumerate(("Region ID", "Output", "X", "Y", "Width", "Height")):
        grid.attach(label(caption), i, 0, 1, 1)
    for i in range(4):
        key = Gtk.Entry(width_chars=12)
        key.set_text(("game", "workspace", "", "")[i])
        key.set_editable(i != 0)
        output = Gtk.DropDown.new_from_strings(outputs)
        if ds:
            output.set_selected(min(i, len(ds)-1))
        nums = [Gtk.SpinButton.new_with_range(0, 32768, 1) for _ in range(4)]
        for j, widget in enumerate([key, output]+nums):
            grid.attach(widget, j, i+1, 1, 1)
        fields.append((key, output, nums))
    def fill(doc):
        primary = doc["primary"]
        ordered = [("game", doc["game"]), (primary, doc["workspaces"][primary])]
        ordered += [(k,v) for k,v in doc["workspaces"].items() if k != primary]
        for i, (key, out, nums) in enumerate(fields):
            rid, values = ordered[i] if i < len(ordered) else ("", ["", 0, 0, 0, 0])
            key.set_text(rid)
            out.set_selected(outputs.index(values[0]) if values[0] in outputs else Gtk.INVALID_LIST_POSITION)
            for spinner, value in zip(nums, values[1:]):
                spinner.set_value(value)
    def load():
        index = saved.get_selected()
        if index >= len(names):
            raise ValueError("Choose a saved plan.")
        doc = s.profiles[names[index]]
        name.set_text(doc["name"])
        fill(doc)
        return "Review the rectangles and choose Save and select."
    def save():
        rows = {}
        for key, out, nums in fields:
            rid = key.get_text().strip()
            if not rid:
                continue
            if rid in rows or out.get_selected() >= len(outputs):
                raise ValueError("Choose a connected output and unique ID for each region.")
            rows[rid] = [outputs[out.get_selected()]] + [n.get_value_as_int() for n in nums]
        game = rows.pop("game")
        layouts.save(s, name.get_text(), {"game": game, "workspaces": rows, "primary": next(iter(rows), "")}, ds)
        parent.auto_check.set_active(False)
        dialog.close()
        return "Plan selected. Click Span WoW Now and reload in WoW."
    def standard():
        s.layout, s.auto_span = "auto", False
        s.save()
        parent.auto_check.set_active(False)
        dialog.close()
        return "Standard layout selected."
    if ds:
        main = ds[0]
        work = ds[min(1,len(ds)-1)]
        split = len(ds) == 1
        gw = int(main.frame.width//2 if split else main.frame.width)
        fill({"game":[main.output,0,0,gw,int(main.frame.height)], "primary":"workspace",
              "workspaces":{"workspace":[work.output,gw if split else 0,0,int(work.frame.width)-(gw if split else 0),
                                          int(work.frame.height)]}})
    if s.layout == "regions" and s.active_profile in names:
        saved.set_selected(names.index(s.active_profile))
        load()
    row(label("Named plans"), saved, button("Edit plan", on_click=perform(load)))
    row(name)
    box.append(label("Enter monitor-local pixels from the top left. The first workspace is primary. Leave unused IDs empty.", wrap=True))
    box.append(grid)
    row(button("Save and select", on_click=perform(save)), button("Use standard layout", on_click=perform(standard)))
    for attr, title in (("forever_recovery","Save Forever recovery after WoW closes"),
                        ("graphics_recovery","Recover confirmed Retail or Anniversary graphics resets")):
        cb = Gtk.CheckButton(label=title)
        cb.set_active(getattr(s, attr))
        def toggle(widget, field=attr):
            setattr(s,field,widget.get_active())
            s.save()
        cb.connect("toggled", toggle)
        box.append(cb)
    row(button("Pause monitoring", on_click=perform(lambda: core.set_monitoring(False))),
        button("Resume monitoring", on_click=perform(lambda: core.set_monitoring(True))))
    box.append(status)
    dialog.present()
    return dialog
