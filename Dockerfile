# Versions must fit together: libkrun 1.x needs libkrunfw 5.x, and crun loads
# libkrun.so.1. libkrun 2.x is not compatible with this.
ARG DEBIAN=trixie
ARG LIBKRUN=1.19.8
ARG LIBKRUNFW=5.6.5
ARG CRUN=1.32

FROM debian:${DEBIAN}-slim AS base
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl build-essential

FROM base AS libkrunfw
ARG LIBKRUNFW
RUN apt-get install -y --no-install-recommends git python3-pyelftools bc kmod cpio flex bison \
    libncurses-dev libelf-dev libssl-dev dwarves xz-utils rsync
RUN mkdir /src && curl -fsSL https://github.com/libkrun/libkrunfw/archive/refs/tags/v${LIBKRUNFW}.tar.gz | tar xz -C /src --strip-components=1
RUN make -C /src -j"$(nproc)" && make -C /src PREFIX=/usr/local DESTDIR=/dist install

FROM rust:slim-${DEBIAN} AS libkrun
ARG LIBKRUN
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl make patchelf llvm libclang-dev clang libc6-dev libcap-ng-dev pkgconf
RUN mkdir /src && curl -fsSL https://github.com/libkrun/libkrun/archive/refs/tags/v${LIBKRUN}.tar.gz | tar xz -C /src --strip-components=1
RUN make -C /src BLK=1 NET=1 && make -C /src PREFIX=/usr/local DESTDIR=/dist install

FROM base AS crun
ARG CRUN
RUN apt-get install -y --no-install-recommends pkgconf libtool autoconf automake python3 go-md2man \
    libsystemd-dev libcap-dev libseccomp-dev libyajl-dev libjson-c-dev
COPY --from=libkrun /dist/usr/local/include/ /usr/local/include/
RUN mkdir /src && curl -fsSL https://github.com/containers/crun/releases/download/${CRUN}/crun-${CRUN}.tar.gz | tar xz -C /src --strip-components=1
WORKDIR /src
# adds the annotation krun.disks: attach disk images as virtio-blk devices
ADD krun-disks.patch /
RUN patch -p1 < /krun-disks.patch
RUN ./configure --prefix=/usr/local --with-libkrun && make -j"$(nproc)" && make install DESTDIR=/dist

FROM scratch
COPY --from=crun /dist/usr/local/bin/ /bin/
COPY --from=libkrun /dist/usr/local/lib64/ /lib/
COPY --from=libkrunfw /dist/usr/local/lib/x86_64-linux-gnu/ /lib/
