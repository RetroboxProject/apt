# Retrobox apt repository

The releases of the Retrobox packages, as a signed apt repository on GitHub
Pages. For Debian (the two latest stable releases, and testing) and Ubuntu (the
two latest LTS), on amd64 and arm64.

## Use it

```bash
sudo curl -fsSLo /etc/apt/keyrings/retrobox.asc https://retroboxproject.github.io/apt/retrobox.asc
. /etc/os-release
sudo tee /etc/apt/sources.list.d/retrobox.sources << EOF
Types: deb
URIs: https://retroboxproject.github.io/apt
Suites: ${UBUNTU_CODENAME:-${VERSION_CODENAME}}
Components: main
Signed-By: /etc/apt/keyrings/retrobox.asc
EOF
sudo apt update
sudo apt install retrostation
```

## How it works

`.github/workflows/publish.yml` makes the whole repository again on every run:
by hand, once a day, and on every push here.

1. `fetch-releases.sh` downloads the last three releases of each repository of
   `repositories.list`. Pre-releases are left out.
2. `build-repo.sh` sorts the packages into suites, makes the indexes and signs them.
3. `tests/install.sh` installs everything in a clean container of each distribution.
4. Only when all of them install, it is deployed. Otherwise what was published stays.

## New versions of Debian and Ubuntu

No distribution is written in this repository. The end of the version of a
package says which one it was built for (`0.3-1deb13`, `0.3-1ubuntu24.04`), and
each one found gets its suite. Packages without it (retrobox-core, the overlay
and the greeter) go to all the suites.

So a distribution is added and retired by the release of the packages that are
built for each one:

- **A new one is out:** publish a new version of retrostation, even with no other
  change, and run the `build` workflow of retrobox-mangohud. Their matrices find
  the distribution by themselves, and its suite appears here.
- **Testing becomes stable:** the same. Its suite already exists with the same name.
- **An old one is retired:** nothing to do. The matrix stops building for it, and
  its suite keeps the last packages until three more releases have been made.

On the computer of the user, the suite of `retrobox.sources` is changed together
with the ones of the system.
