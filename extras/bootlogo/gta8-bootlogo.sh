#!/bin/sh
# Galaxy Tab A8: replace the picture that stays on screen while Ubuntu boots.
# Runs very early (before the Android container/compositor). The gta8logo
# module only accepts one write, and only in the first 20 s after boot.
D=/userdata/gta8-fix/bootlogo
MODE=${1:-write}
insmod "$D/gta8logo.ko" 2>/dev/null
[ -c /dev/gta8logo ] || { echo "no /dev/gta8logo"; exit 0; }
if [ "$MODE" = dump ]; then
  dd if=/dev/gta8logo of="$D/boot-dump.bin" bs=1M status=none && echo "dumped logo memory"
  exit 0
fi
up=$(cut -d. -f1 /proc/uptime)
[ "$up" -lt 18 ] || { echo "too late in boot (${up}s), skipping"; exit 0; }
[ -f "$D/bootlogo.raw" ] || exit 0
dd if="$D/bootlogo.raw" of=/dev/gta8logo bs=1M status=none && echo "boot logo written at ${up}s"
exit 0
