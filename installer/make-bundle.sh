#!/bin/sh
# Build gta8-ut-bundle.zip for the installer config (upload it as a GitHub
# release asset). Needs the port's kernel pair + recovery from one UBports CI job
# (branch halium-11.0-a14, job devel-flashable), dtbo with the unsigned AVB
# footer (tools/add_dtbo_footer.sh).
#   ./make-bundle.sh /path/to/boot.img /path/to/dtbo.img /path/to/recovery.img
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=$(mktemp -d)
mkdir -p "$out/bundle"
cp "$1" "$out/boot.img"; cp "$2" "$out/dtbo.img"; cp "$3" "$out/recovery.img"
cp "$1" "$2" "$3" "$out/bundle/"
cp "$here"/../ota-fix/* "$out/bundle/"
cp "$here/gta8-firstboot.service" "$out/"
(cd "$out" && zip -qr "$here/gta8-ut-bundle.zip" .)
rm -rf "$out"
sha256sum "$here/gta8-ut-bundle.zip"
