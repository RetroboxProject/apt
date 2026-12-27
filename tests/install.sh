#!/usr/bin/env bash
# Installs all that the repositories have for this distribution, in a clean container.
# Not nx-debian's packages (nxd-*), which are for a Nintendo Switch.
#
#   tests/install.sh SITE_DIR...
set -euo pipefail

# shellcheck disable=SC1091
. /etc/os-release

with_apt() {
    local site suite="${UBUNTU_CODENAME:-${VERSION_CODENAME}}"
    local -a indexes=() packages=()
    export DEBIAN_FRONTEND=noninteractive
    for site; do
        printf 'Types: deb\nURIs: file:%s\nSuites: %s\nComponents: main\nSigned-By: %s\n' \
            "${site}" "${suite}" "${site}/retrobox.asc" > "/etc/apt/sources.list.d/retrobox-${site##*/}.sources"
        indexes+=("${site}/dists/${suite}/main/binary-$(dpkg --print-architecture)/Packages")
    done
    apt-get update --error-on=any
    mapfile -t packages < <(awk '/^Package: / && $2 !~ /^nxd-/ { print $2 }' "${indexes[@]}" | sort -u)
    apt-get install --yes --no-install-recommends "${packages[@]}"
    dpkg-query --show "${packages[@]}"
}

with_dnf() {
    local site
    local -a packages=()
    for site; do
        printf '[retrobox-%s]\nname=Retrobox\nbaseurl=file://%s/fedora/%s\ngpgkey=file://%s\nrepo_gpgcheck=1\ngpgcheck=0\n' \
            "${site##*/}" "${site}" "${VERSION_ID}" "${site}/retrobox.asc" > "/etc/yum.repos.d/retrobox-${site##*/}.repo"
    done
    # libvlc, for retrostation, is in RPM Fusion
    rpm --query --quiet rpmfusion-free-release ||
        dnf --assumeyes install "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-${VERSION_ID}.noarch.rpm"
    mapfile -t packages < <(dnf --assumeyes --quiet --disablerepo='*' --enablerepo='retrobox-*' \
        repoquery --queryformat 'package %{name}\n' | sed -n 's/^package //p' | sort -u)
    dnf --assumeyes --setopt=install_weak_deps=False install "${packages[@]}"
    dnf --assumeyes --setopt=install_weak_deps=False upgrade "${packages[@]}"
    rpm --query "${packages[@]}"
}

sites=()
for site; do
    sites+=("$(realpath "${site}")")
done
((${#sites[@]} > 0)) || { echo "usage: install.sh SITE_DIR..." >&2; exit 2; }
if command -v apt-get > /dev/null; then
    with_apt "${sites[@]}"
else
    with_dnf "${sites[@]}"
fi
