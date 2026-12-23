#!/bin/sh
# Galaxy Tab A8 (SM-X200): enable auto-brightness in repowerd.
#
# repowerd reads /usr/share/repowerd/device-configs/config-<device>.xml and
# falls back to config-default.xml, which has
# config_automatic_brightness_available=false and no brightness curve. The
# tablet does have a working light sensor ("dual_light" in the sensors HAL),
# so patch a RAM copy of the config dir and bind-mount it before repowerd
# starts. Read-only image untouched; if the pattern changes, nothing is done.
SRC=/usr/share/repowerd/device-configs
OVL=/run/gta8-repowerd-configs
while mountpoint -q "$SRC"; do umount "$SRC" || umount -l "$SRC"; done
[ -f "$SRC/config-default.xml" ] || exit 0
rm -rf "$OVL"; cp -a "$SRC" "$OVL" || exit 0
python3 - "$OVL/config-default.xml" <<'EOF' || { rm -rf "$OVL"; exit 0; }
import re, sys
p = sys.argv[1]
s = open(p).read()
s, n = re.subn(r'(<bool name="config_automatic_brightness_available">)false(</bool>)', r'\1true\2', s)
if n != 1:
    sys.exit(1)
# Fine-grained curve: ~25 log-spaced lux thresholds so each step is a small
# brightness change (repowerd steps between levels and adds its own
# debounce/hysteresis/transition on top). Backlight follows a perceptual
# (power 0.8) curve from FLOOR to 255. FLOOR is also the slider minimum, so
# the screen never gets uncomfortably dark.
import math
FLOOR, DIM = 25, 20
lux = [round(2 * (15000 / 2) ** (i / 24)) for i in range(25)]
lux = sorted(set(lux))
n = len(lux) + 1
bl = [round(FLOOR + (255 - FLOOR) * (i / (n - 1)) ** 0.8) for i in range(n)]
for key, val in (("config_screenBrightnessSettingMinimum", FLOOR),
                 ("config_screenBrightnessDim", DIM)):
    s, k = re.subn(r'(<integer name="%s">)\d+(</integer>)' % key, r'\g<1>%d\2' % val, s)
    if k != 1:
        sys.exit(1)
def arr(name, vals):
    return '<integer-array name="%s">%s</integer-array>' % (
        name, "".join("<item>%d</item>" % v for v in vals))
for name, vals in (("config_autoBrightnessLevels", lux),
                   ("config_autoBrightnessLcdBacklightValues", bl)):
    s, n = re.subn(r'<integer-array name="%s">.*?</integer-array>' % name, arr(name, vals), s, flags=re.S)
    if n != 1:
        sys.exit(1)
open(p, "w").write(s)
EOF
mount --bind "$OVL" "$SRC" && echo "repowerd auto-brightness config mounted"
exit 0
