# The same for ARM64 (docker/Dockerfile), cross-compiled on an x86-64 computer.
FROM ubuntu:22.04
ENV DEBIAN_FRONTEND=noninteractive
RUN dpkg --add-architecture arm64 \
 && sed -i 's/^deb http/deb [arch=amd64] http/' /etc/apt/sources.list \
 && printf 'deb [arch=arm64] http://ports.ubuntu.com/ubuntu-ports jammy main universe\ndeb [arch=arm64] http://ports.ubuntu.com/ubuntu-ports jammy-updates main universe\ndeb [arch=arm64] http://ports.ubuntu.com/ubuntu-ports jammy-security main universe\n' > /etc/apt/sources.list.d/arm64.list \
 && apt-get update && apt-get install -y --no-install-recommends \
    build-essential gcc-aarch64-linux-gnu g++-aarch64-linux-gnu autoconf automake libtool pkg-config cmake ca-certificates file \
    libwayland-bin wayland-protocols \
    libx11-dev:arm64 libxext-dev:arm64 libxrandr-dev:arm64 libxi-dev:arm64 libxcursor-dev:arm64 libxinerama-dev:arm64 \
    libxss-dev:arm64 libxkbcommon-dev:arm64 libxxf86vm-dev:arm64 libwayland-dev:arm64 libdecor-0-dev:arm64 libegl-dev:arm64 \
    libgl-dev:arm64 libgles-dev:arm64 libdrm-dev:arm64 libgbm-dev:arm64 libpulse-dev:arm64 libasound2-dev:arm64 \
    libpipewire-0.3-dev:arm64 libudev-dev:arm64 libdbus-1-dev:arm64 libibus-1.0-dev:arm64 \
    libpng-dev:arm64 zlib1g-dev:arm64 libncurses-dev:arm64 \
 && rm -rf /var/lib/apt/lists/*
ENV PKG_CONFIG_LIBDIR=/usr/lib/aarch64-linux-gnu/pkgconfig:/usr/share/pkgconfig
