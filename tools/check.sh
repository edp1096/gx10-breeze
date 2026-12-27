#!/bin/bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
[[ $(uname -r) == 7.0.0-1027-nvidia ]] || exit 1
matched=0
for entry in /sys/firmware/efi/esrt/entries/*; do
    if [[ $(<"$entry/fw_class") == c3cccaf0-9a3e-4ee2-992e-9f0cf9b55fa0 ]]; then
        version=$(<"$entry/fw_version")
        printf 'GX10 EC %#x\n' "$version"
        (( version == 0x02000008 )) || exit 1
        matched=1
    fi
done
[[ $matched == 1 ]] || { echo "GX10 EC not identified"; exit 1; }
grep -H . /sys/class/hwmon/*/fan*_input
insmod ./gx10_probe.ko
trap 'rmmod gx10_probe' EXIT
cat /sys/module/gx10_probe/parameters/snapshot
grep -H . /sys/class/hwmon/*/fan*_input
