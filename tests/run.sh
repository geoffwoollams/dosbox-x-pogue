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
    check "libraries are looked for only where the system has them" bash -c '! readelf -dW "$1" | grep -E "RPATH|RUNPATH"' _ "$box/bin/dosbox-x"

    # a file whose name and folder are 420 characters together
    long=$(printf 'long%.0s' {1..35})
    mkdir -p "$work/$long/$long"; echo long > "$work/$long/$long/$long.txt"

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
mount d $root/$long/$long
c:
ver > ver.txt
set > set.txt
dir z:\\ /s /b > z.txt
dir d: > d.txt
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
    check "a file with a long name in a folder with a long one" grep -qi 'LONG.*TXT' "$work/c/D.TXT"
    check "FluidSynth and its sounds" grep -qi 'fluidsynth\|MIDI.*synth' "$log"
    if [ "$arch" = x86_64 ]; then
        check "the picture's shader" bash -c 'grep -q "Loaded GLSL shader" "$1" && ! grep -iE "shader.*(error|fail|not found|unable)" "$1"' _ "$log"
        check "something is on the screen" bash -c '[ "$(convert "$1" -unique-colors -format %w info:)" -gt 50 ]' _ "$work/screen.png"
        # a chessboard of single pixels, which are 3 x 4 of the screen's here
        printf '\xb8\x13\x00\xcd\x10\xb8\x00\xa0\x8e\xc0\x31\xff\x89\xf8\x31\xd2\xbb\x40\x01\xf7\xf3\x31\xd0\x24\x01\xf6\xd8\x24\x0f\xaa\x81\xff\x00\xfa\x72\xe8\xeb\xfe' > "$work/c/CHESS.COM"
        for shader in pixel_perfect pixel_perfect-scanlines; do
            printf '%s\n' '[sdl]' output=opengl windowresolution=1280x800 windowposition=0,0 showmenu=false '[dosbox]' 'quit warning=false' '[render]' \
                aspect=true doublescan=false scaler=none glshader=$shader '[autoexec]' "mount c $work/c" c: CHESS.COM > "$work/$shader.conf"
            HOME=$work/home XDG_DATA_HOME=$box/share WAYLAND_DISPLAY=/nonexistent SDL_VIDEODRIVER=x11 SDL_AUDIODRIVER=dummy \
                xvfb-run -a -s "-screen 0 1280x800x24" bash -c '
                "$1/bin/dosbox-x" -conf "$2/$3.conf" -fastlaunch > "$2/$3.log" 2>&1 & pid=$!
                sleep 8
                import -window root "$2/$3.png"
                kill $pid; wait $pid' _ "$box" "$work" $shader
            dark=; [ $shader = pixel_perfect ] || dark=dark
            check "$shader: the pixels are equally large" python3 -I tests/pixels.py "$work/$shader.png" 3 4 $dark
        done
    fi
done
exit $fail
