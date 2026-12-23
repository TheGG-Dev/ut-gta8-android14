#!/bin/sh
# Device-fix layer for Galaxy Tab A8 (SM-X200) on official Ubuntu Touch OTAs.
#
# The official gta8 OTA ships halium-overlay files for the old board name
# ums512_1h10. The SM-X200 comes up as ums512_25c10 (port kernel/dtbo) or
# ums512_wifionly, so Android's own USB init rc isn't masked and it takes the
# USB gadget away from Ubuntu. This builds a patched copy of the overlay in RAM
# (from whatever the current OTA installed) and bind-mounts it before the
# Android container starts. Never touches the read-only system image.
SRC=/usr/share/halium-overlay
OVL=/run/gta8-halium-overlay
HW=$SRC/vendor/etc/init/hw

while mountpoint -q "$SRC"; do umount "$SRC" || umount -l "$SRC"; done
[ -d "$SRC" ] || exit 0
rm -rf "$OVL"
cp -a "$SRC" "$OVL" || exit 0
mkdir -p "$OVL/vendor/etc/init/hw"
for b in ums512_1h10 ums512_25c10 ums512_wifionly; do
  : > "$OVL/vendor/etc/init/hw/init.$b.usb.rc"     # empty file = masked
done
mount --bind "$OVL" "$SRC" && echo "gta8 halium overlay fix mounted"
exit 0
