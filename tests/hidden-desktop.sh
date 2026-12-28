#!/bin/bash
# Runs a command on an invisible X desktop, never on the real one.
# usage: tests/hidden-desktop.sh COMMAND...    SCREEN is its size (1280x800)
set -u
# Without the computer's controllers, which the player may be using, and in a network of its own with nothing in it
if [ "${1:-}" = --alone ]; then
  shift; ip link set lo up
  mount -t tmpfs -o mode=1777 none /tmp/.X11-unix && mount -t tmpfs none /dev/input || exit 125
  for each in /dev/hidraw*; do [ ! -e "$each" ] || { mount --bind /dev/null "$each" && mount -o remount,bind,nodev "$each"; } || exit 125; done
else
  unshare --map-current-user --keep-caps -m -n true || { echo "no namespace of its own for the hidden desktop" >&2; exit 125; }
  exec unshare --map-current-user --keep-caps -m -n "$0" --alone "$@"
fi
dir=$(mktemp -d)
mkdir -m 700 "$dir/run"
# A folder of its own for sockets, and no way to the real desktop: clearing WAYLAND_DISPLAY isn't enough, as libwayland then
# takes wayland-0. Nor to its D-Bus, nor the real speakers, whatever sound driver is asked for
export XDG_RUNTIME_DIR=$dir/run WAYLAND_DISPLAY=/nonexistent DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent
export PIPEWIRE_REMOTE=none PULSE_SERVER=unix:/nonexistent ALSA_CONFIG_PATH=/nonexistent
unset DISPLAY XAUTHORITY
child=
over() {
  if [ -n "$child" ] && kill -- -"$child" 2> /dev/null; then
    for _ in {1..40}; do kill -0 -- -"$child" 2> /dev/null || break; sleep 0.1; done
    kill -9 -- -"$child" 2> /dev/null
  fi
  rm -rf "$dir"
}
trap over EXIT
trap 'exit 143' TERM INT
# in a process group of its own, so that nothing is left when this is cut short
setsid xvfb-run -a -s "-screen 0 ${SCREEN:-1280x800}x24" "$@" & child=$!
wait $child
exit $?
