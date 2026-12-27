#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
[[ $(dpkg --print-architecture) == arm64 ]]
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
mkdir -p "$root/DEBIAN" "$root/usr/src/gx10-breeze-0.1.0"
chmod 755 "$root"
install -m644 kernel/{Makefile,gx10_breeze.c,dkms.conf} "$root/usr/src/gx10-breeze-0.1.0/"
install -Dm755 dist/nvfanwatch "$root/usr/lib/gx10-breeze/nvfanwatch"
install -Dm755 gx10-breeze "$root/usr/sbin/gx10-breeze"
install -Dm644 packaging/gx10-breeze.service "$root/usr/lib/systemd/system/gx10-breeze.service"
install -Dm644 LICENSE "$root/usr/share/doc/gx10-breeze/copyright"
install -Dm644 docs/torvalds.jpg "$root/usr/share/doc/gx10-breeze/docs/torvalds.jpg"
install -m644 README.md TESTING.md LICENSE "$root/usr/share/doc/gx10-breeze/"
cat > "$root/DEBIAN/control" <<'CONTROL'
Package: gx10-breeze
Version: 0.1.0
Architecture: arm64
Maintainer: GX10 Breeze <gx10-breeze@localhost>
Depends: dkms, kmod, bash, util-linux, systemd, libc6
Description: ASUS GX10 EC automatic fan boost (experimental)
 Two-state ACPI watcher and non-binding FF-A DKMS module.
CONTROL
cat > "$root/DEBIAN/postinst" <<'POST'
#!/bin/sh
set -e
if [ "$1" = configure ]; then
    /usr/lib/dkms/common.postinst gx10-breeze 0.1.0 /usr/share/gx10-breeze '' "${2:-}"
    if [ -d /run/systemd/system ]; then systemctl daemon-reload; fi
fi
POST
cat > "$root/DEBIAN/prerm" <<'PRE'
#!/bin/sh
set -e
case "$1" in
 remove|upgrade)
    if [ -d /run/systemd/system ]; then
        systemctl stop gx10-breeze.service
        if [ "$1" = remove ]; then systemctl disable gx10-breeze.service; fi
    fi
    if [ -d /sys/module/gx10_breeze ]; then echo 'Stop foreground GX10 Breeze first' >&2; exit 1; fi
    if [ -d /var/lib/dkms/gx10-breeze/0.1.0 ]; then dkms remove gx10-breeze/0.1.0 --all; fi ;;
esac
PRE
chmod 755 "$root/DEBIAN/"{postinst,prerm}
dpkg-deb --root-owner-group --build "$root" dist/gx10-breeze_0.1.0_arm64.deb
