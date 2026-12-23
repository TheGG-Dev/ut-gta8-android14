#!/bin/sh
# Lomiri usage-mode fix for Galaxy Tab A8 (SM-X200).
#
# The himax touchscreen reports Button|Mouse|TouchScreen, so Lomiri's Automatic
# mode always sees a "mouse" and switches to desktop (Windowed) mode. Patch a
# RAM copy of the installed Lomiri so touchscreens aren't counted as mice, and
# bind-mount it. Never touches the read-only image; if the pattern isn't found
# (newer Lomiri), stock Lomiri is left alone.
SRC=/usr/share/lomiri
OVL=/run/gta8-lomiri
OLD='readonly property int pointerInputDevices: miceModel.count + touchPadModel.count'
NEW='readonly property int pointerInputDevices: Math.max(0, miceModel.count - touchScreensModel.count) + touchPadModel.count // gta8: touchscreen also reports Mouse'

while mountpoint -q "$SRC"; do umount "$SRC" || umount -l "$SRC"; done
grep -qF "$OLD" "$SRC/OrientedShell.qml" || { echo "gta8-lomiri-fix: pattern not found, leaving stock Lomiri"; exit 0; }
rm -rf "$OVL"
cp -a "$SRC" "$OVL" || exit 0
python3 - "$OVL/OrientedShell.qml" "$OLD" "$NEW" <<'EOF'
import sys
p, old, new = sys.argv[1:4]
s = open(p).read()
open(p, "w").write(s.replace(old, new, 1))
EOF
mount --bind "$OVL" "$SRC" && echo "gta8-lomiri-fix: mounted"
exit 0
