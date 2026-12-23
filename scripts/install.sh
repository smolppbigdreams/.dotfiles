#!/usr/bin/env bash
set -euo pipefail
shopt -s extglob

if [ "$EUID" -eq 0 ]; then
	echo "❌ Error: Elevated privileges detected. Exiting..."
	exit 1
fi

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

ENV_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/environment.d"
ENV_FILE="$ENV_DIR/20-generated-vars.conf"

if [[ -f "$ENV_FILE" ]]; then
	set -a
	# shellcheck disable=SC1090
	source "$ENV_FILE"
	set +a
fi

if [ "${INSTALL_COMPLETE:-}" = "1" ]; then
	exit 0
fi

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

run_desktop_step() {
	local rc=0
	"$SCRIPT_DIR/desktop.sh" || rc=$?
	if [ "$rc" -eq 75 ]; then
		exit 0
	fi
	return "$rc"
}

# ==========================================
# Platform Selection
# ==========================================

case "${PLATFORM:-}" in
server | laptop | desktop) ;;
*)
	while true; do
		read -r -p "Target platform (server, laptop, desktop): " PLATFORM
		case "$PLATFORM" in
		server | laptop | desktop) break ;;
		*) echo "Invalid choice '$PLATFORM'. Please enter 'server', 'laptop', or 'desktop'." >&2 ;;
		esac
	done
	;;
esac

set_env_var "PLATFORM" "$PLATFORM"

# ==========================================
# Execution
# ==========================================

if [ ! "${BASE_INSTALLED:-}" = "1" ]; then
	"$SCRIPT_DIR/base.sh"
fi

if [ "${PLATFORM:-}" = "desktop" ] && [ ! "${DESKTOP_INSTALLED:-}" = "1" ]; then
	run_desktop_step
fi

if [ "${PLATFORM:-}" = "desktop" ] && [ ! "${DESKTOP_VERIFIED:-}" = "1" ]; then
	run_desktop_step
fi

case "${PLATFORM:-}" in
laptop | desktop)
	if [ ! "${GUI_INSTALLED:-}" = "1" ]; then
		"$SCRIPT_DIR/gui.sh"
		exit 0
	fi
	;;
esac

if [ "${PLATFORM:-}" = "server" ] && [ ! "${HEADLESS_INSTALLED:-}" = "1" ]; then
	"$SCRIPT_DIR/headless.sh"
	exit 0
fi

# ==========================================
# Bootstrap
# ==========================================

if [ ! "${BOOTSTRAP_COMPLETED:-}" = "1" ]; then
	sudo -v
	mise bootstrap
	set_env_var "BOOTSTRAP_COMPLETED" "1"
fi

# ==========================================
# Completion
# ==========================================

set_env_var "INSTALL_COMPLETE" "1"

sudo systemctl reboot
