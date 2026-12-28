#!/bin/sh
# Removes the torrent from Transmission without deleting downloaded files.
set -euo pipefail

export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=/run/user/$(id -u)/bus}"

title="Stopped Seeding"
body="${TR_TORRENT_NAME:-Unknown torrent}"

transmission-remote 127.0.0.1:9091 -t "$TR_TORRENT_ID" --remove

if command -v notify-send >/dev/null 2>&1; then
	notify-send --app-name="Transmission" --icon="transmission" -- "$title" "$body"
fi
