#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $(dpkg --print-architecture) == arm64 ]]
version=${1:-$(sed -n 's/^PACKAGE_VERSION="\(.*\)"/\1/p' kernel/dkms.conf)}
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid version" >&2; exit 2; }
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
mkdir -p "$root/DEBIAN" "$root/usr/src/gx10-breeze-$version"
chmod 755 "$root"
install -m644 kernel/{Makefile,gx10_breeze.c,dkms.conf} "$root/usr/src/gx10-breeze-$version/"
install -Dm755 dist/nvfanwatch "$root/usr/lib/gx10-breeze/nvfanwatch"
install -Dm755 gx10-breeze "$root/usr/sbin/gx10-breeze"
install -Dm644 packaging/gx10-breeze.service "$root/usr/lib/systemd/system/gx10-breeze.service"
install -Dm644 LICENSE "$root/usr/share/doc/gx10-breeze/copyright"
install -Dm644 docs/torvalds.jpg "$root/usr/share/doc/gx10-breeze/docs/torvalds.jpg"
install -m644 README.md TESTING.md LICENSE "$root/usr/share/doc/gx10-breeze/"
cat > "$root/DEBIAN/control" <<'CONTROL'
Package: gx10-breeze
Version: @VERSION@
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
    /usr/lib/dkms/common.postinst gx10-breeze @VERSION@ /usr/share/gx10-breeze '' "${2:-}"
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
    if [ -d /var/lib/dkms/gx10-breeze/@VERSION@ ]; then dkms remove gx10-breeze/@VERSION@ --all; fi ;;
esac
PRE
src="$root/usr/src/gx10-breeze-$version"
sed -i "s/^PACKAGE_VERSION=.*/PACKAGE_VERSION=\"$version\"/" "$src/dkms.conf"
sed -i "s/^MODULE_VERSION(.*/MODULE_VERSION(\"$version\");/" "$src/gx10_breeze.c"
sed -i "s/@VERSION@/$version/g" "$root"/DEBIAN/{control,postinst,prerm}
chmod 755 "$root/DEBIAN/"{postinst,prerm}
dpkg-deb --root-owner-group --build "$root" dist/gx10-breeze_${version}_arm64.deb
