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

sudo -v

# ==========================================
# Repositories
# ==========================================

sudo dnf copr enable lionheartp/Hyprland

sudo rpm --import https://downloads.1password.com/linux/keys/1password.asc
sudo tee /etc/yum.repos.d/1password.repo >/dev/null <<'EOF'
[1password]
name=1Password Stable Channel
baseurl=https://downloads.1password.com/linux/rpm/stable/$basearch
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=https://downloads.1password.com/linux/keys/1password.asc
EOF

# ==========================================
# Installation
# ==========================================

sudo dnf install -y greetd qt6-qtwayland umbriel noctalia luciole noctalia-greeter \
	xdg-desktop-portal xdg-desktop-portal-gtk xdg-user-dirs xdg-utils accountsservice \
	pipewire pipewire-pulseaudio pipewire-alsa pipewire-utils wireplumber alsa-utils alsa-sof-firmware rtkit \
	libheif libheif-freeworld dav1d nerd-fonts dejavu-sans-fonts dejavu-sans-mono-fonts \
	google-noto-sans-fonts google-noto-serif-fonts google-noto-color-emoji-fonts \
	liberation-sans-fonts liberation-serif-fonts liberation-mono-fonts \
	papirus-icon-theme adwaita-icon-theme hicolor-icon-theme slurp hyprpicker gpu-screen-recorder \
	zed-preview telegram-desktop mpv mpv-mpris loupe steam gamemode gamemode.i686 mangohud gamescope \
	sherlock-project uwsm foot gtk3-devel flatpak cava openrgb 1password

# ==========================================
# Configuration
# ==========================================

mkdir -p "$HOME/media" "$HOME/media/documents" "$HOME/media/videos" \
	"$HOME/media/pictures" "$HOME/media/music" "$HOME/downloads" "$HOME/projects" \
	"$HOME/media/games/saves/renpy"

xdg-user-dirs-update

flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo

sudo mkdir -p /etc/greetd /var/lib/noctalia-greeter
sudo tee /etc/greetd/config.toml >/dev/null <<'EOF'
[terminal]
vt = 1

[default_session]
command = "/usr/bin/noctalia-greeter-session -- --session umbriel"
user = "greetd"
EOF

sudo chown -R greetd:greetd /var/lib/noctalia-greeter

if command -v tldr >/dev/null 2>&1; then
	tldr --update >/dev/null 2>&1 || true
fi

if command -v gsettings >/dev/null 2>&1 && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
	gsettings set org.gnome.desktop.interface icon-theme Papirus-Dark || true
fi

sudo systemctl set-default graphical.target
sudo systemctl enable greetd
sudo systemctl enable ludusavi-backup.timer

if [ "${SHELL:-}" != "/usr/bin/fish" ] && command -v fish >/dev/null 2>&1; then
	sudo usermod -s /usr/bin/fish "$USER"
fi

# ==========================================
# Completion
# ==========================================

set_env_var "GUI_INSTALLED" "1"

echo "Setup complete. Rebooting..."
sudo systemctl reboot
