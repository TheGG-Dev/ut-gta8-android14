#!/bin/sh
# Galaxy Tab A8: more compact on-screen keyboard (closer to Gboard on tablets).
# Stock lomiri-keyboard uses 47% of the screen height in tablet landscape.
# RAM overlay of the plugin dir; the system image is untouched. If the
# constants change in a future version, nothing is patched.
SRC=/usr/share/maliit/plugins/lomiri-keyboard
OVL=/run/gta8-keyboard
LAND=${KB_LANDSCAPE:-0.36}
PORT=${KB_PORTRAIT:-0.26}
RIBBON=${KB_RIBBON:-4.5}
while mountpoint -q "$SRC"; do umount "$SRC" || umount -l "$SRC"; done
K="$SRC/keys/key_constants.js"
grep -q "tabletKeyboardHeightLandscape" "$K" || exit 0
rm -rf "$OVL"; cp -a "$SRC" "$OVL" || exit 0
sed -i -e "s/^var tabletKeyboardHeightLandscape = [0-9.]*;/var tabletKeyboardHeightLandscape = $LAND;/" \
       -e "s/^var tabletKeyboardHeightPortrait = [0-9.]*;/var tabletKeyboardHeightPortrait = $PORT;/" \
       -e "s/^var tabletWordribbonHeight = [0-9.]*;/var tabletWordribbonHeight = $RIBBON;/" \
       "$OVL/keys/key_constants.js"
mount --bind "$OVL" "$SRC" && echo "keyboard overlay mounted (landscape $LAND, portrait $PORT, ribbon $RIBBON gu)"
exit 0
