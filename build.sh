#!/bin/bash
# Build everything locally: the source package and the binary package for
# this host's architecture (built from that source package).
# Usage: ./build.sh <maki_version> <build_version>
set -euo pipefail
./build_src.sh "$1" "$2"
./build_debian.sh "$1" "$2" all
