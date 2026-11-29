#!/bin/bash
set -euo pipefail

# shellcheck disable=SC1091
source /common.sh

if [[ $(uname -m) == "armv7"* ]]; then
  pinfo "Skipping libmirisdr for armv7..."
  exit 0
fi

SCRIPT_VERSION="2"
COMPONENT="libmirisdr-5"
REPO_URL="https://github.com/ericek111/libmirisdr-5"
REF="master"
STAGED_PREFIX="$BUILD_ROOTFS/usr/local"
ARTIFACTS=(
  "$STAGED_PREFIX/lib/libmirisdr.so"
  "$STAGED_PREFIX/lib/libmirisdr.so.*"
  "$STAGED_PREFIX/include/mirisdr.h"
  "$STAGED_PREFIX/include/mirisdr_export.h"
  "$STAGED_PREFIX/lib/pkgconfig/libmirisdr.pc"
)

if cache_component_should_build "$COMPONENT" "$REPO_URL" "$REF" "${ARTIFACTS[@]}"; then
  pinfo "Install libmirisdr-5..."
  git_ensure_repo "libmirisdr-5" "$REPO_URL"
  git_checkout_ref "libmirisdr-5" "$REF"
  patch -d libmirisdr-5 -p1 < /files/mirisdr/pkgconfig-libusb.patch
  cmakebuild libmirisdr-5
  cache_component_record "$COMPONENT" "$REPO_URL" "$REF" "$SCRIPT_VERSION" "${ARTIFACTS[@]}"
else
  # SoapyMiri links against libmirisdr in the build image.
  install -d /usr/local/include /usr/local/lib/pkgconfig
  cp -a "$STAGED_PREFIX/include"/mirisdr{,_export}.h /usr/local/include/
  cp -a "$STAGED_PREFIX/lib"/libmirisdr.so* /usr/local/lib/
  cp -a "$STAGED_PREFIX/lib/pkgconfig/libmirisdr.pc" /usr/local/lib/pkgconfig/
  ldconfig
fi
