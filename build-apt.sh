#!/usr/bin/env bash
# Makes the signed apt repository from a folder of .deb packages.
#
#   build-apt.sh DEB_DIR KEY SITE_DIR
#
# KEY is the public key; its secret half has to be in the keyring of gpg.
#
# The distributions are not written anywhere: the end of the version of a
# package tells which one it was built for (0.2-1deb13 -> trixie,
# 0.2-1ubuntu24.04 -> noble, 0.2-1debforky -> forky), and each one that
# retrostation is built for gets a suite: the others only have what is left of an
# old release. A package without that mark goes to all the suites.
#
# Prints the container images of the suites, as JSON, for the install test.
set -euo pipefail

debs="${1:?usage: build-apt.sh DEB_DIR KEY SITE_DIR}"
key="${2:?usage: build-apt.sh DEB_DIR KEY SITE_DIR}"
site="${3:?usage: build-apt.sh DEB_DIR KEY SITE_DIR}"

declare -A images=()
while IFS= read -r -d '' deb; do
    suite=all
    if [[ "$(dpkg-deb -f "${deb}" Version)" =~ (deb|ubuntu)([0-9.]+|[a-z]+)$ ]]; then
        distro="${BASH_REMATCH[1]/%deb/debian}"
        release="${BASH_REMATCH[2]}"
        suite="$(awk -F, -v r="${release}" '$1 == r || $1 == r " LTS" || $3 == r { print $3 }' \
            "/usr/share/distro-info/${distro}.csv")"
        [[ -n "${suite}" ]] || { echo "build-apt: ${deb}: unknown release" >&2; exit 1; }
        # Debian 12 has no labwc, so the console session does not install there
        [[ "${suite}" != bookworm ]] || continue
        if [[ "${deb##*/}" == retrostation_* ]]; then
            # a name instead of a number: it was testing when it was built
            [[ "${release}" != "${suite}" ]] || release=testing
            images["${distro}:${release/#[0-9]*/${suite}}"]=1
        fi
    fi
    install -Dm644 -t "${site}/pool/${suite}" "${deb}"
done < <(find "${debs}" -name '*.deb' -print0)
((${#images[@]} > 0)) || { echo "build-apt: there is no retrostation" >&2; exit 1; }

install -m644 "${key}" "${site}/retrobox.asc"
fingerprint="$(gpg --show-keys --with-colons "${key}" | awk -F: '/^fpr/ { print $10; exit }')"

cd "${site}"
mkdir -p pool/all
for pool in pool/*/; do
    suite="$(basename "${pool}")"
    [[ "${suite}" != all ]] || continue
    compgen -G "${pool}retrostation_*" > /dev/null || { rm -r "${pool}"; continue; }
    dist="dists/${suite}"
    for arch in amd64 arm64; do
        index="${dist}/main/binary-${arch}"
        mkdir -p "${index}"
        for dir in pool/all "pool/${suite}"; do
            apt-ftparchive --arch "${arch}" packages "${dir}"
        done > "${index}/Packages"
        gzip -9nk "${index}/Packages"
    done
    release="$(apt-ftparchive \
        -o APT::FTPArchive::Release::Origin=Retrobox \
        -o APT::FTPArchive::Release::Label=Retrobox \
        -o APT::FTPArchive::Release::Suite="${suite}" \
        -o APT::FTPArchive::Release::Codename="${suite}" \
        -o APT::FTPArchive::Release::Architectures="amd64 arm64" \
        -o APT::FTPArchive::Release::Components=main \
        -o APT::FTPArchive::Release::Acquire-By-Hash=yes \
        -o APT::FTPArchive::Release::SHA512=false \
        release "${dist}")"
    gpg --batch --yes --local-user "${fingerprint}" --clearsign --output "${dist}/InRelease" <<< "${release}"
    # by-hash: a cache with an old index and a new InRelease cannot mix them.
    # apt asks for the strongest hash of InRelease, which is this one
    for file in "${dist}"/main/binary-*/Packages*; do
        install -Dm644 "${file}" "$(dirname "${file}")/by-hash/SHA256/$(sha256sum "${file}" | cut -d' ' -f1)"
    done
done

printf '%s\n' "${!images[@]}" | sort | jq -Rnc '[inputs]'
