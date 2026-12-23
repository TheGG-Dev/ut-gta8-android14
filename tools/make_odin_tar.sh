#!/usr/bin/env bash
# Pack images into an Odin-flashable .tar.md5 (goes in Odin's AP slot).
#
# Odin 3.14 refused POSIX-format tars ("Can't open the specified file").
# Samsung's own packages are GNU-format tars owned by dpi:1000, so match that.
#
# Usage: ./make_odin_tar.sh OUTPUT_NAME file1.img [file2.img ...]
#   e.g. ./make_odin_tar.sh UT_boot boot.img
#        -> UT_boot.tar.md5
set -euo pipefail

if [ $# -lt 2 ]; then
  echo "usage: $0 OUTPUT_NAME file.img [file.img ...]" >&2
  exit 1
fi

out="$1"; shift
tar --format=gnu --owner=dpi:1000 --group=dpi:1000 --mode=0644 -cf "$out.tar" "$@"
md5sum "$out.tar" | sed 's/ \*/  /' >> "$out.tar"
mv "$out.tar" "$out.tar.md5"
echo "wrote $out.tar.md5"
tar -tvf "$out.tar.md5" 2>/dev/null || true
