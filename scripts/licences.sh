#!/bin/bash
# Print the licences of what is linked into DOSBox-X or built into it, besides those that have a file of their own in
# LICENSES/: a build's THIRD-PARTY.txt.
# usage: scripts/licences.sh x86_64|aarch64    after it is compiled (scripts/build.sh)
# Fails if one is missing. A new library: its name and the file with its licence go in one of the lists.
set -euo pipefail
cd "$(dirname "$0")/.."
image=dosbox-x-pogue-build triplet=x86_64-linux-gnu
[ "${1:-x86_64}" = x86_64 ] || image=dosbox-x-pogue-build-arm64 triplet=aarch64-linux-gnu
source=upstream/dosbox-x
show() { printf '\n======== %s\n\n' "$1"; cat; }
notice() { # FILE: its comment that has the licence
    tr -d '\r' < "$1" | awk '
        /^\/\// { print; if (/[Ll]icen|[Rr]edistribut|[Pp]ermission/) said = 1; next }
        !open && said { exit }
        /\/\*/ { open = 1 }
        open { print; if (/[Ll]icen|[Rr]edistribut|[Pp]ermission/) said = 1 }
        /\*\// { open = 0; if (said) exit }
        END { exit !said }' || { echo "no licence in $1" >&2; exit 1; }
}

cat <<'T'
What is in this DOSBox-X besides Geoff Woollams's changes, and the licences it comes under.

