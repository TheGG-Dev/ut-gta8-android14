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

## Staying on official OTA updates

Once Ubuntu Touch runs, you can move to the official UBports channel
(`24.04-1.x/arm64/android9plus/daily`) so updates come from *System Settings →
Updates*. A full OTA moves the rootfs into the `system` logical partition in `super`
(3734 MB on this tablet, enough) and deletes `/data/ubuntu.img`. Your home folder,
Libertine containers and settings survive.

**However, the official gta8 OTA (checked at build 1040, Dec 2026) is built from an
older device configuration than the port's current branch, and four things break on
the SM-X200:**

| # | What the OTA ships | Effect on SM-X200 | Fix in `ota-fix/` |
|---|---|---|---|
| 1 | `dtbo.img` + kernel from an older config | Board comes up as `ums512_wifionly`: the Wi-Fi chip is never powered (WCN SDIO reads return `0xff`, no `wlan0`). Mixing the OTA kernel with the port's dtbo hangs at the Samsung logo. | Use the port's **matching CI kernel + dtbo pair** (branch `halium-11.0-a14`). The board then comes up as `ums512_25c10`. |
| 2 | `recovery.img` with only `init.recovery.ums512_1h10.rc` | Recovery never bind-mounts `/data/cache`, so it **can't see the OTA command** and just shows its menu. No USB/adb either. | Use the port's CI `recovery.img`: it auto-applies OTAs and has adb. (Adding the missing rc to the OTA recovery made it hang, so I don't recommend patching it.) |
| 3 | halium-overlay masks `init.ums512_1h10.usb.rc` | With the port kernel (`25c10`), Android's own USB init runs and **takes the USB gadget from Ubuntu**: no USB networking. | `gta8-halium-fix`: at boot, a patched copy of `/usr/share/halium-overlay` (also masking `25c10`/`wifionly`) is bind-mounted before the Android container starts. |
| 4 | Nothing loads the Wi-Fi/BT modules | Samsung's vendor init only does `insmod /mnt/vendor/socko/sprdwl_ng.ko` when the *Android* Wi-Fi framework sets `persist.vendor.eng.sprdwl=1`. Ubuntu doesn't use it, so no `wlan0`. | `gta8-wifi`: loads `sprdwl_ng.ko` and `sprdbt_tty.ko` from the `socko` partition at boot. |

`gta8-guard` runs at every boot. If an OTA has written its own boot/dtbo/recovery, it
writes the known-good port images back (from `/userdata/gta8-fix`) and reboots once.
Everything lives in `/userdata` and `/etc/systemd/system`, which survive OTAs. The
read-only system image is never modified.

Install (on the tablet, as root, from a folder with the CI `boot.img`, `dtbo.img` with
footer, `recovery.img`, and the `ota-fix/` files):

```bash
./install-ota-fix.sh
```

Other OTA notes:
- `system-image-cli` must run as root (`sudo system-image-cli -v`). As a normal user
  it fails with a D-Bus AccessDenied.
- Partition device nodes under Ubuntu are `/dev/disk/by-partlabel/<name>`. In
  recovery they're `/dev/block/by-name/<name>`.
- The official image doesn't allow passwordless `sudo`: set a lock-screen passcode,
  which is also the `sudo` password.
- An OTA reset Lomiri's usage mode to *Windowed* once. Set it back with
  `gsettings set com.lomiri.Shell usage-mode Automatic` (tablet layout, desktop
  layout when a keyboard/mouse is connected).

When upstream rebuilds the OTA from the current branch, these fixes can be removed one
at a time. Check each new OTA's recovery for `init.recovery.ums512_25c10.rc`, its
halium-overlay for an `init.ums512_25c10.usb.rc` mask, and whether its dtbo brings up
Wi-Fi.

### More SM-X200 quirks (also in `ota-fix/`)

| Problem | Cause | Fix |
|---|---|---|
| Lomiri stays in **desktop (Windowed) mode** even with no mouse; *Automatic* mode keeps flipping to Windowed | The himax touchscreen reports itself as `Button\|Mouse\|TouchScreen`, so Lomiri always counts one "mouse" | `gta8-lomiri-fix`: RAM overlay of `/usr/share/lomiri` that counts `mice − touchscreens + touchpads`. A real mouse/keyboard still switches to desktop mode. (`99-gta8-touchscreen.rules` also drops `ID_INPUT_MOUSE`, but Lomiri classifies from raw capabilities, so the overlay is what matters.) |
| **Auto-rotation and Bluetooth dead** | Android 11 init puts every service's process group under `/acct` (cgroup v1 `cpuacct`). Ubuntu 24.04 is cgroup-v2-only, so `createProcessGroup()` fails (EROFS) for every service and init marks them `stopping`. The first sensors-HAL and Bluetooth-HAL instances come up wedged (`setActive(ACCELEROMETER) -> -1`; `bluebinder` waits forever for `IBluetoothHci`) | `gta8-hal-kick.service` (root; sensorfwd's sandbox lacks `CAP_KILL`) kills each wedged HAL once so init starts a working one. The BT HAL is only restarted once the shared Wi-Fi/BT (WCN) chip is up (`wlan0` exists + a few seconds). `zz-gta8-sensors.conf` / `zz-gta8-bluebinder.conf` order sensorfwd and bluebinder after it |
| **No auto-brightness** (no *Adjust automatically* switch) | repowerd only reads `/usr/share/repowerd/device-configs/config-<device>.xml`; the device resolves to `halium_arm64`, so it uses `config-default.xml`: `config_automatic_brightness_available=false`, empty curve. It also starts before sensorfwd is ready, times out and falls back to a `NullLightSensor`. The light sensor itself works (`dual_light` in the HAL) | `gta8-repowerd-config`: RAM overlay of that dir enabling auto-brightness with a 25-step log-spaced lux curve (power-0.8 brightness, smooth steps), slider minimum 25, dim 20. `gta8-repowerd-refresh` restarts repowerd once after sensorfwd. `zz-gta8-repowerd.conf` adds `Restart=on-failure` (repowerd aborts if restarted while its old D-Bus names are still held) |
| **Bluetooth radio soft-blocked / placeholder address** | rfkill soft block at first boot; bluebinder can't read Samsung's `/efs/bluetooth/bt_addr` | `rfkill unblock bluetooth` once (state persists). The real address can be copied from the `sec_efs` partition to `/var/lib/bluetooth/board-address`, but this vhci bridge keeps the placeholder address. Bluetooth still works |
| **GPS never gets a fix** (`gnss_status 0`) | Same `/acct` problem: the first `sec_gnss_service` instance comes up wedged and never loads the GNSS firmware | `gta8-hal-kick` also restarts `sec_gnss_service` once the WCN chip is up. Afterwards the firmware loads (`gnss_status 1`) |
| **Double-tap to wake does nothing** even with the Lomiri setting on | The touch IC's wake gesture (Samsung "aot") is off after every boot | `gta8-tap-to-wake.service` sends `aot_enable,1` to `/sys/class/sec/tsp/cmd` at boot |
| **On-screen keyboard takes half the screen** in landscape | lomiri-keyboard's tablet layout uses 47% of the screen height in landscape and 31% in portrait | `gta8-keyboard-fix`: RAM overlay of the keyboard plugin with 36% / 26% and a slimmer word ribbon (closer to Gboard). Override with `KB_LANDSCAPE`, `KB_PORTRAIT`, `KB_RIBBON` in the unit |
| **exFAT SD cards don't mount** | The Samsung kernel has no `exfat` driver, only its own `sdfat` driver (which also reads exFAT), and udisks2 doesn't know it | `99-gta8-sdcard-exfat.rules` hides exFAT cards from udisks2 and mounts them with `gta8-sdcard-mount.sh` (`mount -t sdfat`) at `/media/phablet/<label>`. To format a card as exFAT, use `mkfs.exfat` from Ubuntu's `exfatprogs` package (`dpkg-deb -x` into a temporary folder; the system image doesn't include it) |

