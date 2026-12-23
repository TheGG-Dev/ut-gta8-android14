#!/usr/bin/env bash
# Install the Ubuntu Touch rootfs from the UBports recovery over adb.
# Does by hand what the XDA zip's update-binary does, but works from the
# Android 14 partition layout (userdata = by-name/userdata, whatever its number).
#
# Run with the tablet booted into the Ubuntu Touch recovery (`adb devices`
# shows it as "recovery").
#
# Usage: ./install_rootfs.sh ubuntu.img boot-patched.img
#
# WARNING: formats the userdata partition. Everything on it is erased.
set -euo pipefail
export MSYS_NO_PATHCONV=1   # Git Bash on Windows: don't rewrite /data paths

rootfs="$1"; boot="$2"

adb get-state | grep -q recovery || { echo "tablet is not in recovery" >&2; exit 1; }

echo "[1/5] formatting userdata as ext4"
adb shell 'umount /data 2>/dev/null; umount /dev/block/by-name/userdata 2>/dev/null;
  mke2fs -F -t ext4 /dev/block/by-name/userdata && mkdir -p /data &&
  mount -t ext4 /dev/block/by-name/userdata /data && df -h /data'

echo "[2/5] pushing ubuntu.img (3.5 GB)"
adb push "$rootfs" /data/ubuntu.img
local_md5="$(md5sum "$rootfs" | cut -d' ' -f1)"
remote_md5="$(adb shell md5sum /data/ubuntu.img | cut -d' ' -f1)"
[ "$local_md5" = "$remote_md5" ] || { echo "checksum mismatch" >&2; exit 1; }

echo "[3/5] setup flags"
adb shell 'touch /data/.writable_image && mkdir -p /data/android-data'

echo "[4/5] writing boot image"
adb push "$boot" /tmp/boot.img
adb shell 'dd if=/tmp/boot.img of=/dev/block/by-name/boot bs=4096 && sync'

echo "[5/5] clearing misc (recovery flag) and unmounting"
adb shell 'dd if=/dev/zero of=/dev/block/by-name/misc bs=4096 count=256 2>/dev/null;
  sync; umount /data; sync'

echo "done. reboot with: adb reboot"
