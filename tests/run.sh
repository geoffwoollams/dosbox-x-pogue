#!/bin/bash
# Starts the built DOSBox-X on a desktop nobody sees, without a game: what is in its folder, what DOS says, drive Z, the CRT
# picture, MIDI music, IPX and a serial link, disk images, and the pause, the in-game menu's input and the end in another
# program's window. aarch64 runs in qemu, without a picture.
# usage: tests/run.sh [x86_64] [aarch64]    both, unless one is named, after scripts/build.sh. Leaves its files in build/tests/
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
[ $# -gt 0 ] || set -- x86_64 aarch64
fail=0
export LP_NUM_THREADS=2 # the parts run at the same time
ok() { echo "ok    $arch: $1"; }
bad() { echo "FAIL  $arch: $1"; fail=1; }
check() { local what=$1; shift; if "$@" > /dev/null 2>&1; then ok "$what"; else bad "$what"; fi; }

# hidden COMMAND...    on the hidden desktop, with nothing of the player's
hidden() {
    SDL_VIDEODRIVER=x11 SDL_AUDIODRIVER=${SOUND:-dummy} HOME=$work/home XDG_CONFIG_HOME=$work/home XDG_DATA_HOME=$box/share \
        timeout 180 tests/hidden-desktop.sh "$@"
}

# a chessboard of single pixels, which are 3 x 4 of the screen's here
chessboard() {
    local shader=$1 dark=
    [ "$shader" = pixel_perfect ] || dark=dark
    printf '%s\n' '[sdl]' output=opengl windowresolution=1280x800 windowposition=0,0 showmenu=false '[dosbox]' 'quit warning=false' '[render]' \
        aspect=true doublescan=false scaler=none glshader="$shader" '[autoexec]' "mount c $work/c" c: CHESS.COM > "$work/$shader.conf"
    # until the picture is right, which takes as long as the computer is busy
    hidden bash -c '
        "$1/bin/dosbox-x" -conf "$2/$3.conf" -fastlaunch > "$2/$3.log" 2>&1 & pid=$!
        for _ in {1..40}; do
            sleep 1
            import -window root "$2/$3.png" && python3 -I tests/pixels.py "$2/$3.png" 3 4 $4 && right=1 && break
        done
        kill $pid; wait $pid; [ -n "$right" ]' _ "$box" "$work" "$shader" $dark > "$work/$shader.txt" 2>&1
    check "$shader: the pixels are equally large" [ $? = 0 ]
}

embedded() {
    mkdir -p "$work/embedded"
    hidden python3 -I tests/embedded.py "$work/embedded" "$box/bin/dosbox-x" > "$work/embedded/log.txt" 2>&1
    check "in another program's window: pause, save states, quit, and a full disk" [ $? = 0 ]
}

menu_input() {
    mkdir -p "$work/menu-input"
    hidden python3 -I tests/menu-input.py "$work/menu-input" "$box/bin/dosbox-x" > "$work/menu-input/log.txt" 2>&1
    check "the in-game menu keeps its input from the game" [ $? = 0 ]
}

# a note, 17 seconds with nothing but three ticks of the MIDI clock, and the note again, through the MPU-401's port
music() {
    mkdir -p "$work/music/c"
    printf '\xba\x31\x03\xb0\x3f\xee\xbe\x2c\x01\xac\x08\xc0\x74\x1d\x30\xe4\x89\xc3\x31\xc0\xcd\x1a\x01\xd3\xf4\x31\xc0\xcd\x1a\x39\xda\x78\xf7\xb9\x03\x00\xba\x30\x03\xf3\x6e\xeb\xde\xc3\x01\xc0\x00\x00\x09\x90\x3c\x7f\x09\x80\x3c\x00\xb6\xf8\xf8\xf8\x82\x90\x3c\x7f\x09\x80\x3c\x00\x09\xb0\x7b\x00\x00' > "$work/music/c/NOTE.COM"
    printf '%s\n' '[sdl]' output=surface showmenu=false '[dosbox]' 'quit warning=false' '[mixer]' rate=48000 '[midi]' mpu401=intelligent \
        mididevice=synth midiconfig="$soundfont" '[autoexec]' "mount c $work/music/c" c: NOTE.COM exit > "$work/music/run.conf"
    SOUND=disk SDL_DISKAUDIOFILE=$work/music/sound.raw hidden "$box/bin/dosbox-x" -conf "$work/music/run.conf" -fastlaunch > "$work/music/log.txt" 2>&1
    check "the synthesizer plays, rests and plays again" python3 -I tests/sound.py "$work/music/sound.raw" 48000
}

network() {
    mkdir -p "$work/network"
    hidden python3 -I tests/network.py "$work/network" "$box/bin/dosbox-x" > "$work/network/log.txt" 2>&1
    check "IPX and a null modem over the network" [ $? = 0 ]
}

# DOS reads a pipe nobody writes to, so the program hangs. Asked to end, it does all the same, but not at once
hangs() {
    local dir=$work/hangs
    mkdir -p "$dir/c"; mkfifo "$dir/c/PIPE"
    printf '%s\n' '[sdl]' output=surface '[dosbox]' 'quit warning=false' '[autoexec]' "mount c $dir/c -nocachedir" c: 'echo x > ready.txt' 'type pipe' 'echo x > on.txt' > "$dir/run.conf"
    hidden bash -c '
        "$1/bin/dosbox-x" -conf "$2/run.conf" -fastlaunch > "$2/log.txt" 2>&1 & pid=$!
        for _ in {1..60}; do sleep 1; [ -e "$2/c/READY.TXT" ] && break; done
        sleep 2; [ -e "$2/c/READY.TXT" ] && [ ! -e "$2/c/ON.TXT" ] || exit 1
        kill $pid; sleep 2; kill -0 $pid || exit 2
        timeout 20 tail --pid=$pid -f /dev/null && ! wait $pid && grep "hangs: ending it" "$2/log.txt"' _ "$box" "$dir" > "$dir/out.txt" 2>&1
    check "a program that hangs ends when it is asked to" [ $? = 0 ]
}

# files read from disk images of several kinds and written to them: a fixed VHD, and a qcow2 image laid over one with other clusters
images() {
    local dir=$work/images file=$work/images/c/IN.BIN each
    mkdir -p "$dir/c"
    head -c 300000 /dev/urandom > "$file"
    truncate -s 20643840 "$dir/disk.img"
    { echo 63,,6 | sfdisk -q "$dir/disk.img" && mkfs.fat -F16 -s 4 --offset 63 -h 63 -g 16/63 "$dir/disk.img" 20128 &&
        qemu-img convert -O vpc -o subformat=fixed,force_size=on "$dir/disk.img" "$dir/fixed.vhd" &&
        qemu-img convert -O qcow2 -o cluster_size=256k "$dir/disk.img" "$dir/base.qcow2" &&
        qemu-img create -f qcow2 -F qcow2 -b base.qcow2 -o cluster_size=4k "$dir/over.qcow2" &&
        qemu-img create -f qcow2 -F raw -b disk.img "$dir/raw.qcow2" && head -c 128K "$dir/disk.img" > "$dir/start.img" &&
        qemu-io -c "write -s $dir/start.img 0 128k" "$dir/raw.qcow2" && cp "$dir/raw.qcow2" "$dir/raw.before"; } > "$dir/made.txt" 2>&1
    {
        printf '%s\n' '[sdl]' output=surface '[dosbox]' 'quit warning=false' '[cpu]' cycles=max '[autoexec]' "mount c $dir/c" c:
        for each in fixed.vhd over.qcow2; do
            printf '%s\n' "imgmount d $dir/$each -t hdd" 'copy c:\in.bin d:\' 'imgmount -u d' "imgmount d $dir/$each -t hdd" "copy d:\\in.bin c:\\${each%.*}.bin" 'imgmount -u d'
        done
        printf '%s\n' "imgmount d $dir/raw.qcow2 -t hdd" 'dir d: > c:\raw.txt' 'copy c:\in.bin d:\' exit
    } > "$dir/run.conf"
    hidden "$box/bin/dosbox-x" -conf "$dir/run.conf" -fastlaunch > "$dir/log.txt" 2>&1
    check "disk images: a fixed VHD" cmp "$file" "$dir/c/FIXED.BIN"
    check "disk images: a qcow2 image over another" cmp "$file" "$dir/c/OVER.BIN"
    check "disk images: the qcow2 image is whole" qemu-img check "$dir/over.qcow2"
    check "disk images: a qcow2 image over one it can't read stays as it is" cmp "$dir/raw.before" "$dir/raw.qcow2"
}

for arch; do
    box=$PWD/dist/$arch/dosbox-x work=$PWD/build/tests/$arch
    [ -x "$box/bin/dosbox-x" ] || { bad "not built"; continue; }
    rm -rf "$work"; mkdir -p "$work/c" "$work/home"
    check "the archive has the same files" bash -c 'diff <(tar -tf "$1" | sed "s|/$||" | sort) <(cd "$2/.." && find dosbox-x | sort)' _ \
        "dist/wine-pogue-dosbox-x-$arch.tar.xz" "$box"
    check "the archive matches its checksum" bash -c 'cd dist && sha256sum -c "$1"' _ "wine-pogue-dosbox-x-$arch.tar.xz.sha256"
    check "FEATURES" grep -qx 'embed keys nt controllers' "$box/FEATURES"
    check "libraries are looked for only where the system has them" bash -c 'it=$(readelf -dW "$1") && grep NEEDED <<< "$it" && ! grep -E "RPATH|RUNPATH" <<< "$it"' _ "$box/bin/dosbox-x"

    # wine-pogue's own copy has its release in .release
    if [ "$arch" = x86_64 ]; then
        check "its release" bash -c '[[ $("$1/bin/dosbox-x" version) =~ ^dosbox-x-[0-9.]+-pogue[0-9] ]]' _ "$box"
        mkdir -p "$work/wine-pogue/dosbox-x/bin"; cp "$box/bin/dosbox-x" "$work/wine-pogue/dosbox-x/bin/"; echo x > "$work/wine-pogue/dosbox-x/.release"
        check "update of wine-pogue's own copy" [ "$("$work/wine-pogue/dosbox-x/bin/dosbox-x" update 2>&1; echo $?)" = "dosbox-x-pogue: this one belongs to wine-pogue, which updates it
1" ]
    fi

    # a file whose name and folder are 420 characters together
    long=$(printf 'long%.0s' {1..35})
    mkdir -p "$work/$long/$long"; echo long > "$work/$long/$long/$long.txt"

    # a program that looks for everything with one search: the disk's name, and the files after it
    printf '\xb4\x4e\xb9\x3f\x00\xba\x2a\x01\xcd\x21\x72\x1c\xbe\x9e\x00\xac\x08\xc0\x74\x08\x88\xc2\xb4\x02\xcd\x21\xeb\xf3\xb2\x20\xb4\x02\xcd\x21\xb4\x4f\xcd\x21\xeb\xe2\xcd\x20\x2a\x2e\x2a\x00' > "$work/c/FIND.COM"

    # sixteen bars from the top of the screen to its bottom, one in each colour of text, and then it waits for a key
    printf '\xb8\x03\x00\xcd\x10\xb8\x00\xb8\x8e\xc0\x31\xff\x89\xf8\xd1\xe8\x31\xd2\xbb\x50\x00\xf7\xf3\x89\xd0\xb3\x05\xf6\xf3\x88\xc4\xb0\xdb\xab\x81\xff\xa0\x0f\x72\xe4\xb4\x01\xb9\x00\x20\xcd\x10\x31\xc0\xcd\x16\xcd\x20' > "$work/c/BARS.COM"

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
mount c $root/c -label FOUND
mount d $root/$long/$long
c:
ver > ver.txt
set > set.txt
dir z:\\ /s /b > z.txt
dir d: > d.txt
find.com > find.txt
echo done > done.txt
T
    {
        cat "$work/test.conf"
        [ "$arch" != x86_64 ] || printf 'bars\n'
        echo exit
    } > "$work/run.conf"
    log=$work/log.txt
    if [ "$arch" = x86_64 ]; then
        mkdir -p "$work/parts"
        printf '\xb8\x13\x00\xcd\x10\xb8\x00\xa0\x8e\xc0\x31\xff\x89\xf8\x31\xd2\xbb\x40\x01\xf7\xf3\x31\xd0\x24\x01\xf6\xd8\x24\x0f\xaa\x81\xff\x00\xfa\x72\xe8\xeb\xfe' > "$work/c/CHESS.COM"
        for part in 'chessboard pixel_perfect' 'chessboard pixel_perfect-scanlines' embedded menu_input music network images hangs; do
            $part > "$work/parts/$part" 2>&1 &
        done
        hidden bash -c '
            "$1/bin/dosbox-x" -conf "$2/run.conf" > "$2/log.txt" 2>&1 & pid=$!
            for _ in {1..90}; do
                sleep 1; [ -e "$2/c/DONE.TXT" ] || continue
                import -window root "$2/screen.png" && python3 -I tests/bars.py "$2/screen.png" > "$2/bars.txt" 2>&1 && break
            done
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
    check "a search for the disk's name and its files finds both" bash -c 'grep -q FOUND "$1" && grep -q FIND.COM "$1"' _ "$work/c/FIND.TXT"
    check "FluidSynth and its sounds" grep -qi 'fluidsynth\|MIDI.*synth' "$log"
    if [ "$arch" = x86_64 ]; then
        check "the picture's shader" bash -c 'grep -q "Loaded GLSL shader" "$1" && ! grep -iE "shader.*(error|fail|not found|unable)" "$1"' _ "$log"
        check "the screen has all of the picture, in its colours" python3 -I tests/bars.py "$work/screen.png"
        wait
        cat "$work/parts/"*
        ! grep -q ^FAIL "$work/parts/"* || fail=1
    fi
done
exit $fail
