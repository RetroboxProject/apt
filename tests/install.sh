#!/usr/bin/env bash
# Installs all that the repositories have for this distribution, in a clean container.
#
#   tests/install.sh SITE_DIR...
set -euo pipefail

# shellcheck disable=SC1091
. /etc/os-release
suite="${UBUNTU_CODENAME:-${VERSION_CODENAME}}"
export DEBIAN_FRONTEND=noninteractive

indexes=()
for site; do
    site="$(realpath "${site}")"
    printf 'Types: deb\nURIs: file:%s\nSuites: %s\nComponents: main\nSigned-By: %s\n' \
        "${site}" "${suite}" "${site}/retrobox.asc" > "/etc/apt/sources.list.d/retrobox-${site##*/}.sources"
    indexes+=("${site}/dists/${suite}/main/binary-$(dpkg --print-architecture)/Packages")
done
apt-get update --error-on=any
mapfile -t packages < <(awk '/^Package:/ { print $2 }' "${indexes[@]}" | sort -u)
apt-get install --yes --no-install-recommends "${packages[@]}"
dpkg-query --show "${packages[@]}"