### Known issue: Android services under cgroup v2

The `/acct` problem above affects almost all Android services (camera service and
provider, audio HAL, hwcomposer, ...), but most keep working because init simply
can't stop them. I tried giving the container a real `/acct` before it starts: a
plain tmpfs, and a controller-less named cgroup v1 hierarchy
(`mount -t cgroup -o none,name=...`). Both fixed the process groups, but then init
really restarts services that it used to leave alone, and hwcomposer and the audio
HAL crash-loop, so the display never comes up. Not included until that's understood.

## Security hardening

- **World-writable `/etc/systemd/system`.** The OTA device tarball ships directories
  with mode 0777, and `/etc/systemd/system` is a persistent writable path. Any user
  process could drop a unit there and get root at the next boot. `gta8-guard` now
  removes group/world write from `/etc/systemd/system`, `/etc/udev/rules.d`,
  `/etc/ssh` and `/userdata/gta8-fix` at every boot. (`/`, `/etc`, `/usr` also show
  0777 but they're on the read-only system partition.)
- **Firewall.** `ufw` fails at boot because `ip6tables` needs a kernel module this
  kernel lacks. Set `IPV6=no` in `/etc/default/ufw`, then `ufw --force enable` with
  `default deny incoming`, `allow in on usb0` and
  `allow from <your LAN> to any port 22 proto tcp`.
- **SSH.** Key-only (`PasswordAuthentication no` is the UT default). Restrict it to
  IPv4 so the firewall covers it: `AddressFamily inet` in
  `/etc/ssh/sshd_config.d/`.
- Audit result on my tablet: outgoing connections only from the browser and
  `lomiri-push-service`. No unexpected listeners beyond sshd, local DNS/DHCP helpers
  and Android's `mdnsd` (now firewalled).

## Performance notes

- zram swap (2 GB, lzo-rle) is already configured by the image. `gta8-guard` sets
  `vm.swappiness=100` at boot, which suits compressed RAM swap on a 2.4 GB device.
- CPU governor is `schedutil` on both clusters (6×A55 + 2×A75 at 2 GHz), which is fine.
- Auto-brightness: see the table above (repowerd config overlay). Turn it on in
  *System Settings → Brightness & Display → Adjust automatically*.
- repowerd's performance booster logs `No PowerHAL interface found`: the vendor
  ships only the AIDL `android.hardware.power.IPower/default`, while this repowerd
  only speaks HIDL `android.hardware.power@1.0`. No touch boost; normal
  `schedutil` scaling still applies.

## Extras: Android-style navigation bar

> Note: the nav bar and `gta8-lomiri-fix` both overlay `/usr/share/lomiri`. Use one
> or the other, or merge the two patches into one overlay.

`extras/navbar/` adds a Back / Home / Recents bar to Lomiri:
- Home calls Lomiri's own `showHome()`; Recents opens the app spread.
- Back sends the system Back key through a small uinput helper that only listens on
  `127.0.0.1`.
- Like the device fix, it never touches the system image. At each boot it copies the
  installed `/usr/share/lomiri` to RAM, patches the copy and bind-mounts it. If a future
  Lomiri no longer matches the patch, it leaves Lomiri untouched.

Put the files in `/userdata/navbar/` and copy both `.service` files to
`/etc/systemd/system/`.

## Extras: boot logo

`extras/bootlogo/` replaces the Samsung picture that stays on screen for most of
the boot, and the dots spinner, with your own image. The signed bootloader and the
`logo`/`param` partitions are not touched (changing those bricks the device).

- The bootloader leaves its splash in reserved memory (`logobuffer@9e000000`,
  1200x1920 BGRA, portrait) and the display driver scans it out until the compositor
  draws its first frame. `gta8logo.c` is a tiny module that exposes that buffer as
  `/dev/gta8logo`. It accepts **one** write per boot, only in the first 20 s, because
  the memory is given back to the kernel after the first frame.
- `gta8-bootlogo.service` writes `/userdata/gta8-fix/bootlogo/bootlogo.raw`
  (1200x1920, BGRA, alpha 255; rotate a landscape design 90° clockwise) early in boot.
- `gta8-spinner-logo.service` swaps the spinner's logo and background through RAM
  overlays, and `gta8-nodots.c` (an `LD_PRELOAD` shim used by `spinner-wrapper.sh`)
  stops the spinner drawing its dots.

Build the module against the port's kernel source (`kernel-samsung-ums512`, branch
`halium-11.0-a14-firmware`, after `make modules_prepare`). Images are not included:
make your own artwork.

