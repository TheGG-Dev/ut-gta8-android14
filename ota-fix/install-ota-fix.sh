#!/bin/bash
# Install the gta8 OTA fixes on a running Ubuntu Touch (official OTA layout).
# Run ON THE TABLET as root, from a directory containing:
#   boot.img      - port kernel (UBports CI, branch halium-11.0-a14, job devel-flashable)
#   dtbo.img      - matching dtbo from the same CI job, with an unsigned AVB footer
#                   (tools/add_dtbo_footer.sh)
#   recovery.img  - recovery.img from the same CI job
# plus the scripts/units in this folder.
#
# Everything goes to /userdata/gta8-fix and /etc/systemd/system, both of which
# survive OTAs. Nothing in the read-only system image is modified.
set -euo pipefail
D=/userdata/gta8-fix
cd "$(dirname "$0")"

for f in boot.img dtbo.img recovery.img; do
  [ -f "$f" ] || { echo "missing $f" >&2; exit 1; }
done

mkdir -p "$D"
install -m 0644 boot.img dtbo.img recovery.img "$D/"
install -m 0755 gta8-guard.py gta8-halium-fix.sh gta8-wifi.sh gta8-lomiri-fix.sh gta8-hal-kick.sh gta8-repowerd-config.sh gta8-keyboard-fix.sh gta8-sdcard-mount.sh "$D/"
install -m 0644 gta8-guard.service gta8-halium-fix.service gta8-wifi.service gta8-lomiri-fix.service gta8-hal-kick.service gta8-repowerd-config.service gta8-repowerd-refresh.service gta8-keyboard-fix.service gta8-tap-to-wake.service /etc/systemd/system/
install -m 0644 99-gta8-wcn-links.rules 99-gta8-touchscreen.rules 99-gta8-sdcard-exfat.rules /etc/udev/rules.d/
mkdir -p /etc/systemd/system/sensorfwd.service.d
install -m 0644 zz-gta8-sensors.conf /etc/systemd/system/sensorfwd.service.d/
mkdir -p /etc/systemd/system/bluebinder.service.d
install -m 0644 zz-gta8-bluebinder.conf /etc/systemd/system/bluebinder.service.d/
mkdir -p /etc/systemd/system/repowerd.service.d
install -m 0644 zz-gta8-repowerd.conf /etc/systemd/system/repowerd.service.d/
systemctl daemon-reload
systemctl enable gta8-halium-fix.service gta8-wifi.service gta8-guard.service gta8-lomiri-fix.service gta8-hal-kick.service gta8-repowerd-config.service gta8-repowerd-refresh.service gta8-keyboard-fix.service gta8-tap-to-wake.service

if [ -n "${GTA8_NO_GUARD_START:-}" ]; then
  echo "Installed. The guard runs later in this boot."
  exit 0
fi
echo "Installed. Running the guard once (it writes the kernel pair + recovery and reboots if needed)..."
systemctl start gta8-guard.service || true
tail -n 5 "$D/guard.log" || true
