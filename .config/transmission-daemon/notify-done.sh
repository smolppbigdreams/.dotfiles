#!/bin/sh
set -euo pipefail

export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=/run/user/$(id -u)/bus}"

title="Download Complete"
body="${TR_TORRENT_NAME:-Unknown torrent}"

if command -v notify-send >/dev/null 2>&1; then
	notify-send --app-name="Transmission" --icon="transmission" -- "$title" "$body"
fi
