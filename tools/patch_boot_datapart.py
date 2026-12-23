#!/usr/bin/env python3
"""Patch an Ubuntu Touch (Halium) boot.img for the Galaxy Tab A8 (SM-X200) on
Android 14 firmware.

The XDA build hard-codes `datapart=/dev/mmcblk0p56` in the boot image command
line. That is where userdata lives on the Android 11/12 partition layout. On the
Android 14 layout (bootloader revision 6) userdata is mmcblk0p53, so the Halium
initrd cannot find its data partition and panics with
"Failed to format wiped userdata".

This script:
  1. removes the existing AVB footer,
  2. replaces the datapart value in the boot header command line,
  3. adds back an unsigned AVB hash footer (algorithm NONE), which the stock
     Samsung LK accepts on an unlocked bootloader with the *stock* vbmeta.

Usage:
  python3 patch_boot_datapart.py --avbtool path/to/avbtool.py \
      --in boot.img --out boot-patched.img [--datapart /dev/mmcblk0p53]

Check your userdata partition number first (from recovery):
  adb shell ls -la /dev/block/by-name/userdata
"""
import argparse
import os
import shutil
import subprocess
import sys

PARTITION_SIZE = 64 * 1024 * 1024  # boot partition on gta8


def run(cmd):
    print("+", " ".join(cmd))
    subprocess.run(cmd, check=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--avbtool", required=True, help="path to avbtool / avbtool.py")
    ap.add_argument("--in", dest="src", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--datapart", default="/dev/mmcblk0p53")
    args = ap.parse_args()

    avb = [sys.executable, args.avbtool] if args.avbtool.endswith(".py") else [args.avbtool]

    shutil.copyfile(args.src, args.out)
    run(avb + ["erase_footer", "--image", args.out])

    with open(args.out, "rb") as f:
        img = bytearray(f.read())
    if img[:8] != b"ANDROID!":
        sys.exit("not an Android boot image")

    # cmdline lives at 64..576, extra_cmdline at 1100..1632 (header v0-v2)
    header = bytes(img[:1632])
    cmd = header[64:576].rstrip(b"\0").decode()
    print("old cmdline:", cmd)

    parts = [p for p in cmd.split(" ") if p and not p.startswith("datapart=")]
    parts.append("datapart=" + args.datapart)
    new = " ".join(parts).encode()
    if len(new) >= 512:
        sys.exit("cmdline too long")
    img[64:576] = new.ljust(512, b"\0")
    print("new cmdline:", new.decode())

    with open(args.out, "wb") as f:
        f.write(img)

    salt = os.urandom(32).hex()  # passed explicitly: avbtool reads /dev/urandom otherwise
    run(avb + ["add_hash_footer", "--image", args.out,
               "--partition_size", str(PARTITION_SIZE),
               "--partition_name", "boot", "--algorithm", "NONE", "--salt", salt])
    print("done:", args.out)


if __name__ == "__main__":
    main()
