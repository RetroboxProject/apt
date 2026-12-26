#!/usr/bin/env bash
# Installs all that the repository has for this distribution, in a clean container.
#
#   tests/install.sh SITE_DIR
set -euo pipefail

site="$(realpath "${1:?usage: install.sh SITE_DIR}")"
# shellcheck disable=SC1091
. /etc/os-release
suite="${UBUNTU_CODENAME:-${VERSION_CODENAME}}"
export DEBIAN_FRONTEND=noninteractive

printf 'Types: deb\nURIs: file:%s\nSuites: %s\nComponents: main\nSigned-By: %s\n' \
    "${site}" "${suite}" "${site}/retrobox.asc" > /etc/apt/sources.list.d/retrobox.sources
apt-get update --error-on=any
mapfile -t packages < <(awk '/^Package:/ { print $2 }' \
    "${site}/dists/${suite}/main/binary-$(dpkg --print-architecture)/Packages" | sort -u)
apt-get install --yes --no-install-recommends "${packages[@]}"
dpkg-query --show "${packages[@]}"
