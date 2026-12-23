#!/bin/sh
# Load the SM-X200 Wi-Fi (and Bluetooth) kernel modules.
# On Android these are insmod'ed by vendor init when the Android Wi-Fi
# framework sets persist.vendor.eng.sprdwl=1. Ubuntu Touch doesn't use that
# framework, so nothing loads them and wlan0 never appears.
# The modules live on Samsung's "socko" partition, which the Android
# container mounts at /mnt/vendor/socko.
KO=/mnt/vendor/socko
for i in $(seq 1 60); do
  [ -f "$KO/sprdwl_ng.ko" ] && break
  sleep 1
done
for m in sprdwl_ng sprdbt_tty; do
  grep -q "^$m " /proc/modules || insmod "$KO/$m.ko" && echo "loaded $m"
done
exit 0
