
![Torvalds raising his middle finger](docs/torvalds.jpg)

Experimental AUTO/MAX fan control for ASUS Ascent GX10.

| Platform | Tested version |
|---|---|
| Ubuntu arm64 | `7.0.0-1027-nvidia` |
| BIOS | `GX10DGX.0108.2026.1201.0713` |
| EC | `3.13.7.4` (`0x02000008`) |

Stop and disable other fan controllers first.

## Install from a release

Download the [ARM64 package](https://github.com/edp1096/gx10-breeze/releases/download/v0.0.1/gx10-breeze_0.0.1_arm64.deb) and [SHA256SUMS](https://github.com/edp1096/gx10-breeze/releases/download/v0.0.1/SHA256SUMS) into the same directory. The package includes `nvfanwatch` and the DKMS module source.

Run these commands in the download directory.

```sh
sha256sum --check --ignore-missing SHA256SUMS &&
sudo apt install "linux-headers-$(uname -r)" ./gx10-breeze_0.0.1_arm64.deb
```

Continue with [Usage](#usage).

## Build and install

```sh
sudo apt install build-essential dkms "linux-headers-$(uname -r)"
make deb
sudo apt install ./dist/gx10-breeze_0.0.1_arm64.deb
```

## Usage

```sh
gx10-breeze status
sudo gx10-breeze watch 2   # Automatic control
sudo gx10-breeze max       # Maximum cooling
```

Run one controller at a time. Press Ctrl+C to restore firmware control.

| Profile | MAX at or above | AUTO below |
|---|---:|---:|
| 1 | 85°C | 80°C |
| 2 (default) | 80°C | 75°C |
| 3 | 75°C | 70°C |

## Run at boot

```sh
sudo systemctl enable --now gx10-breeze
systemctl status gx10-breeze
```

## Uninstall

```sh
sudo systemctl disable --now gx10-breeze
sudo apt purge gx10-breeze
```

[Hardware tests](TESTING.md) · [GPL-2.0-only](LICENSE)

## Sources

* [SparkBreeze](https://github.com/arthurbkeller/sparkbreeze), GPL-2.0-only.
  The kernel module adapts `kernel/dgx_spark_fan.c` including FF-A discovery,
  EC 0x10 transport, checks, telemetry and lease handling. Its upstream
  driver lineage is acknowledged in the source. GX10 changes include board
  checks, frame filtering, bounded tests and watcher renewals.
* [dgx-spark-fan-override](https://github.com/Z841973620/dgx-spark-fan-override).
  ACPI reader, threshold policy, profile tests and watcher build rules.
