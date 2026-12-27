# Retrobox package repositories

The Retrobox packages, as signed repositories of apt and dnf on GitHub Pages: the
releases, and the pre-releases (the build of every push). For Debian (13 and
later), Ubuntu (the two latest LTS) and Fedora (the two latest), on
amd64 and arm64. They have the packages of
[nx-debian](https://github.com/manu-romero-411/nx-debian) (`nxd-*`) too, which are only
for a Nintendo Switch.

`curl -fsSL https://retroboxproject.github.io/install.sh | bash` adds them and installs
Retrobox. By hand:

## Debian and Ubuntu

```bash
sudo curl -fsSLo /etc/apt/keyrings/retrobox.asc https://retroboxproject.github.io/apt/releases/retrobox.asc
. /etc/os-release
sudo tee /etc/apt/sources.list.d/retrobox.sources << EOF
Types: deb
URIs: https://retroboxproject.github.io/apt/releases
Suites: ${UBUNTU_CODENAME:-${VERSION_CODENAME}}
Architectures: $(dpkg --print-architecture)
Components: main
Signed-By: /etc/apt/keyrings/retrobox.asc
EOF
sudo apt update
sudo apt install retrostation
```

The pre-releases go in a file of their own, next to that one:

```bash
sed 's|/apt/releases|/apt/prereleases|' /etc/apt/sources.list.d/retrobox.sources |
    sudo tee /etc/apt/sources.list.d/retrobox-prereleases.sources
sudo apt update
sudo apt upgrade
```

Delete it to go back: what is installed stays until the next release, which is
newer than all the pre-releases before it.

## Fedora

libvlc is in [RPM Fusion](https://rpmfusion.org/Configuration) (free), which has to be enabled.

```bash
sudo curl -fsSLo /etc/yum.repos.d/retrobox.repo https://retroboxproject.github.io/apt/retrobox.repo
sudo dnf install retrostation
```

The pre-releases are in `retrobox-prereleases.repo`, at the same address.

## How it works

`.github/workflows/publish.yml` makes all the repositories again on every run: by
hand, once a day, and on every push here.

1. `fetch-releases.sh` downloads the last three releases, and the last
   pre-release, of each repository of `repositories.list`.
2. `build-apt.sh` and `build-dnf.sh` sort the packages by distribution, make the
   indexes and sign them.
3. `tests/install.sh` installs all the releases in a clean container of each
   distribution (but nx-debian's), and then updates them to the pre-releases.
4. Only when the releases install in all of them, everything is deployed.
   Otherwise what was published stays. A pre-release that does not install only warns.
5. Then `install.sh` of retrobox-core is tried with what has been published.

## New versions of the distributions

No distribution is written in this repository. The end of the version of a
package says which one it was built for (`0.3-1deb13`, `0.3-1ubuntu24.04`,
`0.3-1.fc45`), and each one that retrostation is built for gets its place.
Packages without it (all but retrostation and retrobox-mangohud) go to all of them.

So nothing has to be done when one comes out or is retired:

- **A new one is out:** once a month retrostation looks for the distributions that
  its last release has no packages for, and adds them to it, with the same version.
  retrobox-mangohud makes a new release every two months. To have them before, run
  the `build` workflow of both by hand (retrostation's, with the version of its
  last release).
- **An old one is retired:** they stop building for it, and it keeps its last
  packages here until three more releases have been made.

On the computer of the user, the suite of `retrobox.sources` is changed together
with the ones of the system.

## New versions of Retrobox

`release.sh` makes the releases of all of the projects at once, waits for them and
publishes these repositories. It shows the versions and asks before it does anything.

| | |
|---|---|
| `./release.sh minor` | the next x.Y of every project |
| `./release.sh major` | the next stable one, X.0 |
| `./release.sh refresh` | the same versions, for the distributions that came out after them |
| `./release.sh publish` | only these repositories, now |
| `./release.sh local [PROJECT...]` | the packages of the checkouts, for this computer |

The checkouts are in the folder that the top of the script says, with the names of
their repositories.
