#!/usr/bin/env bash
# Makes the signed dnf repositories from a folder of .rpm packages, one for each
# Fedora: SITE_DIR/fedora/<version>, with its two architectures.
#
#   build-dnf.sh RPM_DIR KEY SITE_DIR
#
# As in build-apt.sh, KEY is the public key, and the packages say the versions
# (0.2-1.fc45 -> 45), which are the ones that retrostation is built for; one
# without that mark goes to all of them. The packages are not signed: their
# checksums are in the index, and the index is.
#
# Prints the container images of the versions, as JSON, for the install test.
set -euo pipefail

rpms="${1:?usage: build-dnf.sh RPM_DIR KEY SITE_DIR}"
key="${2:?usage: build-dnf.sh RPM_DIR KEY SITE_DIR}"
site="${3:?usage: build-dnf.sh RPM_DIR KEY SITE_DIR}"

for_all=()
while IFS= read -r -d '' rpm; do
    if [[ "$(rpm --query --package --nosignature --queryformat '%{RELEASE}' "${rpm}")" =~ \.fc([0-9]+)$ ]]; then
        install -Dm644 -t "${site}/fedora/${BASH_REMATCH[1]}" "${rpm}"
    else
        for_all+=("${rpm}")
    fi
done < <(find "${rpms}" -name '*.rpm' -print0)
compgen -G "${site}/fedora/*/retrostation-*" > /dev/null || { echo "build-dnf: there is no retrostation" >&2; exit 1; }

fingerprint="$(gpg --show-keys --with-colons "${key}" | awk -F: '/^fpr/ { print $10; exit }')"
for repo in "${site}"/fedora/*/; do
    compgen -G "${repo}retrostation-*" > /dev/null || { rm -r "${repo}"; continue; }
    ((${#for_all[@]} == 0)) || install -m644 -t "${repo}" "${for_all[@]}"
    createrepo_c --quiet --no-database "${repo}"
    gpg --batch --yes --local-user "${fingerprint}" --armor --detach-sign "${repo}/repodata/repomd.xml"
    echo "fedora:$(basename "${repo}")"
done | jq -Rnc '[inputs]'
