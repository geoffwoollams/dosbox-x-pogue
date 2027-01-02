#!/bin/bash
# Write the changes made in build/dosbox-x since scripts/prepare.sh into a new patch, laid over the others.
# usage: scripts/save-patches.sh NNNN-what-it-does
set -euo pipefail
cd "$(dirname "$0")/.."
name=${1:?which name}
name=${name%.patch}
[[ $name =~ ^[0-9]{4}-[a-z0-9-]+$ ]] || { echo "not NNNN-what-it-does: $name" >&2; exit 2; }
[ ! -e "patches/$name.patch" ] || { echo "patches/$name.patch is there already" >&2; exit 2; }
last=$(basename "$(printf '%s\n' patches/*.patch | tail -1)")
[[ $name > $last ]] || { echo "it goes on after $last" >&2; exit 2; }
work=$(mktemp -d "$PWD/build/save.XXXXXX")
trap 'rm -rf "${work:?}"' EXIT
cp -a upstream/dosbox-x "$work/a"
for p in patches/*.patch; do patch -s -p1 -N --no-backup-if-mismatch -d "$work/a" < "$p"; done
cp upstream/pogue-overlay/controllers/pogue_controllers.[ch] "$work/a/vs/sdl2/src/joystick/linux/"
cp upstream/pogue-overlay/update/{pogue_update.[ch],zstddeclib.c,tweetnacl.[ch]} "$work/a/src/gui/"
ln -s ../dosbox-x "$work/b"
(cd "$work" && diff -ruN --no-dereference a b/) | sed -E 's|^(--- a/[^\t]*)\t.*|\1|; s|^\+\+\+ b//?([^\t]*)\t.*|+++ b/\1|; /^diff -ruN /d' > "$work/patch" || true
[ -s "$work/patch" ] || { echo "nothing was changed" >&2; exit 1; }
mv "$work/patch" "patches/$name.patch"
grep '^+++ ' "patches/$name.patch"
