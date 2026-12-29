#!/bin/bash
# Build DOSBox-X in containers (docker/), so it runs on glibc 2.35 and later: dist/x86_64/dosbox-x/ and
# dist/aarch64/dosbox-x/, each packed as dist/wine-pogue-dosbox-x-<arch>.tar.xz (+ .sha256).
# The source is all here (upstream.txt): only the containers' own packages are downloaded, once.
#
#   bin/dosbox-x        DOSBox-X, with its own SDL2 and SDL_net (IPX games), and FluidSynth (MIDI music) built in
#   share/dosbox-x/     its shaders (CRT looks) and drive Z's readme
#   soundfonts/         GeneralUser GS, the General MIDI sounds for FluidSynth
#   LICENSES/           the licences of all of it
#   FEATURES            what patches/ adds, which winevdm looks for
#   VERSION             the versions of its parts
#
# usage: scripts/build.sh [x86_64] [aarch64]    both, unless one is named
# JOBS=N changes how many files are compiled at once.
set -euo pipefail
cd "$(dirname "$0")/.."
[ $# -gt 0 ] || set -- x86_64 aarch64
for arch; do [[ $arch =~ ^(x86_64|aarch64)$ ]] || { echo "no such architecture: $arch" >&2; exit 2; }; done
die() { echo "$*" >&2; exit 1; }
dosbox=2026.12.01 fluidsynth=2.6.4 soundfont=2.0.3
grep -q "\"$dosbox\"" upstream/dosbox-x/vs/config_package.h || die "upstream/dosbox-x isn't $dosbox"
# what has to go with the build
for text in DOS32A Neko-Project-II; do
    grep -q '^Copyright' "licences/$text.txt" 2>/dev/null && grep -q 'Redistribution' "licences/$text.txt" || die "no licence in licences/$text.txt"
done
grep -q 'Public Domain' licences/Shinonome.txt 2>/dev/null || die "no licence in licences/Shinonome.txt"
commit=$(awk '$1 == "dosbox-x" { print $3 }' upstream.txt)
sum=$(scripts/source-sum.sh)
[ "$(cat build/dosbox-x.sum 2>/dev/null)" = "$sum" ] || scripts/prepare.sh
# (a container isn't bound to the processors this script is)
cpus=$(taskset -cp $$ | sed 's/.*: //')
jobs=${JOBS:-$(nproc)}
release=$(cat VERSION 2>/dev/null || git describe --tags --always --dirty 2>/dev/null || echo dev)
# each function in a section of its own, so that the linker leaves out those nobody uses
sections='-ffunction-sections -fdata-sections'
mkdir -p dist "build/src/fluidsynth-$fluidsynth"   # (or Docker makes the folder, as root)

for arch; do
    obj=obj/dosbox-x image=dosbox-x-pogue-build folder=docker cross=
    [ "$arch" = x86_64 ] || obj=arm64/obj/dosbox-x image=dosbox-x-pogue-build-arm64 folder=docker/arm64 cross=aarch64-linux-gnu-
    docker build -q -t "$image" "$folder" > /dev/null
    # DOSBox-X is built in its source: in a copy, made again when the source or the container changed
    made="$sum $(sha256sum < "$folder/Dockerfile" | cut -d' ' -f1) $sections"
    if [ "$(cat "build/$obj/made-from" 2>/dev/null)" != "$made" ]; then
        rm -rf "build/$obj"; mkdir -p "build/$obj"
        cp -a build/dosbox-x "build/$obj/tree"
        echo "$made" > "build/$obj/made-from"
    fi
    header=build/$obj/tree/src/gui/pogue_release.h
    echo "#define POGUE_RELEASE \"$release\"" | cmp -s - "$header" || echo "#define POGUE_RELEASE \"$release\"" > "$header"
    echo "== $arch: build/$obj.log"
    docker run --rm --init --network none --cpuset-cpus "$cpus" -u "$(id -u):$(id -g)" -e HOME=/tmp \
        -v "$PWD/build:/build" -v "$PWD/upstream/fluidsynth:/build/src/fluidsynth-$fluidsynth:ro" \
        -e obj="/build/$obj" -e triplet="$arch-linux-gnu" -e cross="$cross" -e jobs="$jobs" -e sections="$sections" -e fluid="/build/src/fluidsynth-$fluidsynth" \
        "$image" nice -n 19 bash -euo pipefail -c '
        exec > $obj.log 2>&1
        deps=$obj/deps host= cmake_cross=
        mkdir -p $deps
        # (-g -O2 is what each configure takes by itself, but for SDL2)
        export CFLAGS="-g -O2 $sections" CXXFLAGS="-g -O2 $sections"
        if [ -n "$cross" ]; then
            # "ar" and "ranlib" are the target ones too: SDL_net calls them by these names
            host=--host=$triplet
            cmake_cross="-DCMAKE_SYSTEM_NAME=Linux -DCMAKE_SYSTEM_PROCESSOR=${triplet%%-*} -DCMAKE_C_COMPILER=${cross}gcc -DCMAKE_CXX_COMPILER=${cross}g++"
            mkdir -p $obj/tools
            for t in ar ranlib nm strip; do ln -sf $(command -v $cross$t) $obj/tools/$t; done
            export PATH=$obj/tools:$PATH
        fi

        # FluidSynth: the synthesizer only (DOSBox-X plays its output through its own mixer), no glib, no audio drivers
        if [ ! -f $deps/lib/libfluidsynth.a ]; then
            cmake $cmake_cross -S $fluid -B $obj/fluidsynth -DCMAKE_BUILD_TYPE=Release \
                -DCMAKE_INSTALL_PREFIX=$deps -DCMAKE_INSTALL_LIBDIR=lib -DBUILD_SHARED_LIBS=OFF -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
                -Dosal=cpp11 -Denable-alsa=OFF -Denable-aufile=OFF -Denable-dbus=OFF -Denable-jack=OFF -Denable-ladspa=OFF \
                -Denable-libsndfile=OFF -Denable-midishare=OFF -Denable-network=OFF -Denable-oss=OFF -Denable-sdl3=OFF \
                -Denable-pulseaudio=OFF -Denable-pipewire=OFF -Denable-readline=OFF -Denable-openmp=OFF -Denable-systemd=OFF \
                -Denable-signalsmith=OFF -Denable-libinstpatch=OFF -Denable-portaudio=OFF
            cmake --build $obj/fluidsynth -j$jobs
            cmake --install $obj/fluidsynth
        fi
        # libpng and zlib linked in too: found here, where there is no shared copy to prefer
        ln -sf /usr/lib/$triplet/libpng16.a $deps/lib/libpng.a
        ln -sf /usr/lib/$triplet/libz.a $deps/lib/libz.a

        cd $obj/tree
        [ -x configure ] || ./autogen.sh

        # its own SDL2 (it carries DOSBox-X changes), static; X11, Wayland and the sound servers are opened at run time
        if [ ! -f vs/sdl2/linux-host/lib/libSDL2.a ]; then
            (cd vs/sdl2 && chmod +x configure && rm -rf linux-build linux-host && mkdir -p linux-build linux-host && cd linux-build &&
             CFLAGS="-g -O3 $sections" ac_cv_header_iconv_h=no ac_cv_func_iconv=no ac_cv_lib_iconv_libiconv_open=no ../configure $host --srcdir=.. \
                 --prefix=$PWD/../linux-host --enable-static --disable-shared --disable-video-x11-xv --disable-video-vulkan \
                 --disable-libsamplerate --disable-jack --disable-sndio --disable-esd --disable-arts --disable-nas &&
             make -j$jobs && make install)
        fi
        export PATH=$obj/tree/vs/sdl2/linux-host/bin:$PATH
        # its own SDL_net, for IPX network games
        [ -f vs/sdlnet/linux-host/lib/libSDL2_net.a ] || [ -f vs/sdlnet/linux-host/lib/libSDL_net.a ] ||
            (cd vs/sdlnet && chmod +x build-dosbox.sh && SDLNET_HOST=$host ./build-dosbox.sh)

        if [ ! -f Makefile ]; then
            chmod +x configure
            # the C++ runtime linked in (and its symbols kept inside), so players need no particular libstdc++
            CPPFLAGS="-I$deps/include" LDFLAGS="-L$deps/lib -static-libstdc++ -static-libgcc -Wl,--exclude-libs,ALL -Wl,--gc-sections" \
                LIBS="-lm -lpthread" \
                ./configure $host --prefix=/usr --enable-sdl2 --disable-avcodec --disable-libslirp --disable-alsa-midi \
                --disable-freetype --disable-debug --disable-printer
        fi
        # (without the files its install would add: fonts, a sample configuration)
        make -j$jobs res_DATA=
        ${cross}strip --strip-unneeded -o $obj/dosbox-x src/dosbox-x
        ' || { tail -40 "build/$obj.log" >&2; die "it didn't build: build/$obj.log"; }
    grep -q 'C_FLUIDSYNTH 1' "build/$obj/tree/config.h" || die "built without FluidSynth: build/$obj.log"
    grep -q 'C_DYNREC 1' "build/$obj/tree/config.h" || die "built without the dynamic core: build/$obj.log"

    out=dist/$arch/dosbox-x
    rm -rf "$out"; mkdir -p "$out/bin" "$out/share/dosbox-x/drivez" "$out/share/dosbox-x/glshaders" "$out/soundfonts" "$out/LICENSES"
    install -m 755 "build/$obj/dosbox-x" "$out/bin/"
    install -m 644 build/dosbox-x/contrib/windows/installer/drivez_readme.txt "$out/share/dosbox-x/drivez/readme.txt"
    install -m 644 build/dosbox-x/contrib/glshaders/*.glsl "$out/share/dosbox-x/glshaders/"
    install -m 644 upstream/generaluser-gs/GeneralUser-GS.sf2 "$out/soundfonts/"
    # winevdm goes by these: "embed", drawing inside its window (patches/0001), "keys", pressing the keys it asks for
    # (0014: the shut down keys of a Windows the PC boots), and "nt", what Windows NT needs (0030 to 0032)
    echo embed keys nt controllers > "$out/FEATURES"
    printf 'DOSBox-X %s (%s)\nFluidSynth %s\nGeneralUser GS %s\n' "$dosbox" "$commit" "$fluidsynth" "$soundfont" > "$out/VERSION"
    install -m 644 upstream/dosbox-x/COPYING "$out/LICENSES/DOSBox-X.txt"
    install -m 644 NOTICE "$out/LICENSES/dosbox-x-pogue-NOTICE.txt"
    install -m 644 LICENSE "$out/LICENSES/dosbox-x-pogue-GPL-3.txt"
    install -m 644 upstream/pogue-overlay/NOTICE "$out/LICENSES/pogue-overlay-NOTICE.txt"
    install -m 644 upstream/pogue-overlay/COPYING.LIB "$out/LICENSES/pogue-overlay-LGPL-3.txt"
    install -m 644 upstream/fluidsynth/LICENSE "$out/LICENSES/FluidSynth.txt"
    install -m 644 upstream/generaluser-gs/documentation/LICENSE.txt "$out/LICENSES/GeneralUser-GS.txt"
    install -m 644 licences/DOS32A.txt licences/Neko-Project-II.txt licences/Shinonome.txt "$out/LICENSES/"
    scripts/licences.sh "$arch" > "$out/LICENSES/THIRD-PARTY.txt"

    # only libraries every desktop has may be left to the system
    needed=$(readelf -dW "$out/bin/dosbox-x" | sed -n 's/.*(NEEDED).*\[\(.*\)\]$/\1/p')
    [ -n "$needed" ] || die "can't read which libraries $out/bin/dosbox-x needs"
    bad=$(grep -v -E '^(ld-linux-x86-64|ld-linux-aarch64|libc|libm|libpthread|libdl|librt|libX11|libXext|libXrandr|libGL|libOpenGL|libEGL|libasound)\.so' <<< "$needed" || true)
    [ -z "$bad" ] || die "it needs libraries players may not have: $bad"
    # and looked for only where the system has them
    ! readelf -dW "$out/bin/dosbox-x" | grep -E 'RPATH|RUNPATH' || die "it looks for libraries in a folder of its own"
    asset=wine-pogue-dosbox-x-$arch.tar.xz
    tar -C "dist/$arch" --sort=name --owner=0 --group=0 --numeric-owner --mode=u=rwX,go=rX --mtime=@0 -cf - dosbox-x | nice -n 19 xz -T"$jobs" -9e > "dist/$asset"
    (cd dist && sha256sum "$asset" > "$asset.sha256")
    ls -l "dist/$asset"
done
