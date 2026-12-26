#!/usr/bin/env bash
# Downloads the .deb packages of the last releases of repositories.list.
#
#   fetch-releases.sh DEST_DIR
#
# Pre-releases (the continuous builds) are left out. The last KEEP releases of
# each repository are taken, not only the newest: a distribution that a release
# no longer builds for keeps its last packages for a while.
# The gh CLI does the downloads (GH_TOKEN).
set -euo pipefail

KEEP=3
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
dest="${1:?usage: fetch-releases.sh DEST_DIR}"

while read -r repo; do
    tags="$(gh release list --repo "${repo}" --exclude-pre-releases --exclude-drafts \
        --limit "${KEEP}" --json tagName --jq '.[].tagName')"
    [[ -n "${tags}" ]] || { echo "fetch-releases: ${repo} has no releases" >&2; exit 1; }
    for tag in ${tags}; do
        dir="${dest}/${repo#*/}/${tag}"
        # amd64v3 stays out: to apt it is the same package as the amd64 one
        gh release download "${tag}" --repo "${repo}" --dir "${dir}" --pattern SHA256SUMS \
            --pattern '*_all.deb' --pattern '*_amd64.deb' --pattern '*_arm64.deb'
        # GitHub publishes "~" as ".", and SHA256SUMS may have the name before that
        (cd "${dir}" && sed 's/~/./g' SHA256SUMS | sha256sum --check --quiet --strict --ignore-missing)
        echo "${repo} ${tag}: $(find "${dir}" -name '*.deb' | wc -l) packages"
    done
done < <(grep -v '^#' "${here}/repositories.list")
