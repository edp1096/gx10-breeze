#!/bin/bash
# Build the packaged source without adding it to the system DKMS tree.
set -euo pipefail
deb=${1:?Usage: test-dkms.sh package.deb [kernel ...]}
shift
(( EUID != 0 )) || { echo 'Run as an unprivileged user' >&2; exit 1; }
[[ $(dpkg-deb -f "$deb" Package) == gx10-breeze ]]
version=$(dpkg-deb -f "$deb" Version)
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
dpkg-deb -x "$deb" "$root"
mkdir -p "$root"/{dkms,modules}
args=(-m gx10-breeze -v "$version" --sourcetree "$root/usr/src"
      --dkmstree "$root/dkms" --installtree "$root/modules")
dkms add "${args[@]}"
(( $# )) || set -- "$(uname -r)"
for k in "$@"; do
    dkms build "${args[@]}" -k "$k" --kernelsourcedir "/lib/modules/$k/build"
    module="$root/dkms/gx10-breeze/$version/$k/$(uname -m)/module"
    files=("$module"/gx10_breeze.ko*)
    [[ $(modinfo -F vermagic "${files[0]}") == "$k "* ]]
    [[ $(modinfo -F version "${files[0]}") == "$version" ]]
    echo "PASS $k $version"
done
