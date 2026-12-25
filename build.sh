#!/bin/bash
# Builds crun-binary.tar.gz with podman or docker (set ENGINE to choose one).
# Versions can be changed with e.g.: ./build.sh --build-arg CRUN=1.32
set -eo pipefail

cd "$(dirname "$0")"
: "${ENGINE:=$(command -v podman || command -v docker)}"

rm -f crun-binary.tar crun-binary.tar.gz
"$ENGINE" build -o type=tar,dest=crun-binary.tar "$@" .
gzip crun-binary.tar
tar tvf crun-binary.tar.gz
