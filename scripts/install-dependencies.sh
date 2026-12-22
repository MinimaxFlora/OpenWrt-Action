#!/usr/bin/env bash
# Own dependency script because sbwml openwrt-build-setup hardcodes noble
# apt sources, which break the ubuntu-26.04 runner image.
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

# Runner-native sources keep package versions aligned with the runner image.
sudo apt-get update

# Package set follows the sbwml setup list, adapted to 26.04 names such as
# libncurses-dev, plus libbpf-dev for the host BPF toolchain.
sudo apt-get install -y --no-install-recommends \
    ack \
    antlr3 \
    asciidoc \
    autoconf \
    automake \
    autopoint \
    binutils \
    bison \
    build-essential \
    bzip2 \
    ccache \
    clang \
    cmake \
    cpio \
    curl \
    device-tree-compiler \
    file \
    flex \
    gawk \
    gcc-multilib \
    g++-multilib \
    gettext \
    git \
    gperf \
    haveged \
    help2man \
    intltool \
    jq \
    libc6-dev-i386 \
    libelf-dev \
    libglib2.0-dev \
    libgmp3-dev \
    libltdl-dev \
    libmpc-dev \
    libmpfr-dev \
    libncurses-dev \
    libpython3-dev \
    libreadline-dev \
    libssl-dev \
    libtool \
    libyaml-dev \
    libz-dev \
    lld \
    llvm \
    lrzsz \
    mkisofs \
    msmtp \
    nano \
    ninja-build \
    p7zip \
    p7zip-full \
    patch \
    pkgconf \
    python3 \
    python3-pip \
    python3-ply \
    python3-docutils \
    python3-pyelftools \
    qemu-utils \
    re2c \
    rsync \
    scons \
    squashfs-tools \
    subversion \
    swig \
    texinfo \
    uglifyjs \
    upx-ucl \
    unzip \
    vim \
    wget \
    xmlto \
    xxd \
    zlib1g-dev \
    zstd \
    libbpf-dev

# Some OpenWrt host tools probe docker-init, so expose it when available
# without letting an optional package fail the whole build.
if sudo apt-get install -y --no-install-recommends docker.io; then
    if [[ -e /usr/libexec/docker/docker-init ]]; then
        sudo ln -sf /usr/libexec/docker/docker-init /usr/local/bin/docker-init
        echo "docker-init linked to /usr/local/bin/docker-init"
    else
        echo "docker.io installed but docker-init was not found; continuing"
    fi
else
    echo "docker.io install failed; continuing without docker-init"
fi

# Dropping apt lists returns disk space to the firmware build.
sudo apt-get clean
