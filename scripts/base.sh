#!/usr/bin/env bash
set -euo pipefail
shopt -s extglob

if [ "$EUID" -eq 0 ]; then
	echo "❌ Error: Elevated privileges detected. Exiting..."
	exit 1
fi

ENV_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/environment.d"
ENV_FILE="$ENV_DIR/20-generated-vars.conf"

# ==========================================
# Helpers
# ==========================================

set_env_var() {
	local key="$1"
	local val="$2"
	mkdir -p "$ENV_DIR"

	if [[ ! -f "$ENV_FILE" ]]; then
		printf '# AUTO-GENERATED | DO NOT TOUCH\n\n' >"$ENV_FILE"
	fi

	if grep -qE "^${key}=" "$ENV_FILE"; then
		sed -i "s|^${key}=.*|${key}=${val}|" "$ENV_FILE"
	else
		printf '%s=%s\n' "$key" "$val" >>"$ENV_FILE"
	fi
}

set_snapper_var() {
	local file="$1"
	local key="$2"
	local val="$3"
	if grep -qE "^${key}=" "$file"; then
		sudo sed -i "s|^${key}=.*|${key}=\"${val}\"|" "$file"
	else
		printf '%s="%s"\n' "$key" "$val" | sudo tee -a "$file" >/dev/null
	fi
}

sudo -v

# ==========================================
# Repositories
# ==========================================

sudo dnf install -y \
	"https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm" \
	"https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm"

sudo dnf install -y --nogpgcheck --repofrompath 'terra,https://repos.fyralabs.com/terra$releasever' terra-release

sudo dnf copr enable -y jdxcode/mise
sudo dnf copr enable -y che/nerd-fonts
sudo dnf config-manager addrepo --from-repofile=https://pkgs.tailscale.com/stable/fedora/tailscale.repo

# ==========================================
# Installation
# ==========================================

sudo dnf install -y dnf5-plugins
sudo dnf config-manager setopt max_parallel_downloads=10 fedora-cisco-openh264.enabled=1
sudo dnf upgrade --refresh

sudo dnf install -y bluez bluez-obexd nss-mdns openssh-clients firewalld wireless-regdb tailscale \
	linux-firmware fwupd upower tuned-ppd smartmontools dmidecode pciutils usbutils \
	polkit gnome-keyring gnome-keyring-pam libsecret \
	udisks2 fuse fuse-libs unzip unrar 7zip xz dosfstools exfatprogs ntfs-3g gvfs gvfs-mtp \
	gcc gcc-c++ clang cmake make pkg-config openssl-devel git curl jq wget mise rsync fish \
	foot-terminfo stow ImageMagick micro moor zstd snapper libdnf5-plugin-actions qemu-kvm libvirt virt-install

if rpm -q ffmpeg-free >/dev/null 2>&1; then
	sudo dnf swap ffmpeg-free ffmpeg --allowerasing
fi
sudo dnf group upgrade multimedia --setopt="install_weak_deps=False" --exclude=PackageKit-gstreamer-plugin
sudo dnf group upgrade sound-and-video

# ==========================================
# Configuration
# ==========================================

(cd ~/dotfiles && stow -t ~ !(scripts)/)

mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}" \
	"${XDG_CONFIG_HOME:-$HOME/.config}" \
	"${XDG_DATA_HOME:-$HOME/.local/share}" \
	"${XDG_STATE_HOME:-$HOME/.local/state}"

sudo systemctl enable --now tailscaled
sudo firewall-cmd --permanent --zone=trusted --add-interface=tailscale0 || true
sudo firewall-cmd --reload || true

mkdir -p ~/.config/secrets
if [ ! -f ~/.config/secrets/age.txt ]; then
	mise install -y
	mise exec -- age-keygen -o ~/.config/secrets/age.txt
fi

if [ ! -f /etc/snapper/configs/root ]; then
	sudo snapper -c root create-config /
fi

if [ -d /.snapshots ]; then
	sudo restorecon -Rv /.snapshots >/dev/null
fi

snapper_cfg="/etc/snapper/configs/root"
set_snapper_var "$snapper_cfg" "TIMELINE_CREATE" "yes"
set_snapper_var "$snapper_cfg" "TIMELINE_CLEANUP" "yes"
set_snapper_var "$snapper_cfg" "TIMELINE_MIN_AGE" "1800"
set_snapper_var "$snapper_cfg" "TIMELINE_LIMIT_HOURLY" "5"
set_snapper_var "$snapper_cfg" "TIMELINE_LIMIT_DAILY" "7"
set_snapper_var "$snapper_cfg" "TIMELINE_LIMIT_WEEKLY" "4"
set_snapper_var "$snapper_cfg" "TIMELINE_LIMIT_MONTHLY" "2"
set_snapper_var "$snapper_cfg" "TIMELINE_LIMIT_YEARLY" "0"

sudo mkdir -p /etc/dnf/libdnf5-plugins/actions.d
sudo tee /etc/dnf/libdnf5-plugins/actions.d/snapper.actions >/dev/null <<'EOF'
pre_transaction::::/usr/bin/snapper -c root create -t pre -p --description "dnf5 pre"
post_transaction::::/usr/bin/snapper -c root create -t post -p --description "dnf5 post"
EOF

sudo systemctl enable --now snapper-timeline.timer snapper-cleanup.timer

# ==========================================
# Completion
# ==========================================

set_env_var "BASE_INSTALLED" "1"

sudo systemctl reboot
