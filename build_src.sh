#!/bin/bash
# Build the *source* package (.dsc + .orig.tar.gz + .debian.tar.xz), one for
# every suite, for upload to deb.griffo.io. build_debian.sh builds the
# binaries from this same source package.
#
# The orig tarball is upstream's source at tag v<ver> plus the Rust stable
# release manifest of the day (channel-rust-<rust>.toml and its .asc), which
# pins the toolchain debian/rules compiles with, as upstream's release CI uses
# the current stable. One tarball, as the mirror imports a single orig per
# source package. Fixed order, owner, mode and mtime.
#
# Usage: ./build_src.sh <maki_version> <build_version>
set -euo pipefail

VERSION="${1:-}"
BUILD="${2:-}"
if [ -z "$VERSION" ] || [ -z "$BUILD" ]; then
    echo "Usage: $0 <maki_version> <build_version>" >&2
    echo "Example: $0 0.8.0 1" >&2
    exit 1
fi

HERE="$(cd "$(dirname "$0")" && pwd)"
PACKAGE_NAME="maki"
ORIG_TARBALL="${PACKAGE_NAME}_${VERSION}.orig.tar.gz"
BUILD_DIR="${PACKAGE_NAME}-${VERSION}"
RUST_DIST="https://static.rust-lang.org/dist"

# A rebuild of an upstream version already released here (a +N build bump)
# must ship the very same orig tarball: the pool holds one per upstream
# version and reprepro refuses a different one. Reuse the earlier release's copy.
if [ ! -f "$ORIG_TARBALL" ]; then
    for ((b = BUILD - 1; b >= 1; b--)); do
        if wget -q "https://github.com/dariogriffo/maki-debian/releases/download/${VERSION}%2B${b}/${ORIG_TARBALL}" -O "$ORIG_TARBALL"; then
            echo "  Reusing $ORIG_TARBALL from release ${VERSION}+${b}"
            break
        fi
        rm -f "$ORIG_TARBALL"
    done
fi

if [ ! -f "$ORIG_TARBALL" ]; then
    echo "Assembling $ORIG_TARBALL..."
    rm -rf dl "$BUILD_DIR"
    mkdir dl
    wget -q "https://github.com/tontinton/maki/archive/refs/tags/v${VERSION}.tar.gz" -O "dl/maki.tar.gz"
    tar -xzf dl/maki.tar.gz
    [ -f "$BUILD_DIR/Cargo.toml" ] && [ -f "$BUILD_DIR/Cargo.lock" ] || {
        echo "❌ unexpected upstream tarball layout (no $BUILD_DIR/Cargo.toml)" >&2; exit 1; }
    grep -qx "version = \"${VERSION}\"" "$BUILD_DIR/Cargo.toml" || {
        echo "❌ $BUILD_DIR/Cargo.toml is not version ${VERSION}" >&2; exit 1; }

    # Today's stable Rust, signature-checked, and at least upstream's rust-version.
    gpg --dearmor < "$HERE/debian/upstream/signing-key.asc" > dl/rust.gpg
    wget -q "${RUST_DIST}/channel-rust-stable.toml" -O dl/stable.toml
    wget -q "${RUST_DIST}/channel-rust-stable.toml.asc" -O dl/stable.toml.asc
    gpgv --keyring "$PWD/dl/rust.gpg" dl/stable.toml.asc dl/stable.toml
    RUST="$(grep -A1 -x '\[pkg.rust\]' dl/stable.toml | sed -n 's/^version = "\([0-9.]*\) .*/\1/p')"
    [[ "$RUST" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "❌ cannot read the stable Rust version" >&2; exit 1; }
    MSRV="$(sed -n 's/^rust-version = "\([0-9.]*\)"/\1/p' "$BUILD_DIR/Cargo.toml" | head -1)"
    if [ -n "$MSRV" ] && [ "$(printf '%s\n%s\n' "$MSRV" "$RUST" | sort -V | head -1)" != "$MSRV" ]; then
        echo "❌ maki ${VERSION} needs Rust ${MSRV}, stable is ${RUST}" >&2; exit 1
    fi
    wget -q "${RUST_DIST}/channel-rust-${RUST}.toml" -O "$BUILD_DIR/channel-rust-${RUST}.toml"
    wget -q "${RUST_DIST}/channel-rust-${RUST}.toml.asc" -O "$BUILD_DIR/channel-rust-${RUST}.toml.asc"
    gpgv --keyring "$PWD/dl/rust.gpg" "$BUILD_DIR/channel-rust-${RUST}.toml.asc" "$BUILD_DIR/channel-rust-${RUST}.toml"
    echo "  Rust toolchain: ${RUST} (maki needs ${MSRV:-any})"

    # The newest file in upstream's tarball dates it. TZ and --mode keep the
    # host's timezone and umask out of the bytes.
    MTIME="$(TZ=UTC tar -tvzf dl/maki.tar.gz --full-time | awk '{print $4" "$5}' | sort | tail -1)"
    tar --sort=name --owner=0 --group=0 --numeric-owner --mode=go-w --mtime="${MTIME} UTC" \
        -cf - "$BUILD_DIR" | gzip -n -9 > "$ORIG_TARBALL"
    rm -rf dl "$BUILD_DIR"
    echo "  Saved as $ORIG_TARBALL"
else
    echo "  Using existing $ORIG_TARBALL"
fi

FULL_VERSION="${VERSION}-${BUILD}~griffo"
echo "  Building source package ${FULL_VERSION}..."
rm -rf "$BUILD_DIR"
tar -xzf "$ORIG_TARBALL"
cp -r "$HERE/debian" "$BUILD_DIR/"
cat > "$BUILD_DIR/debian/changelog" << EOC
maki (${FULL_VERSION}) stable; urgency=medium

  * New upstream release ${VERSION}.

 -- Dario Griffo <dariogriffo@gmail.com>  $(date -R)
EOC
dpkg-source -b "$BUILD_DIR"
rm -rf "$BUILD_DIR"

echo ""
echo "Source package created:"
ls -la "${PACKAGE_NAME}_${FULL_VERSION}.dsc" "$ORIG_TARBALL" "${PACKAGE_NAME}_${FULL_VERSION}.debian.tar.xz"
