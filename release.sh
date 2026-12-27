#!/usr/bin/env bash
# The releases of all of Retrobox at once, and its packages for this computer.
#
#   release.sh minor               the next x.Y of every project (v0.11.2 -> v0.12)
#   release.sh major               the next stable one, X.0 (v0.12 -> v1.0)
#   release.sh refresh             no new versions: the last releases get the packages
#                                  of the distributions that came out after them
#   release.sh publish             only the repositories of apt and dnf, with the releases
#                                  and the pre-releases that there are now
#   release.sh local [PROJECT...]  the packages of the checkouts of SRC, as they are, for
#                                  this Debian, Ubuntu or Fedora (default: all of them;
#                                  retrostation has ScreenScraper if the variable
#                                  SCREENSCRAPER_DEV_LOGIN is set)
#
# What is released is what is pushed. It shows the versions and asks; then it runs the
# workflow of each project, waits for all of them and publishes the repositories of apt and
# dnf, which tries install.sh with them. If one fails, repeat it (gh run rerun --failed) and
# go on with `release.sh publish`.
# Needs gh, logged in.
set -euo pipefail

# Where the checkouts are, each one with the name of its repository
SRC="${RETROBOX_SRC:-/var/penguin/proyectos/retrobox}"

ORG=RetroboxProject
PROJECTS=(retrobox-core retrobox-overlay retrostation retrobox-console-settings retrobox-greeter)
# MangoHud's versions are its own, and its workflow only publishes when something has changed
MANGOHUD=retrobox-mangohud

usage() { sed -n '2,/^set/p' "${BASH_SOURCE[0]}" | sed '$d; s/^# \{0,1\}//'; }
log() { printf '==> %s\n' "$*"; }
die() { printf 'release: %s\n' "$*" >&2; exit 1; }

# --- on GitHub ----------------------------------------------------------------
declare -A RUNS=()

# run REPOSITORY WORKFLOW [-f NAME=VALUE...]: starts a workflow and keeps its number.
run() {
    local since id=""
    since="$(date -u -d '-5 seconds' +%FT%TZ)"
    gh workflow run "$2" --repo "${ORG}/$1" "${@:3}"
    while [[ -z "${id}" ]]; do
        sleep 3
        id="$(gh run list --repo "${ORG}/$1" --workflow "$2" --event workflow_dispatch \
            --created ">=${since}" --limit 1 --json databaseId --jq '.[0].databaseId // empty')"
    done
    RUNS["$1"]="${id}"
    log "$1: https://github.com/${ORG}/$1/actions/runs/${id}"
}

# wait_runs: waits for the ones started; stops if one of them has failed.
wait_runs() {
    local repo failed=()
    for repo in "${!RUNS[@]}"; do
        if gh run watch "${RUNS[${repo}]}" --repo "${ORG}/${repo}" --interval 30 --exit-status > /dev/null; then
            log "${repo}: done"
        else
            failed+=("gh run rerun ${RUNS[${repo}]} --repo ${ORG}/${repo} --failed")
        fi
    done
    RUNS=()
    ((${#failed[@]} == 0)) || die "$(printf '%s\n' "these have failed; repeat them, and then: release.sh publish" "${failed[@]}")"
}

# next_version MODE VERSION: the one that follows (refresh: the same).
next_version() {
    [[ "$2" =~ ^v([0-9]+)\.([0-9]+)(\.[0-9]+)?$ ]] || die "not a version: $2"
    case "$1" in
        minor) echo "v${BASH_REMATCH[1]}.$((BASH_REMATCH[2] + 1))" ;;
        major) echo "v$((BASH_REMATCH[1] + 1)).0" ;;
        refresh) echo "$2" ;;
    esac
}

release() {
    local mode="$1" repo last answer
    local -A versions=()
    for repo in "${PROJECTS[@]}"; do
        last="$(gh release view --repo "${ORG}/${repo}" --json tagName --jq .tagName)"
        versions["${repo}"]="$(next_version "${mode}" "${last}")"
        printf '%-28s %s -> %s\n' "${repo}" "${last}" "${versions[${repo}]}"
        if [[ -n "$(git -C "${SRC}/${repo}" log --oneline '@{upstream}..' 2> /dev/null)" ]]; then
            printf '%-28s has commits that are not pushed\n' ''
        fi
    done
    printf '%-28s if something has changed\n' "${MANGOHUD}"
    read -r -p "Go on? [y/N] " answer
    [[ "${answer}" == [yY] ]] || exit 0

    # only retrostation and MangoHud have packages for each distribution
    [[ "${mode}" != refresh ]] || PROJECTS=(retrostation)
    for repo in "${PROJECTS[@]}"; do
        run "${repo}" build.yml -f version="${versions[${repo}]}"
    done
    run "${MANGOHUD}" build.yml
    log "Waiting for them (Ctrl+C leaves them running)"
    wait_runs

    publish
}

