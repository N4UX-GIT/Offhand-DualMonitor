#!/bin/bash
# Run inside a disposable distribution container. Only the Linux source is mounted.
set -euo pipefail
cd /src
mkdir -p dist
v=$(packaging/version.sh)
case "$1" in
  debian)
    apt-get -qq update
    DEBIAN_FRONTEND=noninteractive apt-get -qq install -y gcc-mingw-w64-x86-64
    packaging/build-deb.sh
    packaging/build-tarball.sh
    deb=dist/offhand-companion_${v}_all.deb
    test "$(dpkg-deb -f "$deb" Version)" = "$v"
    dpkg-deb -c "$deb" | grep 'offhand-frame.exe$'
    tar -tzf "dist/offhand-companion-$v.tar.gz" | grep -Fx "offhand-companion-$v/offhand-frame.exe"
    cp "$deb" /out/offhand-companion_all.deb
    cp "dist/offhand-companion-$v.tar.gz" /out/offhand-companion-per-user.tar.gz
    ;;
  fedora|opensuse)
    if [[ "$1" == fedora ]]; then
      dnf install -y -q rpm-build mingw64-gcc
    else
      zypper -n -q install rpm-build mingw64-cross-gcc tar gzip
    fi
    packaging/build-rpm.sh
    rpmfile=(dist/*.noarch.rpm)
    test "${#rpmfile[@]}" = 1
    test "$(rpm -qp --qf '%{VERSION}' "$rpmfile")" = "$v"
    rpm -qpl "$rpmfile" | grep '/offhand-frame.exe$'
    if [[ "$1" == opensuse ]]; then
      rpm -qpR "$rpmfile" | grep -Fx 'typelib-1_0-Gtk-4_0'
    else
      rpm -qpR "$rpmfile" | grep -Fx 'gtk4'
    fi
    cp "$rpmfile" "/out/offhand-companion-$1.noarch.rpm"
    ;;
  arch)
    pacman -Syu --noconfirm --needed base-devel mingw-w64-gcc
    useradd -m builder
    chown -R builder /src
    su builder -c 'cd /src && packaging/build-arch.sh'
    arch="dist/offhand-companion-$v-1-any.pkg.tar.zst"
    bsdtar -tf "$arch" | grep '/offhand-frame.exe$'
    cp "$arch" /out/offhand-companion-any.pkg.tar.zst
    ;;
  *) exit 2 ;;
esac
