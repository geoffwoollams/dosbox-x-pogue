# Starts DOSBox-X inside another program's window, as wine-pogue does, with a DOS program that writes down what reaches it from the
# keyboard and the mouse: nothing does from the Shift+Esc that opens the in-game menu until the menu has closed, what was held
# before is let go, and what is still held after isn't pressed until it is pressed again. Then with the mouse held by the
# program, where DOSBox-X asks for the menu, and without a menu, where Shift+Esc is the game's,
# and the keys that shut Windows 3.x down.
# usage: menu-input.py FOLDER PROGRAM    Needs a DISPLAY
import ctypes
import os
import pathlib
import subprocess
import sys
import time

folder = pathlib.Path(sys.argv[1])
rect, request, state, log = folder / "rect", folder / "request", folder / "state", folder / "c/KEYS.TXT"
# writes to KEYS.TXT: K and a byte from the keyboard's port, M and the mouse's buttons, J and the joysticks' (0f: none is pressed)
(folder / "c").mkdir()
(folder / "c/KEYS.COM").write_bytes(bytes.fromhex(
    "fcb8003c31c9bacd01cd21a3e101b80935cd21891ee3018c06e501b80925bab201cd2131c0cd331e078b1edd013b1edb01740f8a87e701fe06dd01b4"
    "4be84000ebe7b80300cd3380e3073a1edf01740d881edf0188d8b44de82500ebccba0102ecc0e8043a06e001740aa2e001b44ae80e00ebb5b401cd16"
    "74af30e4cd16eba9bfd60186e0aa86e050c0e804e8190058240fe81300b4408b1ee101b90400bad601cd21b468cd21c304303c3976020427aac35053"
    "1e0e1fe4608b1edb018887e701fe06db011f5b582eff2ee3016b6579732e74787400202020200a00000000000f000000000000"))
program = None

x11, xtst = ctypes.CDLL("libX11.so.6"), ctypes.CDLL("libXtst.so.6")
display_type, window_type, number = ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int
x11.XOpenDisplay.restype = display_type
x11.XDefaultRootWindow.argtypes = [display_type]
x11.XDefaultRootWindow.restype = window_type
x11.XCreateSimpleWindow.argtypes = [display_type, window_type] + [number] * 2 + [ctypes.c_uint] * 3 + [window_type] * 2
x11.XCreateSimpleWindow.restype = window_type
x11.XMapWindow.argtypes = [display_type, window_type]
x11.XSetInputFocus.argtypes = [display_type, window_type, number, window_type]
x11.XSync.argtypes = [display_type, number]
x11.XStringToKeysym.argtypes = [ctypes.c_char_p]
x11.XStringToKeysym.restype = window_type
x11.XKeysymToKeycode.argtypes = [display_type, window_type]
xtst.XTestFakeKeyEvent.argtypes = xtst.XTestFakeButtonEvent.argtypes = [display_type, ctypes.c_uint, number, window_type]
xtst.XTestFakeMotionEvent.argtypes = [display_type, number, number, number, window_type]
display = x11.XOpenDisplay(None)
if not display:
    sys.exit("no display")
root = x11.XDefaultRootWindow(display)
window, menu = [x11.XCreateSimpleWindow(display, root, 0, y, 640, 400, 0, 0, 0) for y in (0, 400)]
x11.XMapWindow(display, window)
x11.XMapWindow(display, menu)
x11.XSync(display, 0)


def focus(which):
    x11.XSetInputFocus(display, which, 1, 0)
    x11.XSync(display, 0)


def key(name, down):
    xtst.XTestFakeKeyEvent(display, x11.XKeysymToKeycode(display, x11.XStringToKeysym(name.encode())), down, 0)
    x11.XSync(display, 0)
    time.sleep(0.06)


def button(down, which=1):
    xtst.XTestFakeButtonEvent(display, which, down, 0)
    x11.XSync(display, 0)
    time.sleep(0.06)


def move(x, y):
    xtst.XTestFakeMotionEvent(display, -1, x, y, 0)
    x11.XSync(display, 0)


def told(line=""):
    new = folder / "rect.new"
    new.write_text(f"0 0 640 400\n{line}\n")
    new.replace(rect)


def came():
    """what the program got since the last time, in a time in which all of it has come"""
    time.sleep(1)
    now = log.read_text().split()
    new, came.before = now[came.before:], len(now)
    return new


def expect(what, right):
    new = came()
    print(f"{what}: {' '.join(new) or 'nothing'}", flush=True)
    if not right(new):
        wrong.append(what)


