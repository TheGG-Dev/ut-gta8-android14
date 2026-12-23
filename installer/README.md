# UBports Installer config (work in progress, not tested yet)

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

Open points:
- heimdall support for this Unisoc download mode isn't confirmed yet (check with
  `heimdall print-pit`). Odin works.
- The bundle is released as
  [installer-2026.12.23](https://github.com/gauranggautam/ut-gta8-android14/releases/tag/installer-2026.12.23).
  `make-bundle.py boot.img dtbo.img recovery.img` builds a new one. Update the URL
  and sha256 in `gta8.yml` after releasing it.
- On Windows, heimdall needs the WinUSB driver for the tablet in Download Mode
  (Zadig). Odin needs the Samsung driver, so switch it back in Device Manager before
  using Odin again. Linux needs no driver.
