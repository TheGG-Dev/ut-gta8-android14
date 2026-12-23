# Ubuntu Touch on the Galaxy Tab A8 (SM-X200)

Install **Ubuntu Touch 24.04** on a Samsung Galaxy Tab A8 10.5" (2021), Wi-Fi model
**SM-X200**, that runs **Android 14 firmware** (bootloader revision 6, e.g.
`X200XXS6DYG6`), and keep getting the **official Ubuntu Touch updates**.

The official Ubuntu Touch image for this tablet doesn't work as-is on Android 14
firmware: no Wi-Fi, no USB, no rotation, and its recovery can't install updates.
This repo provides a [UBports Installer](https://devices.ubuntu-touch.io/installer/)
config and a small fix layer that make it work, and that keep working after each
update.

> **Warning:** unlocking the bootloader and installing Ubuntu Touch **erases
> everything on the tablet** and voids the warranty. You can always go back to
> Android by flashing the stock firmware with Odin.

## What works

| | |
|---|---|
| ✅ Works | Display and touch, tablet mode (desktop mode when a keyboard or mouse is connected), Wi-Fi 2.4/5 GHz, Bluetooth, speakers, microphone, front and back cameras, auto-rotation, auto-brightness, sleep/wake, double-tap to wake, microSD (FAT32 and exFAT), battery and charging, buttons, cover sensor, USB networking, SSH, adb, official OTA updates |
| ❓ Not tested yet | GPS fix outdoors (the GPS service starts and loads its firmware), wired headphones |
| ❌ Known limits | USB-C is USB 2.0 only (hardware). The bootloader can't be re-locked while Ubuntu Touch is installed. The Samsung "bootloader unlocked" warning at power-on can't be removed. |

Tested on SM-X200 with stock firmware `X200XXS6DYG6` (XAC and INS regions) and the
official channel `24.04-1.x/arm64/android9plus/daily`, build 1040.

## What you need

- A Galaxy Tab A8 **SM-X200** (Wi-Fi model) on **Android 14** firmware.
- A Windows PC. Linux should work too, but I've only tested Windows.
- A **good USB data cable.** A bad cable makes Odin and heimdall fail partway
  through.
- [UBports Installer](https://github.com/ubports/ubports-installer/releases) 0.11 or
  newer.
- [`gta8.yml`](installer/gta8.yml), the installer config from this repo, and
  [`windows-winusb.ps1`](installer/windows-winusb.ps1) on Windows.
- To restore Android first (recommended): the stock firmware for your SM-X200 (any
  region) and Odin 3.14 or newer with the Samsung USB driver.

## Install

### 1. Start from stock Android 14 (recommended)

If the tablet runs anything other than stock Android 14, or you're not sure,
flash the stock firmware first:

1. Open Odin and load **BL**, **AP** and **CSC**. Use the normal `CSC_...` file,
   not `HOME_CSC`, for a clean factory reset.
2. Put the tablet in **Download Mode**: power it off, hold **Volume Up + Volume
   Down** and plug in the USB cable, then press **Volume Up** to continue.
3. Click **Start** and wait for **PASS** ("All threads completed. succeed 1 /
   failed 0").

### 2. Unlock the bootloader

1. Let Android start. You can skip almost all of the setup, but **connect to
   Wi-Fi**: the OEM unlocking switch only appears once the tablet has been online.
2. Settings → About tablet → Software information → tap **Build number** 7 times.
3. Settings → **Developer options** → turn on **OEM unlocking**.
4. Power off and enter **Download Mode** as above. On the blue warning screen,
   **long-press Volume Up**, then press **Volume Up** again to confirm the unlock.
   The tablet wipes itself and restarts.
5. Skip the Android setup, power off, and enter **Download Mode** again. This time
   just short-press **Volume Up** to continue.

### 3. Set up the USB driver (Windows only)

The installer flashes the tablet with **heimdall**, which needs the WinUSB driver
instead of Samsung's. With the tablet in Download Mode, open PowerShell **as
administrator** and run:

```powershell
powershell -ExecutionPolicy Bypass -File windows-winusb.ps1 install
```

This only changes the driver for the tablet's Download Mode. Odin needs the
Samsung driver back, so before using Odin again run the same script with `revert`
(with the tablet in Download Mode).

### 4. Run the UBports Installer

Start the installer with this repo's config:

```powershell
ubports-installer --file gta8.yml
```

Then:

1. Click **My device is unlocked**, then **Install**.
2. Leave the channel on **24.04-1.x/daily** and tick **Wipe Userdata**.
3. When it asks for Download Mode, the tablet is already there. Click
   **Continue**.
4. After flashing, the tablet restarts. **Hold Power + Volume Up** until the Ubuntu
   Touch recovery appears, then click **Continue** in the installer.
5. The installer formats the tablet, copies the fixes and the system image, and
   reports **"All done!"**.

### 5. First boot

Leave the USB cable plugged in and don't press anything:

1. The recovery shows **"Installing update"**, then the tablet restarts.
2. The **first boot takes a few minutes** on the boot logo. During this boot the fix
   layer installs itself and puts the correct kernel in place, then the tablet
   **restarts once more** by itself.
3. The **Ubuntu Touch welcome screen** appears. Done!

### 6. After the welcome screen

- **Set a passcode**: it's also your `sudo` password.
- Optional: turn on **Developer Mode** (System Settings → About) for adb and SSH.
- If Bluetooth shows as off and won't turn on, run `sudo rfkill unblock bluetooth`
  once.

## Updates

Install updates normally from **System Settings → Updates**. Each official update
writes its own kernel and recovery, which don't work on this tablet. At the next
boot the guard service puts the working ones back and restarts once by itself. That
extra restart after each update is expected.

## Troubleshooting

| Problem | What to do |
|---|---|
| Odin or heimdall fails partway through | Try another USB cable and port. It was a bad cable every time for me. |
| Installer: "Protocol initialisation failed" | Restart the tablet into Download Mode (hold Power + Volume Down, then Volume Up + Volume Down) and click **Try again**. |
| Odin doesn't see the tablet | Switch the driver back: `windows-winusb.ps1 revert` with the tablet in Download Mode. |
| Stuck on the boot logo for more than 10 minutes | Hold Power + Volume Down to restart it. If it still hangs, flash `boot.img`, `dtbo.img` and `recovery.img` from the bundle zip in the [latest release](https://github.com/gauranggautam/ut-gta8-android14/releases) with heimdall (`heimdall flash --boot boot.img --dtbo dtbo.img --recovery recovery.img`), then run the installer again. |
| No unlock option in Download Mode | OEM unlocking isn't on yet. Go back to step 2 and connect to Wi-Fi first. |
| A reboot ends with the tablet off | It happens occasionally. Press Power to start it. |

More detail: [installer notes and test reports](installer/README.md).

## How it works

The official image is fine apart from a few device-specific problems. The
[`ota-fix/`](ota-fix/) layer fixes them at every boot without changing the read-only
system image, so it keeps working through updates:

- **guard:** after each update, writes back the working kernel, dtbo and recovery.
- **Wi-Fi and Bluetooth:** loads the Wi-Fi and Bluetooth drivers and keeps Android
  from taking over USB.
- **rotation, Bluetooth, GPS:** restarts Android services that start stuck because
  Ubuntu 24.04 uses cgroup v2.
- **tablet mode:** stops the touchscreen being counted as a mouse, which forced
  desktop mode.
- **brightness:** auto-brightness curve and a smoother slider.
- **keyboard:** a more compact on-screen keyboard.
- **double-tap to wake:** switches on the touch chip's wake gesture.
- **exFAT SD cards:** mounts them through the kernel's `sdfat` driver.
- **security:** tightens permissions on writable system folders at every boot.

Details and the reasoning behind each fix: [technical notes](docs/technical-notes.md).

## More

- [Manual install](docs/manual-install.md): the route without the UBports Installer,
  plus how to debug a failed boot.
- [Optional extras](docs/extras.md): custom boot logo, an Android-style navigation
  bar, and scaling for Libertine desktop apps.
- [Installer notes](installer/README.md): how the installer config works, full test
  reports and how to build the bundle.

## Repository layout

| Folder | Contents |
|---|---|
| [`installer/`](installer/) | UBports Installer config (`gta8.yml`), first-boot service, Windows driver script, bundle builder |
| [`ota-fix/`](ota-fix/) | The fix layer (services, scripts, udev rules) installed on the tablet |
| [`extras/`](extras/) | Optional boot logo, navigation bar and Libertine scaling |
| [`tools/`](tools/) | Helper scripts for the manual install |
| [`docs/`](docs/) | Manual install, technical notes, extras |

The installer downloads its bundle (the port's kernel, dtbo and recovery, plus
`ota-fix/`) from this repo's [releases](https://github.com/gauranggautam/ut-gta8-android14/releases).
No Samsung firmware is redistributed.

## Credits

None of Ubuntu Touch itself is mine. All credit goes to:

- **TheKit** and **UBports**: the gta8 Halium 11 device port
  ([samsung-gta8](https://gitlab.com/ubports/porting/community-ports/android11/samsung-galaxy-tab-a8/samsung-gta8),
  branch `halium-11.0-a14`; kernel
  [kernel-samsung-ums512](https://gitlab.com/ubports/porting/community-ports/android11/samsung-galaxy-tab-a8/kernel-samsung-ums512)),
  and the UBports Installer.
- **encipherdev**: the unofficial Ubuntu Touch 24 build for gta8
  ([XDA thread](https://xdaforums.com/t/rom-unofficial-ubuntu-touch-24-noble-for-samsung-galaxy-tab-a8-sm-x200-sm-x205-sm-x207.4807193/)),
  where this started.
- The **Halium** project.

## License

The scripts and configs in this repository are MIT licensed (see [`LICENSE`](LICENSE)).
Linked third-party projects keep their own licenses.
