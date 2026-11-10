#!/usr/bin/env bash
# Rex session switcher popup (prefix + f). Usage: rex-session-switcher.sh <current_session_id>
# Lists sessions in `rex ls` order, skipping the current one.
current="$1"
self="$0"

list() {
  rex ls --json | jq -r --arg cur "$current" '.sessions[] | select(.session_id != $cur) | [.session_id, .label] | @tsv'
}

if [ "$2" = "--list" ]; then list; exit; fi

choice=$(list | fzf --no-multi --delimiter=$'\t' --with-nth=2 --reverse --no-sort \
  --prompt='session> ' --header='ctrl-x: kill session' \
  --bind "ctrl-x:execute-silent(rex kill {1})+reload('$self' '$current' --list)") || exit 0
id="${choice%%	*}"
[ -n "$id" ] || exit 0
rex do session.select --args "{\"session_id\":\"$id\"}"