DOSBox-X is Copyright (C) The DOSBox Team and The DOSBox-X Team, under the GNU GPL 2 or later (DOSBox-X.txt). Parts of it are
under the GPL 3 (its menus' toolkit, xBRZ) and the GNU Affero GPL 3 or later (RetroWave), so the program as a whole is under the
GPL 3 (dosbox-x-pogue-GPL-3.txt). FluidSynth is under the GNU LGPL 2.1 or later (FluidSynth.txt), as are Munt's MT-32, Nuked OPL3,
ESFMu, SDL_sound, the CD audio of SDL 1 and the older OPL. The sounds are in GeneralUser-GS.txt. The source, with the scripts
that build it, is at https://github.com/geoffwoollams/dosbox-x-pogue, in the release this came from.

In its drive Z is one DOS program of others, which is a program of its own and not a part of DOSBox-X:
  DOS32A.EXE (as DOS4GW.EXE too)   DOS/32 Advanced DOS Extender, Copyright (C) 1996-2006 by Narech K. (DOS32A.txt), as
      published but for being compressed. This product uses DOS/32 Advanced DOS Extender technology.

The keyboard layouts and code pages in it are FreeDOS's, Copyright (C) 2002-2011 by Henrique Peron, under the GNU GPL 2 or later:
  KEYBOARD.SYS, KEYBRD2.SYS, KEYBRD3.SYS, KEYBRD4.SYS   keyboard layouts 3.1. Jiri Malak changed the Czech layouts (CZ.KEY and
      CZ244.KEY) in 2021, and KEYBOARD.SYS, which has them, is in that name. The release note of the Japanese layout (JP.KEY) is
      by kabe, 2004. Their source is in this release's source, in upstream/keyb_lay, and at
      https://gitlab.com/FreeDOS/base/keyb_lay
  EGA.CPX, EGA2.CPX to EGA18.CPX   code pages 3.0, from https://gitlab.com/FreeDOS/base/cpidos, which has them in this form only
  EGA18.CPI   EGA18.CPX uncompressed, by DOSBox-X

The Japanese font is Shinonome's 14 dot Mincho, in the public domain (Shinonome.txt), from
http://openlab.ring.gr.jp/efont/shinonome/. The line drawing characters beside it are part of DOSBox-X's DOS/V and JEGA support.

Its shaders (share/dosbox-x/glshaders):
  crt-aperture, crt-easymode: EasyMode. crt-caligari: Copyright (C) 2011 caligari. crt-geom: Copyright (C) 2010-2012 cgwg,
      Themaister and DOLLS. crt-pi: Copyright (C) 2015-2016 davej. zfast_crt: Copyright (C) 2017 Greg Hogan. Under the GNU GPL.
  crt-lottes, crt-lottes-fast and what is made from them: Timothy Lottes, in the public domain.
  crt-hyllian, xbr-lv2, xbr-lv2-3d, xbr-lv2-noblend, xbr-lv3: Copyright (C) 2011-2016 Hyllian. The MIT licence, which is in each.
  pixellate: Copyright (c) 2011, 2012 Fes. The ISC licence, which is in it.
  advinterp2x and 3x, advmame2x and 3x, rgb2x and 3x, scan2x and 3x, tv2x and 3x, sharp, default: DOSBox's own, Copyright (C)
      2002-2021 The DOSBox Team, under the GNU GPL 2 or later. They are in the program, and their files here are empty.
  pixel_perfect, pixel_perfect-scanlines: dosbox-x-pogue's own, Copyright (C) 2026 Geoff Woollams, under the GNU GPL 3 or later.
  none: no shader, an empty file.

DOSBox-X's CREDITS.md, below, also names parts that aren't in this build, FreeDOS's programs among them.
T
show "DOSBox-X: CREDITS.md" < $source/CREDITS.md
show "gcem (FluidSynth)" < upstream/fluidsynth/gcem/LICENSE
show "gcem: NOTICE" < upstream/fluidsynth/gcem/NOTICE.txt
while read -r name file; do show "$name" < "$source/$file"; done <<'LIST'
SDL2 vs/sdl2/LICENSE.txt
SDL2:hidapi vs/sdl2/src/hidapi/LICENSE-bsd.txt
SDL2:yuv2rgb vs/sdl2/src/video/yuv2rgb/LICENSE
SDL_net vs/sdlnet/COPYING
minizip vs/zlib/LICENSE
xBRZ src/libs/xBRZ/License.txt
lzma src/libs/libchdr/lzma/LICENSE
zstd src/libs/libchdr/zstd/LICENSE
sha1 src/libs/mt32/sha1/license.txt
LIST
show "zstd's decoder, in pogue-overlay's update" < upstream/pogue-overlay/update/zstd-LICENSE
while read -r name file; do notice "$source/$file" | show "$name"; done <<'LIST'
RetroWaveLib src/hardware/RetroWaveLib/RetroWave.c
esfmu src/hardware/esfmu/esfm.c
nukedopl src/hardware/nukedopl.cpp
reSID src/hardware/reSID/sid.cpp
gui_tk src/libs/gui_tk/gui_tk.h
libchdr src/libs/libchdr/libchdr_chd.c
mt32 src/libs/mt32/Synth.cpp
tinyfiledialogs src/libs/tinyfiledialogs/tinyfiledialogs.c
SDL_sound src/libs/decoders/SDL_sound.c
opus src/libs/decoders/internal/opus/celt/bands.c
silk src/libs/decoders/internal/opus/silk/API.h
enet include/enet.h
gtest include/gtest/gtest.h
LIST
show "Under the same licences as the above" <<'T'
physfs: PhysicsFS, Copyright (c) 2001-2022 Ryan C. Gordon and others. The zlib licence, as SDL2.
ogg: Copyright (c) 1994-2018 the Xiph.Org Foundation. speexdsp: Copyright (C) 2002-2008 Jean-Marc Valin and others.
    opusfile: Copyright (c) 1994-2012 the Xiph.Org Foundation and contributors. The three-clause BSD licence, as opus.
voodoo: Copyright Aaron Giles. The three-clause BSD licence, as libchdr.
mame: SAA1099 and others, Copyright Juergen Buchmueller, Manuel Abadia, Nicola Salmoria. The three-clause BSD licence, as libchdr.
    YM3812, YMF262, YMDELTAT: Copyright Jarek Burczynski. The GNU GPL 2 or later.
snd_pc98: the PC-98's sound, and what its graphics are based on, from Neko Project II. Copyright yui. The three-clause BSD licence,
    in Neko-Project-II.txt.
T
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
docker run --rm --init --network none -u "$(id -u):$(id -g)" -v "$work:/work" "$image" \
    sh -c "cp -L /usr/share/doc/libpng-dev*/copyright /work/libpng && cp -L /usr/share/doc/zlib1g-dev*/copyright /work/zlib && cat /usr/share/doc/libstdc++-*-dev*/copyright > /work/libstdc++" 
for f in libpng zlib libstdc++; do show "$f: copyright" < "$work/$f"; done

# every library folder of DOSBox-X's is either named here or DOSBox's own
for d in $source/src/libs/*/ $source/src/libs/decoders/internal/*/ $source/src/hardware/*/; do
    d=$(basename "$d")
    case $d in decoders|internal|fluidsynth|passthroughio|zmbv|opl2board|opl3duoboard|parport|serialport) continue ;; esac
    grep -qi "\b$d\b" scripts/licences.sh || { echo "no licence listed for $d" >&2; exit 1; }
done
