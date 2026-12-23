#!/usr/bin/env bash
# The Ubuntu Touch dtbo.img is a raw table without an AVB footer. Samsung LK
# expects one, so add an unsigned (algorithm NONE) footer sized for the 8 MiB
# dtbo partition.
#
# Usage: ./add_dtbo_footer.sh path/to/avbtool.py dtbo.img
set -euo pipefail
avb="$1"; img="$2"
salt="$(python3 -c 'import os;print(os.urandom(32).hex())')"
python3 "$avb" add_hash_footer --image "$img" \
  --partition_size 8388608 --partition_name dtbo --algorithm NONE --salt "$salt"
python3 "$avb" info_image --image "$img"
