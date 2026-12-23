#!/usr/bin/env python3
"""Build gta8-ut-bundle.zip for gta8.yml (upload it as a GitHub release asset).

  python3 make-bundle.py boot.img dtbo.img recovery.img

boot/dtbo/recovery: the port's kernel pair and recovery from one UBports CI job
(branch halium-11.0-a14, job devel-flashable); dtbo with the unsigned AVB footer
(tools/add_dtbo_footer.sh).

Layout: boot.img, dtbo.img, recovery.img and gta8-firstboot.service at the top
(flashed/pushed by the installer), bundle/ = everything install-ota-fix.sh needs.
"""
import hashlib
import os
import sys
import zipfile

here = os.path.dirname(os.path.abspath(__file__))
fix = os.path.join(here, "..", "ota-fix")
out = os.path.join(here, "gta8-ut-bundle.zip")
imgs = dict(zip(("boot.img", "dtbo.img", "recovery.img"), sys.argv[1:4]))
if len(imgs) != 3:
    sys.exit(__doc__)


def add(z, src, name, mode=0o644):
    info = zipfile.ZipInfo.from_file(src, name)
    info.external_attr = (0o100000 | mode) << 16
    info.compress_type = zipfile.ZIP_DEFLATED
    with open(src, "rb") as f:
        z.writestr(info, f.read())


with zipfile.ZipFile(out, "w") as z:
    for name, src in imgs.items():
        add(z, src, name)
        add(z, src, "bundle/" + name)
    add(z, os.path.join(here, "gta8-firstboot.service"), "gta8-firstboot.service")
    for f in sorted(os.listdir(fix)):
        exe = f.endswith((".sh", ".py"))
        add(z, os.path.join(fix, f), "bundle/" + f, 0o755 if exe else 0o644)

h = hashlib.sha256(open(out, "rb").read()).hexdigest()
print(out, os.path.getsize(out), "bytes\nsha256", h)
