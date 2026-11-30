#!/usr/bin/env python3
"""A GTK3 window with a header bar (client-side decorations) for the nested session.

KWin gives such windows the decoration's shadow-only style: no title bar or buttons from
JadroOS, only the shadow. Usage: GDK_BACKEND=wayland WAYLAND_DISPLAY=<session>/wayland csd-window.py [Title]
"""
import sys

import gi

gi.require_version("Gtk", "3.0")
from gi.repository import Gtk  # noqa: E402

title = sys.argv[1] if len(sys.argv) > 1 else "Client-side decorated"
window = Gtk.Window()
header = Gtk.HeaderBar(title=title, show_close_button=True)
window.set_titlebar(header)
window.add(Gtk.Label(label="GTK header bar (client-side decoration)"))
window.set_default_size(420, 240)
window.connect("destroy", Gtk.main_quit)
window.show_all()
Gtk.main()
