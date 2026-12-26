#!/usr/bin/env bash
# Tests of build-apt.sh with made-up packages and a throwaway key; apt itself
# reads the result, without touching the system.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d)"
export GNUPGHOME="${work}/gnupg"
trap 'gpgconf --kill all; rm -rf "${work}"' EXIT
mkdir -m700 "${GNUPGHOME}"
gpg --quiet --batch --passphrase '' --quick-gen-key Test ed25519 sign never
gpg --armor --export > "${work}/key.asc"

# package NAME VERSION ARCH
package() {
    local dir="${work}/$1_$2_$3"
    mkdir -p "${dir}/DEBIAN" "${work}/debs"
    printf 'Package: %s\nVersion: %s\nArchitecture: %s\nMaintainer: Test\nDescription: test\n' \
        "$1" "$2" "$3" > "${dir}/DEBIAN/control"
    dpkg-deb --build "${dir}" "${work}/debs" > /dev/null
}

build() {
    rm -rf "${work}/site"
    "${here}/build-apt.sh" "${work}/debs" "${work}/key.asc" "${work}/site"
}

# candidate SUITE PACKAGE -> the version that apt would install ("(none)" if it has none)
candidate() {
    local root="${work}/apt"
    rm -rf "${root}"
    mkdir -p "${root}/lists/partial" "${root}/cache/archives/partial"
    printf 'Types: deb\nURIs: file:%s\nSuites: %s\nComponents: main\nSigned-By: %s\n' \
        "${work}/site" "$1" "${work}/key.asc" > "${root}/test.sources"
    local options=(-o Dir::Etc::sourcelist="${root}/test.sources" -o Dir::Etc::sourceparts=/dev/null
        -o Dir::State::lists="${root}/lists" -o Dir::Cache="${root}/cache" -o Dir::State::status=/dev/null
        -o APT::Architecture=amd64 -o APT::Architectures=amd64)
    apt-get "${options[@]}" update --error-on=any > /dev/null
    apt-cache "${options[@]}" policy "$2" | awk '/Candidate:/ { print $2 }'
}

check() {
    [[ "$2" == "$3" ]] || { echo "FAIL $1: expected '$2', got '$3'" >&2; exit 1; }
    echo "ok   $1"
}

package core 0.1 all
package retrostation 0.1-1deb12 amd64
package retrostation 0.1-1deb13 amd64
package retrostation 0.1-1debforky amd64
package retrostation 0.1-1ubuntu24.04 amd64
package hud 0.8-1.20260101.000000~deb13 amd64
package hud 0.8-1.20260101.000000~ubuntu22.04 amd64
check 'one image per distribution of retrostation, without Debian 12' '["debian:testing","debian:trixie","ubuntu:noble"]' "$(build)"
check 'its own build for Debian' 0.1-1deb13 "$(candidate trixie retrostation)"
check 'its own build for testing' 0.1-1debforky "$(candidate forky retrostation)"
check 'its own build for Ubuntu' 0.1-1ubuntu24.04 "$(candidate noble retrostation)"
check 'a mark after ~' 0.8-1.20260101.000000~deb13 "$(candidate trixie hud)"
check 'a package for all' 0.1 "$(candidate noble core)"

# testing becomes Debian 14, and a new Ubuntu LTS is out
package retrostation 0.2-1deb14 amd64
package retrostation 0.2-1ubuntu26.04 amd64
check 'the new distributions, by themselves' \
    '["debian:forky","debian:testing","debian:trixie","ubuntu:noble","ubuntu:resolute"]' "$(build)"
check 'testing goes on as stable, in the same suite' 0.2-1deb14 "$(candidate forky retrostation)"
check 'the new LTS' 0.2-1ubuntu26.04 "$(candidate resolute retrostation)"
check 'the one that is not built any more keeps its last package' 0.1-1ubuntu24.04 "$(candidate noble retrostation)"
