#!/bin/bash
# Starts the built DOSBox-X on a desktop nobody sees, without a game: what is in its folder, what DOS says, drive Z, the CRT
# picture and MIDI music. aarch64 runs in qemu, without a picture.
# usage: tests/run.sh [x86_64] [aarch64]    both, unless one is named, after scripts/build.sh. Leaves its files in build/tests/
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
[ $# -gt 0 ] || set -- x86_64 aarch64
fail=0
ok() { echo "ok    $arch: $1"; }
bad() { echo "FAIL  $arch: $1"; fail=1; }
check() { local what=$1; shift; if "$@" > /dev/null 2>&1; then ok "$what"; else bad "$what"; fi; }

for arch; do
    box=$PWD/dist/$arch/dosbox-x work=$PWD/build/tests/$arch
    [ -x "$box/bin/dosbox-x" ] || { bad "not built"; continue; }
    rm -rf "$work"; mkdir -p "$work/c" "$work/home"
    check "the archive has the same files" bash -c 'diff <(tar -tf "$1" | sed "s|/$||" | sort) <(cd "$2/.." && find dosbox-x | sort)' _ \
        "dist/wine-pogue-dosbox-x-$arch.tar.xz" "$box"
    check "the archive matches its checksum" bash -c 'cd dist && sha256sum -c "$1"' _ "wine-pogue-dosbox-x-$arch.tar.xz.sha256"
    check "FEATURES" grep -qx 'embed keys nt' "$box/FEATURES"

    # what DOS sees goes into files on its drive C
    if [ "$arch" = x86_64 ]; then root=$work soundfont=$box/soundfonts/GeneralUser-GS.sf2
    else root=/work soundfont=/dosbox-x/soundfonts/GeneralUser-GS.sf2; fi
    cat > "$work/test.conf" <<T
[sdl]
output=$([ "$arch" = x86_64 ] && echo opengl || echo surface)
[dosbox]
quit warning=false
machine=svga_s3
[render]
glshader=crt-lottes-flat
[midi]
mpu401=intelligent
mididevice=synth
midiconfig=$soundfont
[sblaster]
sbtype=sb16
[autoexec]
mount c $root/c
c:
ver > ver.txt
set > set.txt
dir z:\\ /s /b > z.txt
echo done > done.txt
T
    {
        cat "$work/test.conf"
        [ "$arch" != x86_64 ] || printf 'pause\n'
        echo exit
    } > "$work/run.conf"
    log=$work/log.txt
    if [ "$arch" = x86_64 ]; then
        SDL_VIDEODRIVER=x11 SDL_AUDIODRIVER=dummy HOME=$work/home XDG_CONFIG_HOME=$work/home XDG_DATA_HOME=$box/share \
            timeout 120 tests/hidden-desktop.sh bash -c '
            "$1/bin/dosbox-x" -conf "$2/run.conf" > "$2/log.txt" 2>&1 & pid=$!
            for _ in {1..60}; do [ -e "$2/c/DONE.TXT" ] && break; sleep 1; done
            sleep 3
            import -window root "$2/screen.png"
            kill $pid; wait $pid' _ "$box" "$work"
    else
        docker run --rm --init --network none -u "$(id -u):$(id -g)" -e HOME=/work/home -e XDG_DATA_HOME=/dosbox-x/share -e SDL_VIDEODRIVER=dummy -e SDL_AUDIODRIVER=dummy \
            -v "$(readlink -f "$(command -v qemu-aarch64)"):/qemu:ro" -v "$box:/dosbox-x:ro" -v "$work:/work" dosbox-x-pogue-build-arm64 \
            timeout 300 /qemu /dosbox-x/bin/dosbox-x -conf /work/run.conf > "$log" 2>&1
        [ $? = 0 ] && ok "it ends by itself" || bad "it ends by itself"
    fi
    check "DOS runs its commands" test -s "$work/c/DONE.TXT"
    check "DOSBox-X says its version" grep -q 'DOSBox-X' "$work/c/VER.TXT"
    for each in DOS4GW.EXE DOS32A.EXE DELTREE.EXE IMGMAKE.COM IMGMOUNT.COM BOOT.COM CHOICE.COM README.TXT; do
        check "drive Z has $each" grep -qi "^$each" "$work/c/Z.TXT"
    done
    check "FluidSynth and its sounds" grep -qi 'fluidsynth\|MIDI.*synth' "$log"
    if [ "$arch" = x86_64 ]; then
        check "the picture's shader" bash -c 'grep -q "Loaded GLSL shader" "$1" && ! grep -iE "shader.*(error|fail|not found|unable)" "$1"' _ "$log"
        check "something is on the screen" bash -c '[ "$(convert "$1" -unique-colors -format %w info:)" -gt 50 ]' _ "$work/screen.png"
    fi
done
exit $fail
