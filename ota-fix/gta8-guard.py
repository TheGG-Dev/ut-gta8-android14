#!/usr/bin/env python3
"""gta8-guard: keep a Galaxy Tab A8 (SM-X200) bootable/updatable after official
Ubuntu Touch OTAs. Runs at boot as root.

The official gta8 OTA (as of build 1040) ships two images that don't fit the
SM-X200 Wi-Fi board:
  * dtbo.img    -> board comes up as ums512_wifionly: Wi-Fi chip unpowered
                   (WCN SDIO reads 0xff, no wlan0)
  * recovery.img-> only has init.recovery.ums512_1h10.rc: never mounts
                   /data/cache, so it can't apply the next OTA

Known-good copies live in /userdata/gta8-fix/. If the installed partition is
wrong, write the good copy back. A dtbo change needs one reboot to take effect;
a flag file prevents reboot loops.
"""
import gzip, hashlib, os, struct, subprocess, sys, time

FIX = "/userdata/gta8-fix"
PART = "/dev/disk/by-partlabel"
WANT_HW = "ums512_25c10"
FLAG = FIX + "/.rebooted-for-dtbo"
LOG = FIX + "/guard.log"


def log(msg):
    line = "%s %s" % (time.strftime("%F %T"), msg)
    print(line)
    with open(LOG, "a") as f:
        f.write(line + "\n")


def read_part(name, size):
    with open(os.path.join(PART, name), "rb") as f:
        return f.read(size)


def write_part(name, path):
    subprocess.run(["dd", "if=" + path, "of=" + os.path.join(PART, name), "bs=1M", "conv=fsync"],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def ramdisk_names(img):
    if img[:8] != b"ANDROID!":
        return set()
    ks, ka, rs, ra, ss, sa, ta, ps, hv = struct.unpack_from("<9I", img, 8)
    o = ps + (ks + ps - 1) // ps * ps
    r = img[o:o + rs]
    try:
        data = gzip.decompress(r)
    except Exception:
        return set()
    names, o = set(), 0
    while o + 110 <= len(data) and data[o:o + 6] in (b"070701", b"070702"):
        h = data[o:o + 110]
        namesize = int(h[94:102], 16); filesize = int(h[54:62], 16)
        names.add(data[o + 110:o + 110 + namesize - 1].decode(errors="replace"))
        o = (o + 110 + namesize + 3) & ~3
        o = (o + filesize + 3) & ~3
    return names


def cmdline_hw():
    # Samsung's LK puts binary junk (wb.snap...) on the cmdline: decode leniently
    for x in open("/proc/cmdline", "rb").read().decode("utf-8", "replace").split():
        if x.startswith("androidboot.hardware="):
            return x.split("=", 1)[1]
    return ""


def fix_permissions():
    """The gta8 OTA device tarball ships directories with mode 0777. The
    persistent, root-executed config dirs must never be world-writable, or any
    user process could install a root service (privilege escalation)."""
    fixed = 0
    for top in ("/etc/systemd/system", "/etc/udev/rules.d", "/etc/ssh", "/userdata/gta8-fix"):
        for root, dirs, files in os.walk(top):
            for name in dirs + files:
                p = os.path.join(root, name)
                try:
                    st = os.lstat(p)
                except OSError:
                    continue
                if os.path.islink(p) or not (st.st_mode & 0o002):
                    continue
                os.chmod(p, (st.st_mode & 0o7777) & ~0o022)
                fixed += 1
            try:
                st = os.lstat(root)
                if st.st_mode & 0o002:
                    os.chmod(root, (st.st_mode & 0o7777) & ~0o022); fixed += 1
            except OSError:
                pass
    log("permissions ok" if not fixed else "removed group/world write from %d paths" % fixed)


def main():
    os.makedirs(FIX, exist_ok=True)
    reboot = False
    fix_permissions()
    # zram swap is configured by the image; with compressed RAM swap a higher
    # swappiness keeps more real RAM free for the foreground app (2.4 GB device)
    try:
        open("/proc/sys/vm/swappiness", "w").write("100")
    except OSError:
        pass

    # recovery: must contain a board rc for this board
    good_rec = FIX + "/recovery.img"
    if os.path.exists(good_rec):
        names = ramdisk_names(read_part("recovery", 64 * 1024 * 1024))
        if not any(n in names for n in ("init.recovery.%s.rc" % WANT_HW, "init.recovery.ums512_wifionly.rc")):
            log("recovery lacks a board rc for this tablet -> restoring known-good recovery")
            write_part("recovery", good_rec)
        else:
            log("recovery ok")

    # boot + dtbo must be the known-good matching pair (port kernel; board
    # comes up as ums512_25c10). Kernel and dtbo from different builds hang.
    good_dtbo = FIX + "/dtbo.img"
    good_boot = FIX + "/boot.img"
    hw = cmdline_hw()
    if os.path.exists(good_dtbo) and os.path.exists(good_boot):
        def same(part, path):
            return hashlib.md5(read_part(part, os.path.getsize(path))).hexdigest() == \
                   hashlib.md5(open(path, "rb").read()).hexdigest()
        if not (same("boot", good_boot) and same("dtbo", good_dtbo)):
            log("boot/dtbo replaced (board %r) -> restoring known-good kernel pair" % hw)
            write_part("boot", good_boot)
            write_part("dtbo", good_dtbo)
            if os.path.exists(FLAG) and time.time() - os.path.getmtime(FLAG) < 600:
                log("already rebooted for dtbo recently; not rebooting again")
            else:
                open(FLAG, "w").close()
                reboot = True
        else:
            log("kernel pair ok (hardware=%s)" % hw)

    if reboot:
        log("rebooting once to load the restored dtbo")
        subprocess.run(["systemctl", "reboot"])


if __name__ == "__main__":
    main()
