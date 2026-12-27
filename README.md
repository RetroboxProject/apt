# Retrobox's package repositories

**They are not used any more.** Retrobox is installed and updated without them, in any distribution, with
[its installer](https://github.com/RetroboxProject/retrobox-core/blob/main/docs/install.md).

If you installed it from here, remove its packages and the repository, and install it again. Your games and settings stay.

```bash
sudo apt remove retrobox-core retrostation retrobox-overlay retrobox-mangohud    # or: sudo dnf remove
sudo rm -f /etc/apt/sources.list.d/retrobox*.sources /etc/apt/keyrings/retrobox.asc /etc/yum.repos.d/retrobox*.repo
curl -fsSL https://retroboxproject.github.io/install.sh | bash
```
