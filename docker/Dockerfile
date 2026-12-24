# What DOSBox-X is built in: Ubuntu 22.04 (glibc 2.35), so that it runs on anything newer. SDL2, FluidSynth, SDL_net, libpng, zlib
# and the C++ runtime are linked in; SDL2 opens X11, Wayland, PulseAudio, PipeWire and ALSA when it runs, so only their headers
# are needed.
FROM ubuntu:22.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential autoconf automake libtool pkg-config cmake nasm ca-certificates file patchelf \
    libx11-dev libxext-dev libxrandr-dev libxi-dev libxcursor-dev libxinerama-dev libxss-dev libxkbcommon-dev \
    libxxf86vm-dev libwayland-dev wayland-protocols libdecor-0-dev libegl-dev libgl-dev libgles-dev libdrm-dev libgbm-dev \
    libpulse-dev libasound2-dev libpipewire-0.3-dev libudev-dev libdbus-1-dev libibus-1.0-dev \
    libpng-dev zlib1g-dev libncurses-dev \
 && rm -rf /var/lib/apt/lists/*
