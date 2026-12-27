#!/bin/bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
[[ $EUID == 0 && $# == 1 && ( $1 == --once || $1 == --max || $1 == --rpm ) ]] || { echo 'Usage: sudo ./pulse.sh --once|--max|--rpm'; exit 2; }
renew=0 lease=5 target=950
if [[ $1 == --max ]]; then renew=1 lease=10 target=1010; fi
if [[ $1 == --rpm ]]; then renew=1 lease=30 target=1010; fi
exec 9>/run/gx10-breeze.lock
flock -n 9 || exit 1
for m in nvfancontrol dgx_spark_fan gx10_pulse dgx_ec_fan_control gx10_breeze; do
    [[ ! -d /sys/module/$m ]] || { echo "Conflict: $m"; exit 1; }
done
dev=/sys/devices/faux/gx10_breeze
[[ ! -e $dev && ! -L /sys/bus/arm_ffa/devices/arm-ffa-18/driver ]] || { echo "Device busy"; exit 1; }
./check.sh
dmi=/sys/class/dmi/id
start=$(cut -d. -f1 /proc/uptime)
logs() { LC_ALL=C dmesg --color=never | awk -v start="$start" '{sub(/^\[ */, ""); if ($1+0 >= start) print}' | grep 'gx10_breeze:' | tail -6 || true; }
if ! insmod ../kernel/gx10_breeze.ko read_only=0 auto_renew="$renew" lease_sec="$lease" \
    expected_serial="$(<"$dmi/product_serial")" expected_uuid="$(<"$dmi/product_uuid")" \
    expected_bios="$(<"$dmi/bios_version")"; then
    logs
    exit 1
fi
trap 'rmmod gx10_breeze; logs' EXIT
trap 'exit 130' INT TERM HUP
report() {
    state=$(cat "$dev/status")
    echo "$state"
}
report
for key in owner=nvidia-ffa-ec owner_error=0 tach_error=0 idle_error=0 native_error=0 native=65535,65535 duty_error=0 changed=0; do
    [[ " $state " == *" $key "* ]] || { echo "Failed preflight $key"; exit 1; }
done
sample() {
    peak=$(sort -nr /sys/class/thermal/thermal_zone*/temp | head -1)
    printf '%s max_mC=%s rpm=%s,%s\n' "$(date +%T)" "$peak" "$(< /sys/class/hwmon/hwmon0/fan1_input)" "$(< /sys/class/hwmon/hwmon1/fan1_input)"
    ((peak > 0 && peak < 90000))
}
pulse_once() {
    local attempt frame last=""
    for attempt in {1..41}; do
        sample >/dev/null || return 1
        if { echo "$target" > "$dev/policy_deci_c"; } 2>/dev/null; then
            echo "Pulse accepted on check $attempt"
            return 0
        fi
        state=$(cat "$dev/status") || return 1
        if [[ $state != *" waiting_input=1 attempted=0 "* || $state != *" sent=0 "* ||
              $state != *" last_error=-11 "* || $state != *" active=0 changed=0 "* ]]; then
            echo "Pulse stopped. No retry."
            report
            return 1
        fi
        frame=${state##* previous=}
        if [[ $frame != "$last" ]]; then
            echo "Check $attempt input=$frame waiting for 0x10"
            last=$frame
        fi
        if (( attempt < 41 )); then sleep 0.25; fi
    done
    echo "Timeout waiting for 0x10. No pulse sent."
    report
    return 1
}
sample
pulse_once
if (( renew )); then
    python3 -I observe.py "$lease"
else
for i in {1..35}; do
    sleep 1
    sample
    if ((i == 2 || i == 7 || i == 35)); then
        report
        if (( i >= 7 )) && [[ $state != *" active=0 changed=0 "* || $state != *" restore_error=0 "* ]]; then
            echo 'Restore not confirmed. Stop testing.'
            exit 1
        fi
    fi
done
fi
rmmod gx10_breeze
trap - EXIT
logs
./check.sh
