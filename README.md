# Retrobox's package repositories

The packages of [Retrobox](https://github.com/RetroboxProject/retrobox-core) for apt and dnf, so that they are installed and
updated as the rest of the system. They are published in GitHub Pages, and signed. For Debian 13 or later, the two latest Ubuntu
LTS and the two latest Fedora, for PC and ARM (64 bits).

Retrobox's installer adds them by itself:

```bash
curl -fsSL https://retroboxproject.github.io/install.sh | bash
```

By hand:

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

The versions in development (**pre-releases**, the build of every change) are in another repository, which goes in a file of its
own:

```bash
sed 's|/apt/releases|/apt/prereleases|' /etc/apt/sources.list.d/retrobox.sources |
    sudo tee /etc/apt/sources.list.d/retrobox-prereleases.sources
sudo apt update
sudo apt upgrade
```

Delete it to go back: what is installed stays until the next release, which is
newer than all the pre-releases before it.

## Fedora

Enable first [RPM Fusion](https://rpmfusion.org/Configuration) (free), which has the library of VLC that Retrobox uses.

```bash
sudo curl -fsSLo /etc/yum.repos.d/retrobox.repo https://retroboxproject.github.io/apt/retrobox.repo
sudo dnf install retrostation
```

The pre-releases are in `retrobox-prereleases.repo`, at the same address.

## What is in them

The packages of `retrobox-core`, `retrostation`, `retrobox-overlay`, `retrobox-mangohud`, `retrobox-console-settings` and
`retrobox-greeter`, with their last three releases. And the ones of [nx-debian](https://github.com/manu-romero-411/nx-debian)
(`nxd-*`), which are only for a Nintendo Switch.

[How the repositories are made](docs/maintaining.md), and how Retrobox is released.