publish() {
    run apt publish.yml
    wait_runs
}

# --- on this computer -----------------------------------------------------------
# build PROJECT KIND OUTDIR: its .deb or .rpm, above its last release.
build() {
    local repo="$1" kind="$2" out="$3" version revision work
    cd "${SRC}/${repo}"
    git fetch --quiet --tags --force
    case "${repo}" in
        "${MANGOHUD}")
            # the number of its last release: what is built is newer by its date
            revision="$(gh release view --repo "${ORG}/${repo}" --json assets --jq '.assets[].name' |
                sed -nE 's/^retrobox-mangohud_[0-9.]+-([0-9]+)\..*/\1/p' | head -n1)"
            work="$(mktemp -d)"
            sudo scripts/install-build-deps.sh
            scripts/fetch.sh "${work}"
            scripts/build.sh "${work}"
            PKG_REVISION="${revision:-1}" scripts/build-"${kind}".sh "${work}" "${out}"
            rm -rf "${work}"
            return
            ;;
        retrobox-console-settings | retrobox-greeter)
            [[ "${kind}" == deb ]] || { log "${repo} only has .deb packages"; return; }
            ;;
    esac
    version="$(.github/scripts/continuous-version.sh)"
    case "${repo}" in
        retrobox-core) packaging/"${kind}"/build-"${kind}".sh --version "${version}" --outdir "${out}" ;;
        retrobox-overlay) scripts/package.sh --version "${version}" --outdir "${out}" "${kind}" ;;
        retrobox-console-settings) packaging/build-deb.sh "${version}" "${out}" ;;
        retrobox-greeter)
            cargo build --release --locked
            packaging/deb/build-deb.sh --version "${version}" --out "${out}"
            ;;
        retrostation)
            sudo packaging/install-build-deps.sh
            PKG_VERSION="${version}" packaging/build.sh
            PKG_VERSION="${version}" packaging/build-"${kind}".sh . "${out}"
            ;;
        *) die "unknown project: ${repo}" ;;
    esac
}

local_packages() {
    local kind out repo file name answer
    local -a repos=("$@") installed=()
    ((${#repos[@]} > 0)) || repos=("${PROJECTS[@]}" "${MANGOHUD}")
    if command -v apt-get > /dev/null; then kind=deb
    elif command -v dnf > /dev/null; then kind=rpm
    else die "this is not a Debian, an Ubuntu nor a Fedora"; fi
    for repo in "${repos[@]}"; do
        [[ -d "${SRC}/${repo}" ]] || die "${SRC}/${repo} does not exist (SRC, at the top of this script)"
    done

    out="$(mktemp -d "${TMPDIR:-/tmp}/retrobox-packages.XXXXXX")"
    chmod 755 "${out}"
    for repo in "${repos[@]}"; do
        log "${repo}"
        (build "${repo}" "${kind}" "${out}")
    done

    # the sessions, for example, are only for the computers that have them
    for file in "${out}"/*."${kind}"; do
        if [[ "${kind}" == deb ]]; then
            name="$(dpkg-deb -f "${file}" Package)"
            dpkg-query -W -f '${db:Status-Status}\n' "${name}" 2> /dev/null | grep -qx installed || continue
        else
            name="$(rpm -qp --qf '%{NAME}' "${file}")"
            rpm --quiet -q "${name}" || continue
        fi
        installed+=("${file}")
    done
    log "The packages are in ${out}"
    ((${#installed[@]} > 0)) || return 0
    echo "This computer has these:"
    printf '  %s\n' "${installed[@]##*/}"
    read -r -p "Update them? [y/N] " answer
    [[ "${answer}" == [yY] ]] || return 0
    if [[ "${kind}" == deb ]]; then sudo apt-get install "${installed[@]}"; else sudo dnf install "${installed[@]}"; fi
}

mode="${1:-}"
(($# == 0)) || shift
case "${mode}" in
    minor | major | refresh)
        [[ $# -eq 0 ]] || { usage >&2; exit 2; }
        release "${mode}"
        ;;
    publish) publish ;;
    local) local_packages "$@" ;;
    -h | --help) usage ;;
    *) usage >&2; exit 2 ;;
esac
