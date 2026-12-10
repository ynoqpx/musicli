#!/bin/zsh
# The player window's background job: keeps the status (lines 2–3 of the header) up to date.
#   ticker.sh <window pid> <window state dir>
# It stays connected to mpv and subscribes to its properties (observe_property), so a pause, a new track or a
# volume change shows at once, and nothing is polled: while playing it asks mpv for the position once a
# second, when paused or stopped it only wakes every 2 s to see whether the window is still there. Nothing
# is started per tick (fzf gets the header over its socket from zsh itself, one jq runs as a coprocess for
# the whole life of the window), so an open window costs next to no CPU — on battery that matters.
# Also: when mpv moves on to the next track by itself the cursor follows it once; when the favorites file
# changes (the artist arrived after ♥) the favorites tab is redrawn.
: ${MUSICLI_ROOT:=${0:A:h:h}}; . "$MUSICLI_ROOT/lib/env.zsh"; . "$MUSICLI_ROOT/lib/ui.zsh"
owner="$1"; U="$2"
zmodload zsh/datetime; zmodload -F zsh/stat b:zstat
favf="${MUSICLI_FAV:-$MUSICLI_HOME/favorites.txt}"
OBS=(pause idle-active media-title playlist-pos-1 playlist-count volume loop-file duration path paused-for-cache)

