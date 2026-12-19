# Compile maki in the oldest suite's userland, so the one binary runs on
# every suite: jammy has the oldest glibc (2.35) of the nine. Built natively
# (the arm64 package on an arm64 host), from the source package in out/src.
FROM ubuntu:jammy

ENV DEBIAN_FRONTEND=noninteractive
ENV DEB_BUILD_OPTIONS=noddebs

ARG FULL_VERSION

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
        build-essential debhelper dpkg-dev ca-certificates cmake gpg gpgv \
        pkg-config wget xz-utils \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /build
COPY out/src/ /build/

RUN dpkg-source -x "maki_${FULL_VERSION}.dsc" maki \
 && cd maki \
 && dpkg-buildpackage -b -us -uc -Zxz

RUN mkdir -p /out && cp /build/maki_*.deb /out/ && chmod 644 /out/*.deb
