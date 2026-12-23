#!/usr/bin/env python3
"""Tiny key-injection helper for the Lomiri navigation bar.

Creates a virtual keyboard via /dev/uinput and listens on 127.0.0.1:8765 only.
  GET /back          -> taps KEY_BACK
  GET /key?code=N    -> taps key N (whitelisted codes only)
  GET /combo?codes=A,B -> holds A..., taps last (e.g. Alt+Left = 56,105)
"""
import fcntl
import os
import struct
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

EV_SYN, EV_KEY, SYN_REPORT = 0, 1, 0
UI_SET_EVBIT = 0x40045564
UI_SET_KEYBIT = 0x40045565
UI_DEV_CREATE = 0x5501

KEY_ESC, KEY_LEFTALT, KEY_LEFT, KEY_BACK, KEY_LEFTMETA = 1, 56, 105, 158, 125
ALLOWED = {KEY_ESC, KEY_LEFTALT, KEY_LEFT, KEY_BACK, KEY_LEFTMETA}

fd = os.open("/dev/uinput", os.O_WRONLY | os.O_NONBLOCK)
fcntl.ioctl(fd, UI_SET_EVBIT, EV_KEY)
fcntl.ioctl(fd, UI_SET_EVBIT, EV_SYN)
for k in ALLOWED:
    fcntl.ioctl(fd, UI_SET_KEYBIT, k)
# legacy struct uinput_user_dev: name[80], bustype, vendor, product, version,
# ff_effects_max, absmax[64], absmin[64], absfuzz[64], absflat[64]
dev = struct.pack("80sHHHHi", b"lomiri-navbar-keys", 0x06, 0x1234, 0x5678, 1, 0) + b"\0" * (64 * 4 * 4)
os.write(fd, dev)
fcntl.ioctl(fd, UI_DEV_CREATE)
time.sleep(0.5)


def emit(etype, code, value):
    t = time.time()
    os.write(fd, struct.pack("llHHi", int(t), int((t % 1) * 1e6), etype, code, value))


def tap(codes):
    for c in codes:
        emit(EV_KEY, c, 1)
        emit(EV_SYN, SYN_REPORT, 0)
    time.sleep(0.02)
    for c in reversed(codes):
        emit(EV_KEY, c, 0)
        emit(EV_SYN, SYN_REPORT, 0)


class H(BaseHTTPRequestHandler):
    def do_GET(self):
        u = urlparse(self.path)
        q = parse_qs(u.query)
        try:
            if u.path == "/back":
                codes = [KEY_BACK]
            elif u.path == "/key":
                codes = [int(q["code"][0])]
            elif u.path == "/combo":
                codes = [int(x) for x in q["codes"][0].split(",")]
            else:
                raise ValueError
            if not codes or any(c not in ALLOWED for c in codes):
                raise ValueError
            tap(codes)
            self.send_response(204)
        except (ValueError, KeyError, IndexError):
            self.send_response(400)
        self.end_headers()

    def log_message(self, *a):
        pass


ThreadingHTTPServer(("127.0.0.1", 8765), H).serve_forever()
