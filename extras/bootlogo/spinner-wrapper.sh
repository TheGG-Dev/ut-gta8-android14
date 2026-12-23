#!/bin/sh
# run the real spinner with the dot-hiding shim (see gta8-nodots.c)
D=/userdata/gta8-fix/bootlogo
LD_PRELOAD="$D/gta8-nodots.so" exec "$D/real-spinner" "$@"
