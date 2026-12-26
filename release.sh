#!/usr/bin/env bash
# Publishes a new version of the projects that have changed since their last release.
#
#   release.sh [--minor] [REPOSITORY...]      (default: the ones of repositories.list)
#
# The last number goes up by one (v0.11 -> v0.11.1 -> v0.11.2), or the middle one with
# --minor (v0.11.2 -> v0.12). It shows the versions and asks before it runs the workflow
# of each project, which tests and publishes them. Needs gh, logged in.
#
# A new distribution needs none of this: retrostation adds its packages to the release it
# has, and retrobox-mangohud (whose versions are its own) makes a new one.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
minor=0
[[ "${1:-}" != --minor ]] || { minor=1; shift; }
[[ "${1:-}" != -* ]] || { sed -n '2,/^set/p' "${BASH_SOURCE[0]}" | sed '$d; s/^# \{0,1\}//'; exit 2; }
if (($# > 0)); then
    repos=("${@/#/RetroboxProject/}")
else
    mapfile -t repos < <(grep -v '^#' "${here}/repositories.list")
fi

declare -A versions=()
for repo in "${repos[@]}"; do
    last="$(gh release view --repo "${repo}" --json tagName --jq .tagName)"
    [[ "${last}" =~ ^v([0-9]+)\.([0-9]+)(\.([0-9]+))?$ ]] || { echo "${repo}: ${last}, it has its own versions"; continue; }
    if ((minor)); then
        next="v${BASH_REMATCH[1]}.$((BASH_REMATCH[2] + 1))"
    else
        next="v${BASH_REMATCH[1]}.${BASH_REMATCH[2]}.$((${BASH_REMATCH[4]:-0} + 1))"
    fi
    # the commits of the default branch and of the tag
    commits="$(git ls-remote "https://github.com/${repo}" HEAD "refs/tags/${last}" "refs/tags/${last}^{}")"
    if [[ "$(head -n1 <<< "${commits}" | cut -f1)" == "$(tail -n1 <<< "${commits}" | cut -f1)" ]]; then
        echo "${repo}: ${last}, nothing new"
    else
        echo "${repo}: ${last} -> ${next}"
        versions["${repo}"]="${next}"
    fi
done
((${#versions[@]} > 0)) || exit 0

read -r -p "Publish them? [y/N] " answer
[[ "${answer}" == [yY] ]] || exit 0
for repo in "${!versions[@]}"; do
    gh workflow run build.yml --repo "${repo}" -f version="${versions[${repo}]}"
done
echo "They are in the repositories the next day, or when this has run: gh workflow run publish.yml --repo RetroboxProject/apt"
