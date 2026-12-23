#!/usr/bin/env bash
# Build an Odin package that puts the Ubuntu Touch (UBports unified) recovery
# into the *boot* partition, so a normal reboot lands in recovery.
#
# Getting into recovery with Power+Vol Up is very timing-sensitive on gta8 with
# an unlocked bootloader. This avoids the button combo completely.
#
# Usage: ./recovery_as_boot.sh path/to/avbtool.py recovery.img [dtbo.img]
# Output: UT_recovery_as_boot.tar.md5  (Odin AP slot, Auto Reboot ON)
set -euo pipefail

avb="$1"; rec="$2"; dtbo="${3:-}"
here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"
cp "$rec" "$work/boot.img"

python3 "$avb" erase_footer --image "$work/boot.img" || true
salt="$(python3 -c 'import os;print(os.urandom(32).hex())')"
python3 "$avb" add_hash_footer --image "$work/boot.img" \
  --partition_size 67108864 --partition_name boot --algorithm NONE --salt "$salt"

files=(boot.img)
if [ -n "$dtbo" ]; then
  cp "$dtbo" "$work/dtbo.img"
  files+=(dtbo.img)
fi

( cd "$work" && "$here/make_odin_tar.sh" UT_recovery_as_boot "${files[@]}" )
mv "$work/UT_recovery_as_boot.tar.md5" .
rm -rf "$work"
