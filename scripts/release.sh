#!/bin/bash
# Build what a dosbox-x-pogue release publishes into dist/<tag>/, and print its lines for wine-pogue's downloads.txt.
# usage: scripts/release.sh [--no-arm64] <tag>    on a clean checkout, tagged <tag>: dosbox-x-<DOSBox-X's version>-pogue<N>, one higher
#                                    each time, as wine-pogue goes by it to tell which build is newer
# Then publish dist/<tag>/* as the GitHub release <tag>.
set -euo pipefail
cd "$(dirname "$0")/.."
arm64=1; [ "${1:-}" != --no-arm64 ] || { arm64=; shift; }
arches="x86_64${arm64:+ aarch64}"
tag=${1:?which tag?} out=dist/$1
version=$(sed -n 's/^dosbox=\([^ ]*\) .*/\1/p' scripts/build.sh)
[[ $tag =~ ^dosbox-x-"$version"-pogue[0-9]+$ ]] || { echo "the tag of a build of DOSBox-X $version is dosbox-x-$version-pogue<N>" >&2; exit 2; }
[ "$(git describe --tags --always --dirty)" = "$tag" ] || { echo "not a clean checkout of $tag" >&2; exit 1; }
[ -x upstream/pogue-overlay/update/release_deltas.py ] || { echo "upstream/pogue-overlay is too old: it has no update/release_deltas.py" >&2; exit 1; }
upstream/pogue-overlay/update/release_deltas.py --check || exit 1
scripts/prepare.sh
scripts/build.sh $arches
# for resolving crash reports later
scripts/keep-unstripped.sh "$tag" build/obj/dosbox-x/tree/src/dosbox-x=bin/dosbox-x=dist/x86_64/dosbox-x/bin/dosbox-x \
    ${arm64:+build/arm64/obj/dosbox-x/tree/src/dosbox-x=aarch64/bin/dosbox-x=dist/aarch64/dosbox-x/bin/dosbox-x}
tests/run.sh $arches
work=$(mktemp -d "$PWD/build/release.XXXXXX")
trap 'rm -rf "${work:?}"' EXIT
rm -rf "$out"; mkdir -p "$out"
for arch in $arches; do cp dist/wine-pogue-dosbox-x-$arch.tar.xz "$out/dosbox-x-pogue-$arch.tar.xz"; done
# The source as it was built, all of it: the repository has everything but the containers' packages
name=dosbox-x-pogue-source
git archive --prefix="$name/" "$tag" | tar -C "$work" -xf -
echo "$tag" > "$work/$name/VERSION"
tar -C "$work" --owner=0 --group=0 --numeric-owner --mtime=@0 --sort=name -cf - "$name" | nice -n 19 xz -T0 -9 > "$out/$name.tar.xz"
for each in dosbox-x:x86_64 ${arm64:+dosbox-x/arm64:aarch64}; do
    file=dosbox-x-pogue-${each#*:}.tar.xz
    echo "${each%:*} $tag $(sha256sum "$out/$file" | cut -d' ' -f1) 0 https://github.com/geoffwoollams/dosbox-x-pogue/releases/download/$tag/$file"
done > "$work/list"
# the deltas from the release before, SHA256SUMS, and the list's lines about what is in each .xz
upstream/pogue-overlay/update/release_deltas.py dosbox-x-pogue "$tag" "$out" dosbox-x-pogue-x86_64.tar.xz ${arm64:+dosbox-x-pogue-aarch64.tar.xz} --list "$work/list"
ls -l "$out"
cat "$work/list"
