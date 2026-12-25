# Starts DOSBox-X inside another program's window, as wine-pogue does: the menu's pause stops DOS and lets the program rest,
# DOS goes on after it, a save state is saved and loaded, and "quit" ends the program. Then once more with a disk that is full: a
# state that can't be saved, one of a PC with more memory, and files that can't be copied to the overlay, leave what was there.
# usage: embedded.py FOLDER PROGRAM    Needs a DISPLAY
import ctypes
import os
import pathlib
import resource
import signal
import subprocess
import sys
import threading
import time

folder = pathlib.Path(sys.argv[1])
program = None
ticks, rect, states = folder / "c/TICKS.TXT", folder / "rect", folder / "states"
game = "0123456789abcdef" * 40000
for each in "c", "game", "over", "states":
    (folder / each).mkdir()
(folder / "game/Saves").mkdir()
for each in "GAME.DAT", "Saves/game.dat":
    (folder / "game" / each).write_text(game)
# DOS adds to TICKS.TXT for as long as it runs, and once to the game's files, in the overlay, when it is told to
(folder / "c/RUN.BAT").write_text("\r\n".join([
    "@echo off", ":again", "echo x >> c:\\ticks.txt", "if not exist c:\\go.txt goto again", "del c:\\go.txt",
    "echo more >> d:\\game.dat", "echo more >> d:\\saves\\game.dat", "echo done > c:\\went.txt", "goto again", ""]))
conf = "\n".join([
    "[sdl]", "output=opengl", "showmenu=false", "[dosbox]", "quit warning=false", "memsize=16", "saveremark=false", "forceloadstate=true",
    "[cpu]", "cycles=3000", "[autoexec]", f"mount c {folder}/c -nocachedir", f"mount d {folder}/game", f"mount d {folder}/over -t overlay", "c:", "RUN.BAT", ""])


def told(line=""):
    new = folder / "rect.new"
    new.write_text(f"0 0 640 400\n{line}\n")
    new.replace(rect)


def until(what, true, seconds):
    end = time.monotonic() + seconds
    while not true():
        if time.monotonic() > end:
            sys.exit(f"not in {seconds} seconds: {what}")
        if program.poll() is not None and what != "it ends":
            sys.exit(f"the program ended with {program.returncode}, waiting for: {what}")
        time.sleep(0.1)


def written():
    return ticks.stat().st_size if ticks.exists() else 0


def woken():
    """how often the program's threads went to sleep and were woken"""
    total = 0
    for each in pathlib.Path(f"/proc/{program.pid}/task").iterdir():
        for line in (each / "status").read_text().splitlines():
            if line.startswith("voluntary_ctxt_switches"):
                total += int(line.split()[1])
    return total


x11 = ctypes.CDLL("libX11.so.6")
x11.XOpenDisplay.restype = ctypes.c_void_p
x11.XDefaultRootWindow.argtypes = [ctypes.c_void_p]
x11.XDefaultRootWindow.restype = ctypes.c_ulong
x11.XCreateSimpleWindow.argtypes = [ctypes.c_void_p, ctypes.c_ulong] + [ctypes.c_int] * 2 + [ctypes.c_uint] * 3 + [ctypes.c_ulong] * 2
x11.XCreateSimpleWindow.restype = ctypes.c_ulong
x11.XMapWindow.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
x11.XSync.argtypes = [ctypes.c_void_p, ctypes.c_int]
display = x11.XOpenDisplay(None)
if not display:
    sys.exit("no display")
window = x11.XCreateSimpleWindow(display, x11.XDefaultRootWindow(display), 0, 0, 640, 400, 0, 0, 0)
x11.XMapWindow(display, window)
x11.XSync(display, 0)


def listen(pipe):
    for line in pipe:
        said.append(line)
        print(line, end="")


def heard(what, words):
    until(what, lambda: any(words in line for line in list(said)), 30)


def start(conf, **more):
    global program, said
    said = []
    (folder / "run.conf").write_text(conf)
    ticks.unlink(missing_ok=True)
    told()
    env = {**os.environ, "SDL_POGUE_EMBED_WINDOW": str(window), "SDL_POGUE_EMBED_RECT": str(rect), "POGUE_DOS_SAVEDIR": str(states)}
    program = subprocess.Popen([sys.argv[2], "-conf", str(folder / "run.conf"), "-fastlaunch"], env=env, text=True, errors="replace",
                               stdout=subprocess.PIPE, stderr=subprocess.STDOUT, **more)
    threading.Thread(target=listen, args=(program.stdout,), daemon=True).start()
    until("DOS runs", lambda: written() > 0, 90)


def goes_on(what):
    now = written()
    until(what, lambda: written() > now, 30)


def small_files():
    signal.signal(signal.SIGXFSZ, signal.SIG_IGN) # so that writing more is an error, as on a full disk
    resource.setrlimit(resource.RLIMIT_FSIZE, (50000, 50000))


try:
    start(conf)
    told("pause")
    last = [written(), time.monotonic()]

    def still():
        if written() != last[0]:
            last[:] = [written(), time.monotonic()]
        return time.monotonic() - last[1] > 2
    until("the pause stops DOS", still, 30)
    before, begin = woken(), time.monotonic()
    time.sleep(3)
    each_second = (woken() - before) / (time.monotonic() - begin)
    if written() != last[0]:
        sys.exit("DOS went on in the pause")
    print(f"woken {each_second:.0f} times a second in the pause")
    if each_second > 300:
        sys.exit("it doesn't rest in the pause")
    told()
    goes_on("DOS goes on after the pause")

    state = states / "1.sav"
    told("state save 0 1")
    until("a save state", state.exists, 30)
    goes_on("DOS goes on after saving")
    told("state load 0 2")
    heard("the state is loaded", "Loaded. (Slot 1)")
    goes_on("DOS goes on after loading")
    rect.write_text("quit\n")
    until("it ends", lambda: program.poll() is not None, 30)
    if program.returncode:
        sys.exit(f"it ended with {program.returncode}")

    saved = state.read_bytes()
    start(conf.replace("memsize=16", "memsize=8"), preexec_fn=small_files)
    (folder / "c/GO.TXT").write_text("go")
    until("DOS writes to the overlay", (folder / "c/WENT.TXT").exists, 30)
    for part in (folder / "over").rglob("*"):
        if part.name.lower() == "game.dat":
            sys.exit(f"{part.stat().st_size} bytes in the overlay hide the {len(game)} of the game's file: {part}")
    told("state load 0 2")
    heard("a state with more memory is refused", "Check your memory size")
    goes_on("DOS goes on after refusing a state")
    told("state save 0 3")
    heard("the state can't be saved", "Failed to save the current state")
    if state.read_bytes() != saved or len(list(states.iterdir())) != 1:
        sys.exit(f"a state that wasn't saved left {[(each.name, each.stat().st_size) for each in states.iterdir()]}")
finally:
    if program and program.poll() is None:
        program.kill()
        program.wait()
