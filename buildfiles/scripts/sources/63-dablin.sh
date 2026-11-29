#!/bin/bash
set -euo pipefail

# shellcheck disable=SC1091
source /common.sh

if [[ $(detect_version_codename) != bookworm ]]; then
  exit 0
fi

upstream_version=1.16.0
debian_version="${upstream_version}-2"
bookworm_version="${debian_version}~bpo12+1"
architecture=$(dpkg --print-architecture)
cache_dir="$BUILD_CACHE/dablin"
package="dablin_${bookworm_version}_${architecture}.deb"

if [[ ! -s "$cache_dir/$package" || ${FORCE_REBUILD:-0} == 1 ]]; then
  pinfo "Building dablin ${bookworm_version} for ${architecture}..."
  DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    libfaad-dev libgtkmm-3.0-dev libmpg123-dev libsdl2-dev

  mkdir -p "$cache_dir"
  build_dir=$(mktemp -d "$cache_dir/build.XXXXXX")
  trap 'rm -rf "$build_dir"' EXIT
  cd "$build_dir"

  debian_pool=https://deb.debian.org/debian/pool/main/d/dablin
  source_control="dablin_${debian_version}.dsc"
  upstream_archive="dablin_${upstream_version}.orig.tar.xz"
  debian_archive="dablin_${debian_version}.debian.tar.xz"
  wget --timeout=30 --tries=3 \
    "$debian_pool/$source_control" "$debian_pool/$upstream_archive" "$debian_pool/$debian_archive"
  sha256sum --check <<EOF
4283338e44f5ac9a4736a5d9b8b01ebef04c84eec94b5222d42bbd48ab60e870  $source_control
f85c73911d31e02e7cde0997e3b982bbf6497926aa4a8989cccd3c7a9d736d91  $upstream_archive
4ab67a29bd774374a55599280810851b2ac5e31032f524848ea38e5b3c23baa1  $debian_archive
EOF
  # All source files were checked against the pinned Debian checksums above.
  dpkg-source --no-check -x "$source_control" source
  (
    cd source
    sed -i "1s/([^)]*)/(${bookworm_version})/" debian/changelog
    dpkg-buildpackage -b -us -uc
  )
  mv "$package" "$cache_dir/$package"
fi

install -D -m 0644 "$cache_dir/$package" /build_artifacts/dablin.deb
