"""A stand-in for WoW's window, as Wine makes it (class wow.exe, a process id, an ordinary window)."""
import os
import sys

from Xlib import X, Xatom, display

d = display.Display()
s = d.screen()
cls = sys.argv[1] if len(sys.argv) > 1 else "wow.exe"


def create_window():
    w = s.root.create_window(100, 100, 800, 600, 0, s.root_depth, X.InputOutput, X.CopyFromParent,
                             background_pixel=s.black_pixel, event_mask=X.StructureNotifyMask)
    w.set_wm_class(cls, cls)
    w.set_wm_name("World of Warcraft")
    w.change_property(d.intern_atom("_NET_WM_PID"), Xatom.CARDINAL, 32, [os.getpid()])
    w.change_property(d.intern_atom("_NET_WM_WINDOW_TYPE"), Xatom.ATOM, 32,
                      [d.intern_atom("_NET_WM_WINDOW_TYPE_NORMAL")])
    w.map()
    d.flush()
    return w


w = create_window()
replace = d.intern_atom("_OFFHAND_TEST_RECREATE_WINDOW")
while True:
    event = d.next_event()
    if event.type == X.ClientMessage and event.client_type == replace:
        old = w
        w = create_window()
        old.destroy()
        d.sync()
