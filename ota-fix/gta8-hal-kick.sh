#!/bin/sh
# Galaxy Tab A8 (SM-X200): restart wedged Android HALs once at boot.
#
# Android 11 init puts every service's process group under /acct (cgroup v1
# cpuacct). Ubuntu Touch 24.04 is cgroup-v2-only, so createProcessGroup() fails
# for every service, init marks them "stopping", and some HALs come up wedged:
#   vendor.sensors-hal-1-0  -> accelerometer returns -1 (no auto-rotation)
#   vendor.bluetooth-1-1    -> never registers IBluetoothHci (bluebinder waits)
#   sec_gnss_service        -> GNSS engine never starts (its firmware load ran
#                              before the gnssmodem by-name link existed)
# Killing the first instance once makes init start a fresh, working one.
# Do NOT add hwcomposer/audio HALs here: restarting those breaks display/audio.
#
# usage: gta8-hal-kick.sh <android service name>...
A="lxc-attach -n android --"
pid_of() { $A /system/bin/getprop "init.svc_debug_pid.$1" 2>/dev/null; }

for svc in "$@"; do
  i=0; P=""
  while [ $i -lt 60 ]; do                 # wait up to 30 s for the first instance
    P=$(pid_of "$svc"); [ -n "$P" ] && break
    sleep 0.5; i=$((i+1))
  done
  [ -z "$P" ] && { echo "$svc: never started, skipping"; continue; }
  if [ "$svc" = vendor.bluetooth-1-1 ] || [ "$svc" = sec_gnss_service ]; then
    # The BT HAL only comes up clean once the shared Wi-Fi/BT (WCN) chip has
    # booted its firmware, which takes several seconds after the sprdwl_ng
    # driver loads. wlan0 appearing means the chip is up.
    i=0; while [ $i -lt 60 ] && [ ! -e /sys/class/net/wlan0 ]; do sleep 0.5; i=$((i+1)); done
    sleep 8
  fi
  sleep 2
  $A /system/bin/kill -9 "$P" 2>/dev/null
  i=0
  while [ $i -lt 40 ]; do                 # wait up to 20 s for a fresh instance
    N=$(pid_of "$svc")
    if [ -n "$N" ] && [ "$N" != "$P" ]; then echo "$svc restarted ($P -> $N)"; break; fi
    sleep 0.5; i=$((i+1))
  done
  [ $i -ge 40 ] && echo "$svc did not come back"
done
sleep 2
exit 0
