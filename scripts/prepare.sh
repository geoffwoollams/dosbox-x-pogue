#!/bin/bash
# Lay a copy of upstream/dosbox-x into build/dosbox-x, with patches/ over it, in the order of their numbers, pogue-overlay's
# controllers in its SDL2, and its update. Changes made there that scripts/save-patches.sh hasn't saved are lost.
# scripts/build.sh does this when patches/ or upstream/ changed.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
new=$(mktemp -d "$PWD/build/dosbox-x.XXXXXX")
trap 'rm -rf "${new:?}"' EXIT
cp -a upstream/dosbox-x/. "$new/"
for p in patches/*.patch; do
    patch -s -p1 -N --no-backup-if-mismatch -d "$new" < "$p" || { echo "$p doesn't fit" >&2; exit 1; }
done
cp upstream/pogue-overlay/controllers/pogue_controllers.[ch] "$new/vs/sdl2/src/joystick/linux/"
cp upstream/pogue-overlay/update/{pogue_update.[ch],zstddeclib.c,tweetnacl.[ch]} "$new/src/gui/"
rm -rf build/dosbox-x
mv "$new" build/dosbox-x
scripts/source-sum.sh > build/dosbox-x.sum
