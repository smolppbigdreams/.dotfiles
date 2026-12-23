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
# Installation
# ==========================================

sudo dnf install -y virt-install

# ==========================================
# Completion
# ==========================================

set_env_var "HEADLESS_INSTALLED" "1"

sudo systemctl reboot
