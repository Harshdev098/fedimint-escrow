#!/usr/bin/env bash
# Builds .deb and .rpm packages from already built binaries.
#
# Usage: scripts/release/package-linux.sh <bin-dir> <version> <out-dir>
#   bin-dir  folder that contains the fedimintd and fedimint-cli binaries
#   version  package version without a leading v, e.g. 0.1.0 or 0.1.0-rc.1
#   out-dir  where the .deb, .rpm and .sha256 files are written
#
# Needs nfpm: go install github.com/goreleaser/nfpm/v2/cmd/nfpm@v2.41.0
set -euo pipefail

if [ "$#" -ne 3 ]; then
  echo "usage: $0 <bin-dir> <version> <out-dir>" >&2
  exit 1
fi

bin_dir="$(cd "$1" && pwd)"
version="$2"
out_dir="$3"

command -v nfpm > /dev/null || { echo "nfpm not found on PATH" >&2; exit 1; }

case "$(uname -m)" in
  x86_64) arch=amd64 ;;
  aarch64 | arm64) arch=arm64 ;;
  *) echo "unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

mkdir -p "$out_dir"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

package() {
  local bin="$1"
  local description="$2"

  [ -x "$bin_dir/$bin" ] || { echo "missing binary: $bin_dir/$bin" >&2; exit 1; }

  cat > "$work/$bin.yaml" <<EOF
name: ${bin}
arch: ${arch}
platform: linux
version: ${version}
version_schema: semver
maintainer: The Fedimint Developers
description: ${description}
homepage: https://github.com/fedimint/fedimint-escrow
license: MIT
conflicts:
  - ${bin}
contents:
  - src: ${bin_dir}/${bin}
    dst: /usr/bin/${bin}
    file_info:
      mode: 0755
overrides:
  deb:
    depends:
      - libc6
      - libgcc-s1
      - libstdc++6
  rpm:
    depends:
      - glibc
      - libgcc
      - libstdc++
EOF

  nfpm package --config "$work/$bin.yaml" --packager deb --target "$out_dir"
  nfpm package --config "$work/$bin.yaml" --packager rpm --target "$out_dir"
}

package fedimintd-escrow "Fedimint guardian daemon with the escrow module"
package fedimint-escrow-cli "Fedimint client with the escrow module"

(cd "$out_dir" && for f in *.deb *.rpm; do sha256sum "$f" > "$f.sha256"; done)
echo "packages written to $out_dir"
