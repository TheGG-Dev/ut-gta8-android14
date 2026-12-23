#!/bin/bash
# Lomiri navigation bar overlay (Back / Home / Recents).
#
# Never modifies the read-only system image. On every boot (before Lomiri
# starts) it copies the *currently installed* /usr/share/lomiri to RAM,
# patches the copy and bind-mounts it over the original. After an OS update
# the new Lomiri files get patched automatically. If the patch no longer
# applies, nothing is mounted and Lomiri starts unmodified.
#
#   navbar-overlay.sh start   build + mount (default)
#   navbar-overlay.sh stop    unmount (back to stock Lomiri)
set -u
SRC=/usr/share/lomiri
DIR="$(cd "$(dirname "$0")" && pwd)"
OVL=/run/navbar-lomiri

stop() {
  while mountpoint -q "$SRC"; do umount "$SRC" || umount -l "$SRC"; done
}

start() {
  stop                                   # always patch pristine files
  rm -rf "$OVL"
  cp -a "$SRC" "$OVL" || exit 0
  cp "$DIR/NavBar.qml" "$OVL/NavBar.qml" || exit 0
  if python3 "$DIR/patch-lomiri.py" "$OVL"; then
    mount --bind "$OVL" "$SRC" && echo "navbar overlay mounted"
  else
    echo "navbar patch did not apply to this Lomiri version; leaving stock Lomiri" >&2
    rm -rf "$OVL"
  fi
  exit 0                                 # never block Lomiri from starting
}

case "${1:-start}" in
  start) start ;;
  stop)  stop ;;
esac
