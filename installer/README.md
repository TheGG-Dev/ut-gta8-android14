# UBports Installer config

`gta8.yml` is a device config for the [UBports Installer](https://devices.ubuntu-touch.io/installer/).
The official installer has no config for this tablet yet. Run it with this local file:

```
ubports-installer --file gta8.yml
```

What it does:
1. Downloads `gta8-ut-bundle.zip` (the port's kernel pair and recovery, plus the
   `ota-fix` layer) from this repo's releases.
2. Flashes `boot`, `dtbo` and `recovery` with heimdall in Download Mode. The stock
   `vbmeta` stays.
3. In the Ubuntu Touch recovery, it formats userdata if *Wipe* is selected and pushes the
   fix layer to `/data/gta8-fix/bundle`, along with `gta8-firstboot.service`.
4. Installs the official system image (OTA channel) as usual.
5. On first boot, `gta8-firstboot.service` runs `install-ota-fix.sh`, which installs
   the services, then removes itself. The guard puts the port's kernel pair back
   (the OTA flashes its own) and reboots once.

## Test results (SM-X200, Windows 11, installer 0.11.2)

Run without *Wipe* on an existing install, 2026-12-24:
- heimdall 1.4.0 (bundled with the installer) works with this tablet's Unisoc
  Download Mode: PIT read (58 entries), `boot`/`dtbo`/`recovery` flashed.
- The installer's adb, push and system image steps all ran in the port recovery,
  and the installer reached "All done!".
- First boot: the first version of `gta8-firstboot.service` deadlocked the boot by
  waiting for the guard, which itself waits for boot to get further. Fixed in bundle
  `installer-2026.12.24`: the unit removes itself first and starts the guard with
  `--no-block`.
- Retest with `installer-2026.12.24`, also without *Wipe*, passed:
  1. "Installing update" in recovery, then reboot 1 (OTA kernel, board
     `ums512_wifionly`, no USB or Wi-Fi; this boot takes a few minutes).
  2. The first-boot unit installs the fix layer, and the guard restores the
     recovery and kernel pair, then reboot 2.
  3. Normal boot, with Wi-Fi, USB, rotation, Bluetooth, GPS service, keyboard and
     tap-to-wake all working and 0 failed units.
- Not tested yet: a run with *Wipe* (fresh install).

Pitfalls:
- After a heimdall command run with `--no-reboot`, the next session fails with
  "Protocol initialisation failed". Use `--resume`, or re-enter Download Mode.
- If the boot hangs, the OTA's own recovery has no USB on this board. Re-flash the
  port `boot`/`dtbo`/`recovery` with heimdall or Odin to get adb in recovery back.

## Windows driver

On Windows, heimdall needs the WinUSB driver for the tablet in Download Mode.
Zadig doesn't list the tablet while Samsung's driver is bound.
`windows-winusb.ps1 install` (run as administrator with the tablet in Download
Mode) binds Windows' built-in "WinUsb Device" driver, like Device Manager's
"Let me pick". `windows-winusb.ps1 revert` gives the device back to the Samsung
driver for Odin. Linux needs no driver.

## Building the bundle

`make-bundle.py boot.img dtbo.img recovery.img` builds `gta8-ut-bundle.zip`.
Release it and update the URL and sha256 in `gta8.yml`. Current release:
[installer-2026.12.24](https://github.com/gauranggautam/ut-gta8-android14/releases/tag/installer-2026.12.24).
