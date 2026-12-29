![Torvalds raising his middle finger](docs/torvalds.jpg)

Experimental AUTO/MAX fan control for ASUS Ascent GX10.

## Install or upgrade from Releases

For a new installation or an upgrade, download the [ARM64 package](https://github.com/edp1096/gx10-breeze/releases/download/v0.0.3/gx10-breeze_0.0.3_arm64.deb) and [SHA256SUMS](https://github.com/edp1096/gx10-breeze/releases/download/v0.0.3/SHA256SUMS). Run all four commands in the download directory. There is no need to uninstall the previous version.

```sh
sha256sum --check SHA256SUMS &&
sudo apt install "linux-headers-$(uname -r)" ./gx10-breeze_0.0.3_arm64.deb &&
sudo systemctl enable --now gx10-breeze &&
systemctl is-active gx10-breeze
```

`active` confirms the service is running. Profile 2 starts automatically on boot.

## Profiles

| Profile | MAX at or above | AUTO below |
|---|---:|---:|
| 1 | 85°C | 80°C |
| 2 (default) | 80°C | 75°C |
| 3 | 75°C | 70°C |


## Build and install from source

```sh
sudo apt install build-essential dkms "linux-headers-$(uname -r)" &&
make deb &&
sudo apt install ./dist/gx10-breeze_0.0.3_arm64.deb &&
sudo systemctl enable --now gx10-breeze
```

## Manual control

Stop the service and run one command.

```sh
sudo systemctl stop gx10-breeze
sudo gx10-breeze watch 2    # Or use sudo gx10-breeze max
```

Press Ctrl+C, then run `sudo systemctl start gx10-breeze`.

## Uninstall

```sh
sudo systemctl disable --now gx10-breeze
sudo apt purge gx10-breeze
```

## Tested hardware

| Platform | Tested version |
|---|---|
| Ubuntu arm64 | `7.0.0-1027-nvidia`, `7.0.0-1028-nvidia` |
| BIOS | `GX10DGX.0108.2026.1201.0713` |
| EC | `3.13.7.4` (`0x02000008`) |


## Sources

* [SparkBreeze](https://github.com/arthurbkeller/sparkbreeze), GPL-2.0-only.
  The kernel module adapts `kernel/dgx_spark_fan.c` including FF-A discovery,
  EC 0x10 transport, checks, telemetry and lease handling. Its upstream
  driver lineage is acknowledged in the source. GX10 changes include board
  checks, frame filtering, bounded tests and watcher renewals.
* [dgx-spark-fan-override](https://github.com/Z841973620/dgx-spark-fan-override).
  ACPI reader, threshold policy, profile tests and watcher build rules.