# mpv line → “event␟name␟value␟request_id” (␟ = \x1f: a tab is whitespace to read, empty fields would merge);
# booleans come as true/false, line breaks in titles as spaces
coproc jq --unbuffered -r '[(.event // ""), (.name // ""),
  (.data | if . == null then "" elif type == "string" then . elif type == "number" then tostring else tojson end),
  (.request_id // 0 | tostring)] | map(gsub("[\n\r\t\u001f]"; " ")) | join("\u001f")' 2>/dev/null
typeset -A P; mfd="" last_hdr="" last_st="" last_bw="" last_id="" follow=0 posted=0 askpos=1 lang=$MUSICLI_UI_LANG
typeset -F next=0; integer t
fmtime() { local -a t; zstat -A t +mtime -- "$favf" 2>/dev/null && REPLY=$t[1] || REPLY=""; }
fmtime; favm=$REPLY

connect() {
  [[ -S $MUSICLI_SOCK ]] && zsocket "$MUSICLI_SOCK" 2>/dev/null || return 1
  mfd=$REPLY; askpos=1; local i=0 p
  for p in $OBS; do (( i++ )); print -r -u $mfd -- "{\"command\":[\"observe_property\",$i,\"$p\"]}"; done
}
disconnect() { [[ -n $mfd ]] && exec {mfd}>&-; mfd=""; P=(); }

fmt() { # seconds → REPLY “mm:ss” or “h:mm:ss”
  [[ -z $1 ]] && { REPLY="--:--"; return; }
  local -i t=${1%.*}
  if (( t >= 3600 )); then printf -v REPLY '%d:%02d:%02d' $((t/3600)) $((t%3600/60)) $((t%60))
  else printf -v REPLY '%02d:%02d' $((t/60)) $((t%60)); fi
}
render() { # P → $U/status (two lines) → header to fzf, only when it changed
  local title icon line2 vtxt times cols=0 barw p d filled bar
  [[ -r $U/cols ]] && read -r cols < "$U/cols"; (( cols > 20 )) || cols=80
  readfile "$MUSICLI_NOW"; title=$REPLY; [[ -z $title ]] && title=$M[nothing]
  if [[ -z $mfd ]]; then
    line2="$I_STOP  $title"$'\n'"$M[player_off]"
  else
    [[ $P[idle-active] != true && -n $P[media-title] ]] && title=$P[media-title]   # follows mpv to the next track
    (( ${P[playlist-count]:-0} > 1 )) && [[ $P[idle-active] != true ]] && title+="  ($P[playlist-pos-1]/$P[playlist-count])"
    if [[ $P[idle-active] == true ]]; then icon=$I_STOP; elif [[ $P[pause] == true ]]; then icon=$I_PAUSE; else icon=$I_PLAY; fi
    vtxt="$I_VOL ${P[volume]%.*}%"; [[ $P[loop-file] == inf ]] && vtxt="$I_REP  $vtxt"
    if [[ $P[idle-active] == true ]]; then line2="$M[stopped]"
    elif [[ -z $P[duration] && -z $P[time-pos] || $P[paused-for-cache] == true ]]; then line2="$I_WAIT $M[loading]   $vtxt"
    elif [[ -z $P[duration] ]]; then fmt $P[time-pos]; line2="$I_LIVE  $REPLY   $vtxt"       # live stream
    else
      fmt $P[time-pos]; times=$REPLY; fmt $P[duration]; times+=" / $REPLY"
      barw=$(( cols - ${#times} - ${#vtxt} - 8 )); (( barw < 10 )) && barw=10
      p=${P[time-pos]%.*}; p=${p:-0}; d=${P[duration]%.*}; (( d > 0 )) || d=1
      filled=$(( p * barw / d )); (( filled >= barw )) && filled=$((barw-1))
      bar=${(pl:$filled::━:)}●${(pl:$((barw-filled-1))::─:)}
      line2="$bar  $times   $vtxt"
      [[ $barw != $last_bw ]] && { last_bw=$barw; print -r -- $barw > "$U/barw"; }   # a click on the bar seeks there
    fi
    line2="$icon  $title"$'\n'"$line2"
  fi
  [[ $line2 != $last_st ]] && { last_st=$line2; print -r -- "$line2" > "$U/status"; }
  header_text
  [[ $REPLY == $last_hdr ]] && { posted=1; return; }
  if fzf_post "change-header:$REPLY"; then last_hdr=$REPLY posted=1; else posted=0; fi   # fzf not up yet: retry soon
}

follow_track() { # put the cursor on the playing track once, when it changes (in what fzf shows right now)
  local id="" n
  [[ $P[path] =~ '([A-Za-z0-9_-]{11})(\.[a-z0-9]+)?$' ]] && id=$match[1]
  [[ -z $id ]] && return
  [[ $id != $last_id ]] && { last_id=$id; follow=3; }
  (( follow > 0 )) || return; (( follow-- ))              # a few tries: the list may still be loading
  n=$(curl -s --max-time 1 --unix-socket "$U/fzf.sock" "http://localhost?limit=100000" 2>/dev/null \
      | jq -r --arg id " ::: $id" '[.matches[].text | endswith($id)] | index(true) // empty' 2>/dev/null)
  [[ -n $n ]] && fzf_post "pos($(( n + 1 )))" && follow=0
}

handle() { # one line from mpv
  local ev name val rid
  print -r -p -- "$1"; IFS=$'\x1f' read -t 2 -r -p ev name val rid || return
  if [[ $ev == property-change ]]; then
    P[$name]=$val
    [[ $name == path ]] && { P[time-pos]=""; follow_track; }
    [[ $name == (pause|idle-active|path) ]] && askpos=1  # the position right away, paused too
  elif [[ $rid == 900 ]]; then P[time-pos]=$val
  elif [[ $ev == (seek|playback-restart) ]]; then askpos=1
  fi
}

while kill -0 "$owner" 2>/dev/null && [[ -d $U ]]; do
  [[ -z $mfd ]] && ! connect && { render; zselect -t $(( posted ? 200 : 20 )); continue; }
  playing=0; [[ $P[idle-active] != true && $P[pause] != true && -n $P[pause] ]] && playing=1
  if (( playing )); then (( t = (next - EPOCHREALTIME) * 100 )); (( t < 0 )) && t=0; else t=200; fi
  (( posted || t < 20 )) || t=20
  if zselect -t $t -r $mfd; then
    if IFS= read -r -u $mfd line; then handle "$line"
      while zselect -t 0 -r $mfd && IFS= read -r -u $mfd line; do handle "$line"; done   # the rest of a burst
    else disconnect; fi                                   # mpv quit
  fi
  if [[ -n $mfd ]] && (( askpos || playing && EPOCHREALTIME >= next )); then
    print -r -u $mfd -- '{"command":["get_property","time-pos"],"request_id":900}' || disconnect
    next=$(( EPOCHREALTIME + 1 )); askpos=0
  fi
  (( follow > 0 )) && follow_track
  [[ -r $U/lang ]] && read -r l < "$U/lang" && [[ $l != $lang ]] && { lang=$l; lang_load $l; }    # Alt+L / Ctrl-T
  fmtime; if [[ $REPLY != $favm ]]; then favm=$REPLY
    readfile "$U/spec"; [[ $REPLY == FAV ]] && fzf_post "reload-sync:${(qq)MUSICLI_ROOT}/bin/musicli list-now"
  fi
  render
done
