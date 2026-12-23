#!/usr/bin/env python3
"""Patch a copy of /usr/share/lomiri to add the navigation bar.
Exits non-zero (and changes nothing that matters) if a pattern is missing."""
import sys

L = sys.argv[1]

EDITS = [
    # Stage: public function to open the app spread (recent apps)
    (L + "/Stage/Stage.qml",
     "    function closeSpread() {",
     "    function showSpread() { if (spreadEnabled) priv.goneToSpread = true; } // navBar\n\n"
     "    function closeSpread() {"),
    # Shell: shrink the app area so the bar never covers app content
    (L + "/Shell.qml",
     '        id: stages\n        objectName: "stages"\n        width: parent.width\n        height: parent.height\n',
     '        id: stages\n        objectName: "stages"\n        width: parent.width\n'
     '        height: parent.height - (navBar.visible ? navBar.height : 0) // navBar\n'),
    # Shell: the bar itself, inside the top-level overlay
    (L + "/Shell.qml",
     "        id: overlay\n        z: 10\n\n        anchors.fill: parent\n",
     "        id: overlay\n        z: 10\n\n        anchors.fill: parent\n\n"
     "        NavBar {\n"
     "            id: navBar\n"
     "            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }\n"
     "            z: 1000\n"
     "            visible: !greeter.shown && !inputMethod.visible\n"
     "            onHomeClicked: { if (stage.spreadShown) stage.closeSpread(); shell.showHome(); }\n"
     "            onRecentsClicked: { if (stage.spreadShown) stage.closeSpread(); else stage.showSpread(); }\n"
     "        }\n"),
]

files = {}
for path, old, new in EDITS:
    s = files.get(path) or open(path).read()
    if s.count(old) != 1:
        sys.exit("navbar: pattern not found in %s" % path)
    files[path] = s.replace(old, new)

for path, s in files.items():
    open(path, "w").write(s)
print("navbar: patched", ", ".join(files))