## Extras: Libertine apps at the right size

Xwayland reports 96 dpi, so desktop apps in Libertine start tiny on this 216 dpi
panel. `extras/libertine-hidpi.py` sets the scale for Firefox, VLC, LibreOffice and
VS Code inside the container. Run it again after app updates. Firefox also needs
software rendering in the container (`LIBGL_ALWAYS_SOFTWARE=1`,
`MOZ_ENABLE_WAYLAND=0`), or it shows a blank window.

## UBports Installer

A draft installer config is in [`installer/`](installer/). It flashes the port images, installs the official system image and adds the fix layer on first boot. Tested end to end from stock Android 14 firmware (Odin, unlock, installer with *Wipe Userdata*) and as a reinstall without wipe. See the full test report there.

## Status

On SM-X200, firmware `X200XXS6DYG6` (XAC and INS CSC tested), official OTA build 1040
with the `ota-fix` layer:
- Working: display and touch, Lomiri tablet mode (desktop mode with keyboard/mouse),
  Wi-Fi (2.4/5 GHz), Bluetooth (scans and finds devices), speakers, microphone,
  auto-rotation, auto-brightness, camera (front/back), sleep/wake, double-tap to wake, microSD, battery/charging, buttons, cover sensor,
  USB networking, SSH, adb, Libertine desktop apps (Firefox, VLC, LibreOffice,
  VS Code).
- Not verified yet: GPS fix (outdoors), wired headphones audio.
- OTA updates: download and install through the port's recovery; the guard restores
  the kernel pair afterwards.

## License

Scripts in this repository: MIT (see `LICENSE`). Linked third-party projects keep
their own licenses.
