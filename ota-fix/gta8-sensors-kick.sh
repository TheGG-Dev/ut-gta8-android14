#!/bin/sh
# Galaxy Tab A8 (SM-X200): get a working Android sensors HAL before sensorfwd.
#
# Inside the Halium LXC container, Android init fails createProcessGroup() for
# vendor.sensors-hal-1-0 ("Read-only file system"), marks it "stopping" and the
# first HAL instance ends up wedged: every setActive/setDelay returns -1, so
# there's no accelerometer and no auto-rotation. Killing that instance once
# (from the host, since init's group-kill can't reach it) makes init start a
# fresh one that works.
hal() {
  for p in /proc/[0-9]*; do
    [ "$(cat "$p/comm" 2>/dev/null)" = "sensors@1.0-ser" ] && basename "$p"
  done
}

# wait for the first instance (max 30 s)
i=0; P=""
while [ $i -lt 60 ]; do P=$(hal); [ -n "$P" ] && break; sleep 0.5; i=$((i+1)); done
[ -z "$P" ] && exit 0

sleep 2
kill -9 $P 2>/dev/null

# wait for init to start a fresh one (max 20 s)
i=0
while [ $i -lt 40 ]; do
  N=$(hal)
  [ -n "$N" ] && [ "$N" != "$P" ] && { sleep 2; echo "sensors HAL restarted ($P -> $N)"; exit 0; }
  sleep 0.5; i=$((i+1))
done
echo "sensors HAL did not come back after restart"
exit 0
