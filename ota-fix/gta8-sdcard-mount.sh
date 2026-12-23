#!/bin/sh
# Galaxy Tab A8: mount exFAT SD cards. The Samsung kernel reads exFAT only
# through its "sdfat" driver, which udisks2 doesn't know about.
# Usage: gta8-sdcard-mount.sh add|remove <kernel name, e.g. mmcblk1p1>
dev=/dev/$2
case "$1" in
  add)
    label=$(blkid -o value -s LABEL "$dev"); [ -n "$label" ] || label=$(blkid -o value -s UUID "$dev")
    dir="/media/phablet/$label"
    mkdir -p /media/phablet "$dir" && chown 32011:32011 /media/phablet "$dir"
    mount -t sdfat -o rw,nosuid,nodev,uid=32011,gid=32011,fmask=0022,dmask=0022 "$dev" "$dir" \
      && echo "mounted $dev at $dir" || { rmdir "$dir"; echo "mount failed for $dev"; }
    ;;
  remove)
    for m in $(awk -v d="$dev" '$1==d {print $2}' /proc/self/mounts); do umount -l "$m"; rmdir "$m" 2>/dev/null; done
    ;;
esac
