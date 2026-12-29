# ASUS GX10 fan control tests

## Prerequisites

- Kernel `7.0.0-1027-nvidia` and EC firmware ID `0x02000008` required by `tools/check.sh`.
- Matching kernel headers, build tools and Python 3. Run `make` from the repository root.
- Idle system with all fan controllers stopped, including `gx10-breeze.service`.

## Procedure

Run each test separately. Monitor both fans and ACPI temperatures. On error, stop testing and verify that firmware control (AUTO) has resumed.

| Command | EC operation | Duration |
|---|---|---:|
| `sudo tools/check.sh` | Read EC data and fan RPM | One snapshot |
| `sudo tools/pulse.sh --max` | Request MAX via a 101 °C temperature policy | 10 s |
| `sudo tools/pulse.sh --rpm` | Request MAX and measure full-duty RPM during the final 5 s | 30 s |

## Acceptance criteria

Both MAX tests require a successful exit and `PASS` for all four `RESULT` fields.

| Field | Required observation |
|---|---|
| `both_full` | Both fans at 100% duty and above baseline RPM for at least 3 consecutive samples |
| `release` | Override cleared and native control restored |
| `sensor_frame` | After release, EC `0x10` temperature below 90 °C and within 5 °C of the highest ACPI reading |
| `duty_reduced` | Duty below the observed peak on both fans after release |

## 30-second RPM test — 2026-12-27

| Fan | Baseline RPM | Peak RPM | RPM during final 5 s |
|---|---:|---:|---:|
| 1 | 2450 | 4694 | 4658–4665 |
| 2 | 2393 | 4608 | 4576 |

| Measurement | Result |
|---|---|
| 100% duty on both fans | From 7 s through the last active sample |
| Skipped refreshes | 23 |
| AUTO restoration | First attempt |
| Duty reduction | By 33 s |
| Temperature at 37 s | EC `0x10` 47.0 °C, highest ACPI reading 46.8 °C |

### Test scope

- One GX10 unit and one firmware version
- Initial deceleration only
- Outside this run’s scope — full spin-down, firmware comparisons, sustained watcher operation and package installation
