#!/bin/sh
# Replace the logo shown by lomiri-system-compositor-spinner (the "ubuntu touch"
# logo with loading dots while Lomiri starts) with a custom one.
# RAM overlay of /usr/share/ubuntutouch-artwork; the system image is untouched.
SRC=/usr/share/ubuntutouch-artwork
OVL=/run/gta8-artwork
# mountpoint(1) only works for directories; these are also file bind mounts
# paths are resolved first: e.g. lomiri-default-background.png is a symlink and
# /proc/mounts lists the symlink target
is_mnt() { awk -v p="$(readlink -f "$1")" '$2 == p { f = 1 } END { exit !f }' /proc/self/mounts; }
unmnt() { n=0; while is_mnt "$1" && [ $n -lt 10 ]; do umount -l "$(readlink -f "$1")"; n=$((n+1)); done; }
LOGO=/userdata/gta8-fix/bootlogo/spinner_logo_dark.png
unmnt "$SRC"
[ -f "$LOGO" ] || exit 0
target=$(readlink "$SRC/ubuntu_touch_logo_dark.png")
[ -n "$target" ] || target=ubuntu_touch_logo_dark.png
rm -rf "$OVL"; cp -a "$SRC" "$OVL" || exit 0
cp "$LOGO" "$OVL/$target" && chmod 644 "$OVL/$target"
mount --bind "$OVL" "$SRC" && echo "spinner logo overlay mounted ($target)"

# black spinner background (the spinner draws lomiri-default-background.png;
# user wallpapers chosen in System Settings are separate files, unaffected)
BG=$(readlink -f /usr/share/backgrounds/lomiri-default-background.png)
NEWBG=/userdata/gta8-fix/bootlogo/spinner_background.png
unmnt "$BG"
[ -f "$NEWBG" ] && mount --bind "$NEWBG" "$BG" && echo "spinner background mounted"

# hide the loading dots: run the genuine spinner with the gta8-nodots shim.
# The genuine binary is copied fresh every boot (so OTA updates are picked up);
# the wrapper is only installed if that copy really is an ELF program.
D=/userdata/gta8-fix/bootlogo
SPIN=$(readlink -f /usr/bin/lomiri-system-compositor-spinner)
REAL=$D/real-spinner
unmnt "$SPIN"; unmnt "$REAL"
is_elf() { [ "$(head -c 4 "$1" 2>/dev/null | od -An -c | tr -d ' ')" = "177ELF" ]; }
if [ -f "$D/gta8-nodots.so" ] && [ -x "$D/spinner-wrapper.sh" ] && is_elf "$SPIN"; then
  rm -f "$REAL" && cp "$SPIN" "$REAL" && chmod 755 "$REAL"
  if is_elf "$REAL"; then
    mount --bind "$D/spinner-wrapper.sh" "$SPIN" && echo "spinner dots hidden"
  fi
fi
exit 0
