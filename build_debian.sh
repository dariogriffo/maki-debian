#!/bin/bash
# Build the maki binary package (.deb) for this host's architecture, for
# every suite, from the very source package build_src.sh produces.
#
# It is compiled in ubuntu:jammy, the oldest glibc (2.35) of the nine
# suites, so the one binary runs on all of them. Rust and its C/C++
# dependencies (aws-lc, Luau, zstd, tree-sitter) are compiled natively: build
# the arm64 package on an arm64 host (release.yml uses an arm64 runner).
#
# The source package is taken from out/src when it is already there (the
# release workflow puts the one it publishes there), otherwise built.
#
# Produces, in ./out :
#   maki_<ver>-<build>~griffo_<arch>.deb
#
# Usage: ./build_debian.sh <maki_version> <build_version> [amd64|arm64|all]
#   'all' means this host's architecture.
set -euo pipefail

VERSION="${1:-}"
BUILD="${2:-}"
ARCH="${3:-all}"
if [ -z "$VERSION" ] || [ -z "$BUILD" ]; then
    echo "Usage: $0 <maki_version> <build_version> [amd64|arm64|all]" >&2
    echo "Example: $0 0.8.0 1 amd64" >&2
    exit 1
fi

FULL_VERSION="${VERSION}-${BUILD}~griffo"
HOST_ARCH="$(dpkg --print-architecture)"

case "$ARCH" in
    all) ARCH="$HOST_ARCH" ;;
    amd64|arm64) ;;
    *) echo "❌ Unsupported architecture: $ARCH (maki-debian ships amd64 and arm64)" >&2; exit 1 ;;
esac
if [ "$ARCH" != "$HOST_ARCH" ]; then
    echo "❌ maki is compiled natively: build ${ARCH} on a ${ARCH} host (this is ${HOST_ARCH})" >&2
    exit 1
fi

# The source package, built as the user in out/src (never by a container)
if [ ! -f "out/src/maki_${FULL_VERSION}.dsc" ]; then
    rm -rf out/src
    mkdir -p out/src
    (cd out/src && ../../build_src.sh "$VERSION" "$BUILD")
fi

echo "==> Building maki ${FULL_VERSION} (${ARCH})"
docker build -t "maki-${ARCH}" \
    --build-arg "FULL_VERSION=${FULL_VERSION}" \
    -f Dockerfile .

cid="$(docker create "maki-${ARCH}")"
docker cp "${cid}:/out/." ./out/
docker rm "${cid}" > /dev/null

echo ""
echo "Built packages:"
ls -la out/maki_*.deb
