#!/usr/bin/env bash
# Downloads the .deb and .rpm packages of the repositories of repositories.list.
#
#   fetch-releases.sh releases DEST_DIR      their last three releases
#   fetch-releases.sh prereleases DEST_DIR   their last pre-release, if they have one
#
# Three releases, not only the newest: a distribution that a release no longer
# builds for keeps its last packages for a while. The ones of the tarball of all of
# Retrobox (vX.Y-tarball) have no packages, and do not count.
# The gh CLI does the downloads (GH_TOKEN).
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
kind="${1:-}"
dest="${2:?usage: fetch-releases.sh releases|prereleases DEST_DIR}"
case "${kind}" in
    releases) wanted='map(select(.isPrerelease or (.tagName | endswith("-tarball")) | not))[:3]' ;;
    prereleases) wanted='map(select(.isPrerelease))[:1]' ;;
    *) echo "fetch-releases: unknown kind: ${kind}" >&2; exit 2 ;;
esac

while read -r repo; do
    tags="$(gh release list --repo "${repo}" --exclude-drafts --limit 100 \
        --json tagName,isPrerelease --jq "${wanted}[].tagName")"
    for tag in ${tags}; do
        dir="${dest}/${repo#*/}/${tag}"
        # amd64v3 and x86_64_v3 stay out: to apt they are the same package as the plain one
        gh release download "${tag}" --repo "${repo}" --dir "${dir}" --pattern SHA256SUMS \
            --pattern '*_all.deb' --pattern '*_amd64.deb' --pattern '*_arm64.deb' \
            --pattern '*.noarch.rpm' --pattern '*.x86_64.rpm' --pattern '*.aarch64.rpm'
        # GitHub publishes "~" as ".", and SHA256SUMS may have the name before that
        (cd "${dir}" && sed 's/~/./g' SHA256SUMS | sha256sum --check --quiet --strict --ignore-missing)
        echo "${repo} ${tag}: $(find "${dir}" -name '*.deb' -o -name '*.rpm' | wc -l) packages"
    done
done < <(grep -v '^#' "${here}/repositories.list")
