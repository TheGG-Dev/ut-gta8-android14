# Ubuntu Touch 24.04 on Galaxy Tab A8 (SM-X200) with Android 14 firmware

How I got Ubuntu Touch 24.04 (Noble) booting on a Samsung Galaxy Tab A8 10.5 (2021),
**SM-X200**, that is already on **Android 14 firmware with bootloader revision 6**
(`X200XXS6DYG6`).

The existing XDA guide targets Android 11/12 firmware. A tablet on revision 6 can't
go back to that firmware: Download mode refuses any binary with a lower revision.
Followed as written on Android 14, the guide either soft-bricks the tablet or
boot-loops. This repo documents the differences and gives scripts to work around
them.

> **Disclaimer:** Unlocking and flashing wipes the tablet and voids the warranty.
> Everything here is at your own risk. Stock firmware can always be re-flashed
> from Download mode, and that is how I recovered every time something went wrong.

## Credits

None of the Ubuntu Touch itself is mine. All credit goes to:

- **encipherdev**: the unofficial Ubuntu Touch 24 build for gta8 used here
  ([XDA thread](https://xdaforums.com/t/rom-unofficial-ubuntu-touch-24-noble-for-samsung-galaxy-tab-a8-sm-x200-sm-x205-sm-x207.4807193/)).
- **TheKit** and **UBports**: the gta8 Halium 11 device port
  ([samsung-gta8](https://gitlab.com/ubports/porting/community-ports/android11/samsung-galaxy-tab-a8/samsung-gta8),
  branch `halium-11.0-a14`; kernel
  [kernel-samsung-ums512](https://gitlab.com/ubports/porting/community-ports/android11/samsung-galaxy-tab-a8/kernel-samsung-ums512)).
- **Halium project**.

This repo only contains notes and helper scripts. No Samsung firmware and no
Ubuntu Touch images are redistributed here.

## What's different on Android 14 / bootloader revision 6

| Problem | Symptom | Fix |
|---|---|---|
| **Patched or "disabled" vbmeta** (including the one in the XDA thread). It's an old-firmware vbmeta with a flag flipped, so its RSA signature no longer verifies. | Instant boot loop into the Unisoc **"Sysdumping now… Reset mode: abnormal mode / no valid address"** screen, before any kernel starts. | **Keep the stock vbmeta.** Don't flash any vbmeta at all. Instead give every custom image an **unsigned AVB hash footer** (`--algorithm NONE`). The unlocked LK accepts those (boot state `orange`). |
| **Hard-coded data partition**: the XDA `boot.img` has `datapart=/dev/mmcblk0p56` (Android 11/12 layout). | Kernel boots, Halium initrd panics: `Failed to format wiped userdata`, then reboots. Stays on the Samsung logo. | On the Android 14 layout **userdata is `mmcblk0p53`**. Patch the cmdline with `tools/patch_boot_datapart.py`. |
| **Raw dtbo.img**: no AVB footer. | — | Add an unsigned footer: `tools/add_dtbo_footer.sh`. |
| **Odin rejects the tar**: `Can't open the specified file (Line: 2006)`. | Odin FAIL before writing. | Pack as a GNU-format tar owned by `dpi:1000`, like Samsung's files: `tools/make_odin_tar.sh`. |
| **Recovery button combo** is very hard to hit with the unlocked-bootloader warning. | Can't reach recovery. | Flash the recovery image **into the boot slot**: `tools/recovery_as_boot.sh`. A normal reboot then lands in recovery. |
| **Odin always fails at `super.img`**. | `FAIL` while writing super. | In my case it was simply a **bad USB cable**. Use a good, short data cable in a rear USB port. |

## Requirements

- SM-X200 with the **bootloader unlocked** (Developer options → OEM unlocking, then
  long-press Vol Up in the Download mode warning screen).
- Stock Android 14 firmware for SM-X200 (any region, bootloader revision ≥ 6), for
  example from samfw. Check it with `tools/md5check.py`.
- Windows: Odin 3.14+, Samsung USB driver, Android platform-tools (adb).
- [`avbtool.py`](https://android.googlesource.com/platform/external/avb/+/refs/heads/main/avbtool.py)
  and Python 3.
- Linux/macOS: Heimdall should work too, but I only tested Odin.
- From the XDA thread: `ubuntutouch-smx200.zip` (contains `boot.img`, `dtbo.img`,
  `ubuntu.img`).
- The UBports CI build for the recovery image: project
  `ubports/porting/community-ports/android11/samsung-galaxy-tab-a8/samsung-gta8`,
  branch `halium-11.0-a14`, job `devel-flashable`. It gives `recovery.img`, `boot.img`
  and `dtbo.img`.

## Steps

### 1. Flash clean stock firmware
Odin: **BL + AP + CSC** (normal CSC, not HOME_CSC). Options: only Auto Reboot.
Let it boot to the Android welcome screen once. This restores stock `vbmeta`,
which is what you want. **Do not lock the bootloader.**

### 2. Prepare images
```bash
unzip ubuntutouch-smx200.zip boot.img dtbo.img ubuntu.img

# boot: fix the data partition for the Android 14 layout
python3 tools/patch_boot_datapart.py --avbtool avbtool.py --in boot.img --out boot-patched.img

# dtbo: add unsigned AVB footer
tools/add_dtbo_footer.sh avbtool.py dtbo.img

# recovery (from the UBports CI artifacts) into the boot slot, plus dtbo
tools/recovery_as_boot.sh avbtool.py recovery.img dtbo.img
```

### 3. Boot the Ubuntu Touch recovery
Download mode → Odin → **AP** = `UT_recovery_as_boot.tar.md5`, Auto Reboot **on**.
The tablet reboots straight into the UBports recovery. `adb devices` shows it as
`recovery`, product `halium_gta8`.

### 4. Install the rootfs
```bash
tools/install_rootfs.sh ubuntu.img boot-patched.img
adb reboot
```
This formats userdata as ext4, copies `ubuntu.img` to `/data/ubuntu.img`, writes the
patched boot image and clears the recovery flag.

### 5. First boot
The Samsung logo stays on for a while and the first boot takes a few minutes. If
it seems stuck, a single forced restart helps: hold Power + Vol Down **only until
the screen goes black**. Holding longer triggers a manual sysdump.

Ubuntu Touch then shows up over USB as an RNDIS network device at
**`10.15.19.82`**. Enable *Developer mode* in System Settings to get adb.

## Debugging a failed boot (Windows)

When the Halium initrd fails, it waits in a debug mode with a telnet shell on
`192.168.2.15:23` over USB networking (USB serial `HALIUM-INITRD`).

- Windows binds that device (`VID_18D1 PID_D001`) to the ADB driver. In Device
  Manager: *Update driver → Browse → Let me pick* → **USB Composite Device**. The
  RNDIS interface then appears as a network adapter.
- Give the PC `192.168.2.1/24` on that adapter and telnet to `192.168.2.15`.
  `dmesg | grep initrd` shows why it stopped.
- The device reboots itself after a while, so be quick or script it.

## Status

Boots to Lomiri on SM-X200, firmware `X200XXS6DYG6` (XAC and INS CSC tested).
For what works, see the XDA thread. I'll add notes here as I test more.

## License

Scripts in this repository: MIT (see `LICENSE`). Linked third-party projects keep
their own licenses.
