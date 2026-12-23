#!/usr/bin/env python3
"""Verify the MD5 that Samsung appends to *.tar.md5 firmware packages.

The checksum line ("<md5>  <name>.tar\\n") is appended directly after the tar
data, so a naive `tail -n1` can pick up tar padding. This finds the line
properly and hashes everything before it.

Usage: python3 md5check.py AP_*.tar.md5 BL_*.tar.md5 CSC_*.tar.md5
"""
import hashlib
import os
import re
import sys

for path in sys.argv[1:]:
    size = os.path.getsize(path)
    with open(path, "rb") as f:
        f.seek(max(0, size - 4096))
        tail = f.read()
    m = list(re.finditer(rb"([0-9a-f]{32})  ([^\x00\n]+\.tar)\n?$", tail))
    if not m:
        print("NO-MD5-LINE", os.path.basename(path))
        continue
    m = m[-1]
    expected = m.group(1).decode()
    data_len = size - (len(tail) - m.start())
    h = hashlib.md5()
    with open(path, "rb") as f:
        left = data_len
        while left:
            b = f.read(min(1 << 24, left))
            h.update(b)
            left -= len(b)
    ok = h.hexdigest() == expected
    print("OK " if ok else "BAD", os.path.basename(path))
