#!/usr/bin/env bash
# Installs the .deb and .rpm packages in clean containers and runs the binaries.
#
# Usage: scripts/release/test-packages.sh <package-dir>
# Needs Docker.
set -euo pipefail

if [ "$#" -ne 1 ]; then
  echo "usage: $0 <package-dir>" >&2
  exit 1
fi

pkg_dir="$(cd "$1" && pwd)"

# the z flag lets the mount work on SELinux machines such as Fedora
echo "== deb on ubuntu:22.04"
docker run --rm -v "$pkg_dir:/pkg:ro,z" ubuntu:22.04 bash -euo pipefail -c '
  apt-get update -qq
  apt-get install -y -qq /pkg/*.deb
  fedimintd-escrow version-hash
  fedimint-escrow-cli --help > /dev/null
'

echo "== rpm on fedora"
docker run --rm -v "$pkg_dir:/pkg:ro,z" fedora:latest bash -euo pipefail -c '
  dnf install -y -q /pkg/*.rpm
  fedimintd-escrow version-hash
  fedimint-escrow-cli --help > /dev/null
'

echo "packages OK"
