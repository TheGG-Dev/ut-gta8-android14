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

### Full install from stock firmware (with *Wipe Userdata*), 2026-12-24

1. **Stock firmware:** Odin 3.14.4 flashed `X200XXS6DYG6` (XAC) with BL + AP + CSC,
   which is a full factory reset. Odin reported "All threads completed (succeed 1 /
   failed 0)". Then: Android setup skipped, Wi-Fi on, Developer options → OEM
   unlocking on, and in Download Mode long-press Volume Up → unlock (this wipes).
2. **Download Mode:** Volume Up + Volume Down with USB plugged in. On Windows, bind
   WinUSB first (`windows-winusb.ps1 install`).
3. **Installer** (`ubports-installer --file gta8.yml`), channel
   `24.04-1.x/daily`, *Wipe Userdata* ticked:
   - heimdall flashes `boot`, `dtbo`, `recovery`, then the tablet restarts. Hold
     Power + Volume Up to enter the Ubuntu Touch recovery.
   - In recovery the installer unmounts userdata, formats it as ext4 (stock uses
     f2fs), restores the `/data/cache` → `/cache` bind mount, pushes the fix layer
     and the system image, and reboots to recovery.
   - Recovery: "Installing update", then reboot.
4. **Boot 1 (OTA kernel, a few minutes on the logo):** `gta8-firstboot` installs the
   fix layer, and the guard restores the recovery and kernel pair, then reboots.
5. **Boot 2:** Ubuntu Touch welcome screen. Results:
   - build 1040 installed;
   - all `gta8-*` services active and 0 failed units;
   - Wi-Fi and Bluetooth drivers loaded;
   - sensors, Bluetooth and GNSS HALs restarted;
   - compact keyboard and tap-to-wake on;
   - tablet mode (Staged) by default.

Bugs found and fixed in this run:
- Formatting failed because the recovery keeps userdata mounted. Fix: `umount -l
  /cache` and `/data` first. Toybox `umount` needs the mount point, not the device.
- Mounting userdata itself at `/cache` let the installer's cache cleanup
  (`rm -rf /cache/*`) delete the pushed fix layer, and the system image went to
  the wrong folder. Fix: bind-mount `/data/cache` on `/cache`, as the recovery does.
- With the installer's standard `wipe` option, the recovery's update script also
  runs `format data`, which deletes everything in `/data` except `/data/cache`,
  including the fix layer. Fix: this config uses its own option, `format_userdata`,
  and formats before pushing.
- Flashing a `misc` "boot-recovery" message to skip the button press made heimdall
  report an error at the end of the transfer. Removed.

Known quirks:
- The official image's root filesystem has mode 777 on `/`, `/etc` and `/usr`. It is
  mounted read-only, so this can't be exploited for writing; the guard fixes the
  writable paths.
- One `systemctl reboot` powered the tablet off instead of restarting it (clean
  shutdown in the log). Pressing Power starts it normally.

### Without wipe (reinstall over an existing install), 2026-12-24

- heimdall 1.4.0 (bundled with the installer) works with this tablet's Unisoc
  Download Mode: PIT read (58 entries), `boot`/`dtbo`/`recovery` flashed.
- First version of `gta8-firstboot.service` deadlocked the boot by waiting for the
  guard. Fixed: the unit removes itself first and starts the guard with
  `--no-block`. The retest passed (2 reboots, then a normal boot with all fixes).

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
[installer-2026.12.24.3](https://github.com/gauranggautam/ut-gta8-android14/releases/tag/installer-2026.12.24.3).
