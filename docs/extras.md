# Optional extras

None of these are installed by the UBports Installer. Add them by hand if you want them.

## Custom boot logo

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

## Libertine desktop apps at the right size

Xwayland reports 96 dpi, so desktop apps in Libertine start tiny on this 216 dpi
panel. `extras/libertine-hidpi.py` sets the scale for Firefox, VLC, LibreOffice and
VS Code inside the container. Run it again after app updates. Firefox also needs
software rendering in the container (`LIBGL_ALWAYS_SOFTWARE=1`,
`MOZ_ENABLE_WAYLAND=0`), or it shows a blank window.

## Android-style navigation bar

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
