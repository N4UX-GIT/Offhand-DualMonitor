# Fedora 38+ (and Nobara, Ultramarine; RHEL/Alma/Rocky 9 with EPEL for xdotool),
# and openSUSE Tumbleweed / Leap 15.6+ (package names differ, chosen below).
Name:           offhand-companion
Version:        %{app_version}
Release:        1%{?dist}
Summary:        Offhand Companion for Linux: spans WoW over two displays for the Offhand addon
License:        LicenseRef-N4UX-Offhand
URL:            https://www.offhandwow.com/
BuildArch:      noarch

Requires:       python3 >= 3.9
Requires:       xdotool
%if 0%{?suse_version}
Requires:       python3-gobject
Requires:       python3-gobject-cairo
Requires:       python3-gobject-Gdk
Requires:       typelib-1_0-Gtk-4_0
Requires:       python3-python-xlib
Requires:       xrandr
Requires:       xwininfo
Requires:       xprop
Recommends:     wmctrl
Recommends:     glib2-tools
%else
Requires:       python3-gobject
Requires:       gtk4
Requires:       python3-xlib
Requires:       xrandr
Requires:       xwininfo
Requires:       xprop
Recommends:     wmctrl
Recommends:     glib2
%endif

%description
Spans World of Warcraft (in Wine or Proton) over two displays and writes the
Offhand addon's display layout. Offhand and the Offhand Companion are designed
and made by N4UX.

%install
%{src_dir}/packaging/install-files.sh %{buildroot}

%files
%{_bindir}/offhand-companion
/usr/lib/offhand-companion/
%{_datadir}/applications/offhand-companion.desktop
%{_datadir}/icons/hicolor/256x256/apps/offhand-companion.png
%doc %{_datadir}/doc/offhand-companion/README.md
%doc %{_datadir}/doc/offhand-companion/GETTING_STARTED.md
%license %{_datadir}/licenses/offhand-companion/NOTICE
