#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ ${1:-} =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo 'Expected vX.Y.Z' >&2; exit 2; }
version=${1#v}
# The package ships DKMS source. Only the target host builds the NVIDIA module.
make test-userspace
bash packaging/build.sh "$version"
deb="gx10-breeze_${version}_arm64.deb"
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
dpkg-deb -R "dist/$deb" "$root"
[[ $(dpkg-deb -f "dist/$deb" Version) == "$version" ]]
[[ $(dpkg-deb -f "dist/$deb" Architecture) == arm64 ]]
src="$root/usr/src/gx10-breeze-$version"
grep -Fxq "PACKAGE_VERSION=\"$version\"" "$src/dkms.conf"
grep -Fxq "MODULE_VERSION(\"$version\");" "$src/gx10_breeze.c"
# DKMS resolves its own build directory. PWD in MAKE can expand to /.
if grep -Eq '^[[:space:]]*MAKE(\[.*\])?=' "$src/dkms.conf"; then
    echo 'Use the DKMS default module build command' >&2
    exit 1
fi
for hook in postinst prerm; do
    sh -n "$root/DEBIAN/$hook"
    grep -Fq "$version" "$root/DEBIAN/$hook"
done
cmp dist/nvfanwatch "$root/usr/lib/gx10-breeze/nvfanwatch"
LC_ALL=C readelf -h dist/nvfanwatch | grep 'Machine:.*AArch64'
cd dist
sha256sum "$deb" > SHA256SUMS
sha256sum --check SHA256SUMS
