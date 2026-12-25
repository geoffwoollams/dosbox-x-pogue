# IPX and a serial link over the network, as games use them: starts DOSBox-X with an IPX server and a null modem that waits, sends
# the server packets too short to be any, joins it, and calls the null modem twice.
# usage: network.py FOLDER PROGRAM    Needs a DISPLAY, and a network of its own
import pathlib
import socket
import struct
import subprocess
import sys
import time

folder, program = pathlib.Path(sys.argv[1]), sys.argv[2]
IPX, SERIAL = 2130, 2131


def start(name, serial, ipx, *lines):
    conf, log = folder / f"{name}.conf", folder / f"{name}.txt"
    conf.write_text("\n".join(["[sdl]", "output=surface", "showmenu=false", "[dosbox]", "quit warning=false", "[ipx]", f"ipx={ipx}",
                               "[serial]", f"serial1={serial}", "[autoexec]", *lines, ""]))
    with open(log, "w") as out:
        return subprocess.Popen([program, "-conf", str(conf), "-fastlaunch"], stdout=out, stderr=out), log


def until(what, true, seconds=60):
    end = time.monotonic() + seconds
    while not true():
        if server.poll() is not None:
            sys.exit(f"DOSBox-X ended with {server.returncode}, waiting for: {what}")
        if time.monotonic() > end:
            sys.exit(f"not in {seconds} seconds: {what}")
        time.sleep(0.1)


def stop(process):
    process.kill()
    process.wait()


def answer():
    try:
        return line.recv(2000)
    except TimeoutError:
        return b""


server, log = start("server", f"nullmodem sock:1 port:{SERIAL}", "true", f"ipxnet startserver {IPX}", "echo ready > con")
try:
    line = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    line.connect(("127.0.0.1", IPX))
    line.settimeout(1)
    # an echo packet to nobody asks to join
    join = struct.pack(">HHBB", 0xffff, 30, 0, 0) + struct.pack(">I6sH", 0, bytes(6), 2) * 2
    got = b""

    def joined():
        global got
        try:
            line.send(join)
        except ConnectionRefusedError:
            return False # not listening yet
        try:
            got = answer()
        except ConnectionRefusedError:
            return False
        return got != b""
    until("the IPX server's answer", joined)
    if len(got) != 30 or got[:4] != join[:4] or got[5] != 0:
        sys.exit(f"the IPX server answered {got.hex()}")
    line.settimeout(0.5)
    while answer():
        pass # to the times it asked before
    for size in range(30):
        line.send(join[:size])
        time.sleep(0.02)
    line.settimeout(0.3)
    if got := answer():
        sys.exit(f"the IPX server took a packet that is too short for one, and answered {got.hex()}")

    for call, address in (1, "127.0.0.1"), (2, "localhost"):
        caller, _ = start(f"caller{call}", f"nullmodem sock:1 server:{address} port:{SERIAL}", "false")
        try:
            until(f"call {call} is taken", lambda: log.read_text(errors="replace").count("has connected") == call)
            time.sleep(1)
        finally:
            stop(caller)
        until(f"the end of call {call} is noticed", lambda: log.read_text(errors="replace").count("Disconnected") == call)
finally:
    if server.poll() is None:
        stop(server)
