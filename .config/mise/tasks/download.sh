#!/usr/bin/env bash
set -euo pipefail

#MISE description="Queue a magnet link or .torrent in Transmission's watch dir"
#USAGE arg "<target>" help="Magnet link, http(s) .torrent URL, or local .torrent file"
#USAGE flag "-d --dir <dir>" help="Override Transmission watch directory" env="TRANSMISSION_WATCH_DIR"

target="${usage_target:?}"
if [[ -n "${usage_dir:-}" ]]; then
	watch_dir="$usage_dir"
elif [[ -n "${XDG_STATE_HOME:-}" ]]; then
	watch_dir="$XDG_STATE_HOME/transmission/watch"
elif command -v xdg-user-dir >/dev/null 2>&1; then
	watch_dir="$(xdg-user-dir STATE)/transmission/watch"
else
	watch_dir="$HOME/.local/state/transmission/watch"
fi
mkdir -p "$watch_dir"

tmp="$(mktemp "$watch_dir/.incoming.XXXXXX")"
trap '[[ -n "${tmp:-}" ]] && rm -f -- "$tmp"' EXIT

stamp="$(date +%Y%m%d-%H%M%S)"
make_dest() {
	local ext="$1"
	local path="$watch_dir/${stamp}.${ext}"
	local n=1
	while [[ -e "$path" ]]; do
		path="$watch_dir/${stamp}-${n}.${ext}"
		n=$((n + 1))
	done
	printf '%s\n' "$path"
}

case "$target" in
magnet:*)
	printf '%s\n' "$target" >"$tmp"
	dest="$(make_dest magnet)"
	;;
http://* | https://*)
	curl -fsSL --output "$tmp" -- "$target"
	dest="$(make_dest torrent)"
	;;
*)
	if [[ -f "$target" ]]; then
		cp -- "$target" "$tmp"
		dest="$(make_dest torrent)"
	else
		echo "Error: expected a magnet: link, http(s) URL, or existing .torrent file" >&2
		exit 1
	fi
	;;
esac

mv -- "$tmp" "$dest"
tmp=""
printf 'Queued: %s\n' "$dest"
