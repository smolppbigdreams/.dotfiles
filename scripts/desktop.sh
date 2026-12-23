#!/usr/bin/env bash
set -euo pipefail
shopt -s extglob

if [ "$EUID" -eq 0 ]; then
	echo "❌ Error: Elevated privileges detected. Exiting..."
	exit 1
fi

KEY_PATH="/etc/pki/akmods/certs/public_key.der"
KERNEL_VER="$(uname -r)"
ENV_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/environment.d"
ENV_FILE="$ENV_DIR/20-generated-vars.conf"

MOD_DIR="/sys/module/nvidia_drm"
MODESET_FILE="$MOD_DIR/parameters/modeset"
FBDEV_FILE="$MOD_DIR/parameters/fbdev"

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

verify_kms() {
	if [[ ! -d "$MOD_DIR" ]]; then
		echo "❌ ERROR: nvidia_drm module is not loaded ($MOD_DIR not found)." >&2
		return 1
	fi

	if [[ ! -r "$MODESET_FILE" || ! -r "$FBDEV_FILE" ]]; then
		echo "❌ ERROR: Could not read modeset or fbdev parameter files." >&2
		return 1
	fi

	local modeset fbdev
	modeset="$(<"$MODESET_FILE")"
	fbdev="$(<"$FBDEV_FILE")"

	echo "nvidia_drm.modeset : $modeset"
	echo "nvidia_drm.fbdev   : $fbdev"

	if [[ "$modeset" == "Y" && "$fbdev" == "Y" ]]; then
		echo "✅ SUCCESS: DRM KMS (modeset and fbdev) is enabled."
		return 0
	else
		echo "❌ ERROR: Expected both modeset and fbdev to be 'Y'." >&2
		return 1
	fi
}

kmod_installed_for_kernel() {
	local kver="$1"
	grep -qF -- "-${kver}" < <(rpm -qa --qf '%{NAME}\n' 'kmod-nvidia-580xx*' 2>/dev/null)
}

# ==========================================
# Verification
# ==========================================

if kmod_installed_for_kernel "$KERNEL_VER"; then
	if verify_kms; then
		set_env_var "DESKTOP_VERIFIED" "1"
		exit 0
	else
		echo "❌ ERROR: NVIDIA 580xx kmod is installed for kernel $KERNEL_VER, but KMS verification failed." >&2
		exit 1
	fi
fi

# ==========================================
# Setup (Secure Boot / MOK)
# ==========================================

sudo -v

if [ ! -f "$KEY_PATH" ] || ! mokutil --test-key "$KEY_PATH" >/dev/null 2>&1; then
	sudo dnf install -y akmods mokutil
	sudo kmodgenca -a
	echo "Enter a one-time password for MOK enrollment (you will confirm it on reboot):"
	sudo mokutil --import "$KEY_PATH"
	echo "MOK key queued, rebooting now. Enroll the key in MOK Manager, then re-run this script."
	sudo systemctl reboot
	exit 75
fi

# ==========================================
# Installation
# ==========================================

sudo dnf install -y kernel-devel kernel-headers \
	xorg-x11-drv-nvidia-580xx akmod-nvidia-580xx xorg-x11-drv-nvidia-580xx-cuda \
	xorg-x11-drv-nvidia-580xx-libs.i686 vulkan-loader.i686 \
	mesa-dri-drivers vulkan-loader vulkan-tools ddcutil \
	libva-nvidia-driver libva-utils

sudo dnf mark user akmod-nvidia-580xx

# ==========================================
# Configuration
# ==========================================

while pgrep -x akmods >/dev/null 2>&1 || pgrep -f "akmodsbuild" >/dev/null 2>&1; do
	sleep 2
done

sudo akmods --kernels "$KERNEL_VER" --rebuild

if ! kmod_installed_for_kernel "$KERNEL_VER"; then
	echo "❌ ERROR: No kmod-nvidia-580xx package found for kernel $KERNEL_VER after akmods build." >&2
	echo "Check /var/cache/akmods/nvidia-580xx/ for build logs." >&2
	exit 1
fi

modinfo -k "$KERNEL_VER" -F version nvidia >/dev/null

sudo tee /etc/systemd/zram-generator.conf <<'EOF'
[zram0]
zram-size = min(ram, 16384)
compression-algorithm = zstd
EOF

# ==========================================
# Completion
# ==========================================

set_env_var "DESKTOP_INSTALLED" "1"

sudo systemctl reboot
exit 75
