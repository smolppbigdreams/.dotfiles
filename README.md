# Installation Guide

This guide walks through setting up a fresh Fedora installation.

It assumes that the user has downloaded the 'Fedora Everything NetInstall' ISO and is now booting into the new build.

dnf --installroot=/mnt/sysimage install -y NetworkManager NetworkManager-wifi wpa_supplicant linux-firmware

## Installation Process

Once the minimal install is completed and you've booted into the terminal, download git (sudo dnf -y git) and download the dotfiles.

After the dotfiles are downloaded, make the scripts executable:

```bash
ufw --force enable
sudo cachyos-rate-mirrors
sudo pacman -S --needed paru base-devel mise croc age

git clone https://github.com/smallppbigdreams/.dotfiles

cd ~/.config
rm -r fish ~/.config/user-dirs.dirs
cd ~

chmod +x ~/dotfiles/scripts/install.sh \
~/dotfiles/scripts/base.sh \
~/dotfiles/scripts/desktop.sh \
~/dotfiles/scripts/gui.sh \
~/dotfiles/scripts/headless.sh \
~/dotfiles/scripts/laptop.sh

echo 'env = ["desktop"]' > ~/.dotfiles/.config/mise/miserc.local.toml

mise bootstrap

umbriel outputs
croc send ~/.config/secrets/age.txt
sudo ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf
plymouth-set-default-theme -R connect

sudo pacman -R croc alacritty
tailscale up --auth-key='$TAILSCALE_DESKTOP_KEY'

reboot

git fetch origin && git pull --ff-only
```

Then initiate the automated installation script by running:

```bash
PLATFORM=(laptop|desktop|server) ~/dotfiles/scripts/install.sh
```

Re-run the same command between reboots until the installation is complete.

---

### Gaming

Refer to [Proton DB](https://www.protondb.com/) to to check Proton compatibility for different games, and to see what tweaks (if any) are needed to make them work.

#### Slow Download Speeds

There have been recent reports of slow download speeds on Steam due to issues with the Steam client and HTTP/2, see the relevant [Steam for Linux issue](https://github.com/ValveSoftware/steam-for-linux/issues/10248) for more information.

If you are experiencing slow download speeds and aren't sure why, you can try disabling HTTP/2 in Steam by adding the following lines to the ~/.steam/steam/steam_dev.cfg file and restarting steam:

```cfg
@nClientDownloadEnableHTTP2PlatformLinux 0
@fDownloadRatelmprovement ToAddAnother Connection 1.0
```
