<p align="center"><img src=".github/dosbox-x-pogue.svg" width="128" alt=""></p>

<h1 align="center">dosbox-x-pogue</h1>

<p align="center"><i>DOS games and old Windows for Pogue.</i></p>

[DOSBox-X](https://dosbox-x.com), the emulator of a PC with DOS, as [wine-pogue](https://github.com/geoffwoollams/wine-pogue) and
[Pogue](https://github.com/geoffwoollams/pogue) run DOS games and whole installations of old Windows with it. They download it by
themselves when it is needed.

It is for 64-bit Linux with glibc 2.35 or later, on x86-64, and is a download of about 33 MB, most of it the
sounds.

## Using it by itself

It works without wine-pogue too, as DOSBox-X does, in a window of its own. Unpack `dosbox-x-pogue-x86_64.tar.xz`
from the [releases](https://github.com/geoffwoollams/dosbox-x-pogue/releases), and start a game with

```
XDG_DATA_HOME="$PWD/dosbox-x/share" dosbox-x/bin/dosbox-x -conf game.conf -fastlaunch -exit GAME.EXE
```

`dosbox-x/bin/dosbox-x update` gets the newest release and puts it in place of this one; saves and settings stay. wine-pogue
updates the copy it has by itself.

`XDG_DATA_HOME` is where it finds its shaders. `game.conf` has the settings, such as these for the CRT look and the music:

```
[sdl]
output=opengl
[render]
aspect=true
scaler=none
glshader=crt-lottes-flat
[midi]
mididevice=synth
midiconfig=/where/it/is/dosbox-x/soundfonts/GeneralUser-GS.sf2
```

[DOSBox-X's wiki](https://dosbox-x.com/wiki) has all the others. `fullscreen=true` under `[sdl]` starts in full screen, and Ctrl+F10 lets go
of the mouse.

Its drive Z has the commands and programs that are built into DOSBox-X, and DOS/32A, which is there under the name of DOS4GW too, for
games that come without theirs. The separate DOS programs that DOSBox-X has there aren't in it: FreeDOS's (such as XCOPY, MEM, FIND, MOVE,
FORMAT and EDLIN), 4DOS, CWSDPMI, ZIP and UNZIP, EDIT, the music players, the NE2000 driver, and small tools such as DSXMENU, HEXMEM,
IPSMAKE, IPSPATCH, VGA, EGA, CGA and CLR. A DOS program can be added in a `drivez` folder beside `dosbox-x.conf`. Also not in it are Glide
passthrough (the emulated Voodoo card is), the IBM Music Feature card, a few of the shaders (ScanLine, crt-nes-mini, fakelottes,
yee64 and yeetron), and four Japanese fonts: where neither the system nor the settings have one, Japanese text is in smaller characters,
without half-width katakana.

## Compared to DOSBox-X

- It draws inside wine-pogue's window, with its title bar, full screen and in-game menu: pause, save states, volume, an on-screen
  keyboard.
- A controller plays games made for the keyboard and games made for a joystick, and a press never counts twice. View with the D-pad
  types 1 to 4, for the questions old games start with.
- Two games at once can have a controller each, and one that is plugged in while a game runs works too.
- Windows 3.x to ME and Windows NT shut down properly when their window closes, wake from standby, and keep the mouse and the
  keyboard while they have them. Windows NT 3.1 to 4.0 install from their CDs, and start.
- A CRT look for flat screens, `crt-lottes-flat`, and looks with sharp pixels that are all equally large, `pixel_perfect` and
  `pixel_perfect-scanlines`.
- General MIDI music without setting anything up: FluidSynth is built in, and the GeneralUser GS sounds come with it.
- Less work for the processor and battery: a paused game rests also with a controller connected, the built-in synthesizer rests when
  nothing plays, and the window's events are looked for once a millisecond at most.
- A full disk keeps the save state and files that were there, and folders and files with long names no longer end the program.
- Sizes and names in disk images, and packets from the network, are checked. Libraries are looked for only where the system has them.

## Thanks

To [the DOSBox Team and the DOSBox-X Team](upstream/dosbox-x/CREDITS.md), who wrote [DOSBox-X](https://dosbox-x.com) and the DOSBox it
comes from. To the developers of [FluidSynth](https://www.fluidsynth.org), [SDL](https://libsdl.org) and [ENet](http://enet.bespin.org),
to S. Christian Collins for [GeneralUser GS](https://www.schristiancollins.com/generaluser), to Narech K. for DOS/32A, and to the
authors of the shaders and fonts that come with it.

## Licences

DOSBox-X is by [the DOSBox Team and the DOSBox-X Team](upstream/dosbox-x/CREDITS.md), under the GPL 2 or later, with parts under the GPL 3
and one, RetroWave, under the GNU Affero GPL 3 or later, so dosbox-x-pogue as a whole is under the GPL 3 ([LICENSE](LICENSE)). DOS/32A, in
drive Z, is a program of its own with its own licence: this product uses DOS/32 Advanced DOS Extender technology.
[pogue-overlay](https://github.com/geoffwoollams/pogue-overlay)'s parts for controllers and the update are under the GNU LGPL 3 or later. A release has the
licences in `LICENSES`, and the source it is built from beside it.

One term is added under section 7(b) of the GPL 3: the attribution **"Based on dosbox-x-pogue by Geoff Woollams,
https://github.com/geoffwoollams/dosbox-x-pogue"** must be kept in every copy, modified version and work based on it. [NOTICE](NOTICE)
says where. It is for dosbox-x-pogue's own work, not DOSBox-X's.

It has no games and no Windows. dosbox-x-pogue is not made by the DOSBox-X Team, who have no part in it.
