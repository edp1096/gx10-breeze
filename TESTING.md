# Hardware tests

Run these individually on an idle machine without other fan controllers.
The probe reads EC data. The two MAX tests write the temperature policy.
They can fail or leave the controller in an unexpected state. Monitor both
fans and temperatures. Stop testing on errors and confirm automatic control.

    sudo tools/check.sh
    sudo tools/pulse.sh --max
    sudo tools/pulse.sh --rpm

The MAX test requests a 101 C policy for 10 seconds. The RPM test uses 30
seconds and reports the range over the final five seconds of full duty.

## GX10 hardware result (2026-12-27)

On the target host the 30-second test reached 100% reported duty on both
fans at 7 seconds. Duty remained at 100% through the final active sample.
The 23 skipped refreshes did not interrupt this run.

| Tachometer | Before | Peak | Final five active seconds |
|---|---:|---:|---:|
| Fan 1 (RPM) | 2450 | 4694 | 4658–4665 |
| Fan 2 (RPM) | 2393 | 4608 | 4576 |

Release succeeded on the first attempt. Duty started declining by second 33.
At second 37, the 0x10 frame encoded 47.0 °C against an ACPI peak of 46.8 °C.
The test checks the start of deceleration. Full spin-down takes longer.
These readings describe this unit and firmware. No earlier firmware baseline
was measured. Sustained watcher operation and package installation remain
untested.
