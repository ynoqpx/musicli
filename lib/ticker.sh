#!/bin/zsh
# Window background job: refreshes the status line every second; when mpv moves on to the next track
# by itself, puts the cursor on it once (after that the cursor is yours until the track changes). When the
# favorites file changes (e.g. the artist arrived after ♥), redraws the favorites tab.
#   ticker.sh <fzf socket> <window pid> <file naming the current list: path | FAV | NONE>
: ${MUSICLI_ROOT:=${0:A:h:h}}; . "$MUSICLI_ROOT/lib/env.zsh"
fsock="$1"; owner="$2"; specf="$3"; last=""
favf="${MUSICLI_FAV:-$MUSICLI_HOME/favorites.txt}"; zmodload -F zsh/stat b:zstat
fmtime() { local -a t; zstat -A t +mtime -- "$favf" 2>/dev/null && print -r -- $t[1]; }
favm=$(fmtime)
fzf_post() { curl -s --max-time 1 --unix-socket "$fsock" -XPOST http://localhost -d "$1" >/dev/null 2>&1; }
while sleep 1; do
  kill -0 "$owner" 2>/dev/null || exit 0                 # the window is gone (closed in any way): exit
  [[ -S $fsock ]] || continue
  fzf_post 'refresh-preview'
  m=$(fmtime)
  if [[ $m != $favm ]]; then
    favm=$m; [[ $(<"$specf" 2>/dev/null) == FAV ]] && fzf_post "reload-sync(${(qq)MUSICLI_ROOT}/bin/musicli list-now)"
  fi
  mpath=$(print -r -- '{"command":["get_property","path"]}' | "$MUSICLI_ROOT/lib/ipc" "$MUSICLI_SOCK" 2>/dev/null | jq -r '.data // empty' 2>/dev/null)
  id=""; [[ $mpath =~ '([A-Za-z0-9_-]{11})(\.[a-z0-9]+)?$' ]] && id=$match[1]
  [[ -z $id || $id == $last ]] && continue
  # look for the track in what fzf shows right now (filter included; in the search tab the query line
  # always holds the search text, so we look at the list itself, not at the query)
  n=$(curl -s --max-time 1 --unix-socket "$fsock" "http://localhost?limit=100000" 2>/dev/null \
      | jq -r --arg id " ::: $id" '[.matches[].text | endswith($id)] | index(true) // empty' 2>/dev/null)
  [[ -n $n ]] || continue                                 # not in the list (loading or filtered out): retry in a second
  fzf_post "pos($(( n + 1 )))" && last=$id
done
