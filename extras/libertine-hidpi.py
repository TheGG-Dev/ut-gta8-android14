#!/usr/bin/env python3
"""Make Libertine (Xwayland) desktop apps scale for the Galaxy Tab A8 panel
(10.5", 1920x1200, about 216 dpi; Lomiri itself uses grid unit 15, ~1.875x).
Xwayland reports 96 dpi, so desktop apps come up tiny without this.
Safe to re-run, e.g. after app updates inside the container.
"""
import glob
import json
import os
import re

R = os.path.expanduser("~/.cache/libertine-container/desktop/rootfs")
SCALE = "1.75"

# Firefox: pixel ratio via enterprise policy preferences
p = R + "/etc/firefox/policies/policies.json"
if os.path.exists(p):
    d = json.load(open(p))
    d["policies"].setdefault("Preferences", {})["layout.css.devPixelsPerPx"] = {
        "Value": SCALE, "Status": "default"}
    json.dump(d, open(p, "w"), indent=2)

ENV = {
    "vlc": "QT_SCALE_FACTOR=" + SCALE,                 # Qt
    "libreoffice": "GDK_SCALE=2 GDK_DPI_SCALE=0.9",    # GTK: integer scale + text tweak
}

for f in glob.glob(R + "/usr/share/applications/*.desktop"):
    name = os.path.basename(f)
    s = open(f).read()
    env = next((v for k, v in ENV.items() if name.startswith(k)), None)
    if env:
        # replace any env prefix we added before, keep the original command
        s = re.sub(r"^Exec=(?:env (?:\S+=\S+ )+)?", "Exec=env " + env + " ", s, flags=re.M)
    if re.search(r"^Exec=\S*/code\b|^Exec=code\b", s, flags=re.M):
        s = re.sub(r"^(Exec=\S*code)(?! --force-device-scale-factor)",
                   r"\1 --force-device-scale-factor=" + SCALE, s, flags=re.M)
    open(f, "w").write(s)

for f in ["vlc.desktop", "libreoffice-writer.desktop", "code.desktop", "com.microsoft.VSCode.desktop", "firefox.desktop"]:
    fp = R + "/usr/share/applications/" + f
    if os.path.exists(fp):
        print(f, [l for l in open(fp).read().splitlines() if l.startswith("Exec=")][:1])
print("firefox devPixelsPerPx", SCALE)
