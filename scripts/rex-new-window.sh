#!/usr/bin/env bash
# Open a new Rex app window on a default session instead of a fresh auto-named one.
# Usage: rex-new-window.sh [SESSION_LABEL]   (default: main; created if missing)
# Rex has no "new window into session X" option, so rex-new-window.lua asks the
# app for a new window, switches it to the default session and destroys the
# session Rex just made. It reacts to the session_created event, to keep the
# flash of the throwaway session short.
#
# TODO: Watch the Rex feature request "Session ID arg for client.window.new"
# (https://discord.com/channels/1546797889009881158/1565081862441930782, open
# as of 2026-11-10). Once client.window.new accepts a session_id, replace all of
# this with one call and delete rex-new-window.lua. That also removes the flicker:
#   rex do -C "$client" client.window.new --args "{\"session_id\":\"$target\"}"
set -euo pipefail
export PATH="$HOME/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS:/opt/homebrew/bin:$PATH"

default="${1:-main}"

target=$(rex ls --json | jq -r --arg l "$default" '.sessions[] | select(.label == $l) | .session_id' | head -1)
[ -n "$target" ] || target=$(rex new "$default" --json | jq -r '.session_id')
# The newest app client whose process is alive: after an app restart the old
# client can linger in the list for a while.
client=""
while read -r id pid; do
  kill -0 "$pid" 2>/dev/null && { client="$id"; break; }
done < <(rex client ls --json | jq -r '[.clients[] | select(.info.kind == "app")] | sort_by(.connected_at) | reverse[] | "\(.client_id) \(.principal.pid)"')
[ -n "$client" ] || { echo "no running Rex app client" >&2; exit 1; }

REX_DEFAULT_SESSION="$target" REX_APP_CLIENT="$client" exec rex do -C "$client" --all --for 5s "$(dirname "$0")/rex-new-window.lua"