def tap(name):
    key(name, 1)
    key(name, 0)


def shift_escape():
    key("Shift_L", 1)
    tap("Escape")
    key("Shift_L", 0)


def works(what):
    tap("d")
    button(1)
    button(0)
    expect(what, lambda new: new == ["K20", "Ka0", "M01", "M00"])


def start(autolock="false", **more):
    global program
    for each in log, request, state:
        each.unlink(missing_ok=True)
    (folder / "run.conf").write_text("\n".join([
        "[sdl]", "output=opengl", "showmenu=false", f"autolock={autolock}", "[dosbox]", "quit warning=false", "[cpu]", "cycles=5000",
        "[autoexec]", f"mount c {folder}/c -nocachedir", "c:", "KEYS.COM", ""]))
    told()
    move(320, 200)
    focus(window)
    env = {**os.environ, "SDL_POGUE_EMBED_WINDOW": str(window), "SDL_POGUE_EMBED_RECT": str(rect), "SDL_POGUE_EMBED_REQUEST": str(request),
           "SDL_POGUE_EMBED_STATE": str(state), **more}
    program = subprocess.Popen([sys.argv[2], "-conf", str(folder / "run.conf"), "-fastlaunch"], env=env)
    came.before = 0
    end = time.monotonic() + 90
    while not log.exists():
        if program.poll() is not None or time.monotonic() > end:
            sys.exit("the program doesn't start")
        time.sleep(0.2)
    time.sleep(2)
    came()


def stop():
    rect.write_text("quit\n")
    program.wait(30)


wrong = []
try:
    os.environ.pop("WINE_OVERLAY", None)
    start()
    works("a key and a click")

    # the menu has the keyboard's focus or, in gamescope, never gets it
    for whose, name in (window, "the game's window keeps the focus"), (menu, "the menu gets the focus"):
        key("x", 1)
        button(1)
        expect("a key and a button held", lambda new: set(new) == {"K2d", "M01"})
        shift_escape()
        tap("b")
        time.sleep(0.2)
        focus(whose)
        told("pause")
        time.sleep(0.5)
        for each in "c", "Escape", "space":
            tap(each)
        key("x", 0)
        button(0)
        move(100, 100)
        button(1, 3)
        # Enter closes the menu, and is still held after, as is the other mouse button
        key("Return", 1)
        told()
        focus(window)
        time.sleep(1.5)
        key("Return", 0)
        button(0, 3)
        # (a key that is let go may be so twice)
        expect(f"the menu, where {name}", lambda new: set(new) - {"K2a", "K2d"} == {"Kaa", "Kad", "M00"})
        works("a key and a click after it")

        # Shift+Esc closes it too
        shift_escape()
        focus(whose)
        told("pause")
        time.sleep(0.5)
        key("Shift_L", 1)
        key("Escape", 1)
        told()
        focus(window)
        time.sleep(0.5)
        key("Shift_L", 0)
        time.sleep(1)
        key("Escape", 0)
        expect(f"Shift+Esc closes it, where {name}", lambda new: set(new) == {"K2a", "Kaa"})
        works("a key and a click after that")

    shift_escape()
    time.sleep(1.5)
    expect("a menu that doesn't open", lambda new: set(new) == {"K2a", "Kaa"})
    works("a key and a click without it")
    stop()

    start(autolock="true")
    button(1)
    button(0)
    time.sleep(1)
    if "mouse 1" not in state.read_text():
        wrong.append("the mouse is held")
    came()
    shift_escape()
    if not request.exists() or "menu" not in request.read_text() or "mouse 0" not in state.read_text():
        wrong.append("the menu is asked for, and the mouse let go")
    told("pause")
    time.sleep(0.5)
    told()
    expect("the menu with the mouse held", lambda new: set(new) == {"K2a", "Kaa"})
    stop()

    start(WINE_OVERLAY="0")
    shift_escape()
    expect("Shift+Esc without a menu", lambda new: new == ["K2a", "K01", "K81", "Kaa"])
    # the keys that shut Windows 3.x down: Ctrl+Esc, P, Enter, Alt+F4, Enter
    told("keys 1 alt+f4 wait enter")
    time.sleep(8)
    expect("Windows 3.x's keys", lambda new: new == "K1d K01 K81 K9d K19 K99 K1c K9c K38 K3e Kbe Kb8 K1c K9c".split())
    stop()
finally:
    if program and program.poll() is None:
        program.kill()
        program.wait()
if wrong:
    sys.exit("wrong: " + "; ".join(wrong))
