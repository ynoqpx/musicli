#!/bin/zsh
# Строка состояния над списком (fzf перерисовывает её раз в секунду). Один снимок из mpv.
: ${MUSICLI_ROOT:=${0:A:h:h}}; . "$MUSICLI_ROOT/lib/env.zsh"
sock="$MUSICLI_SOCK"
title=$(<"$MUSICLI_NOW" 2>/dev/null); [[ -z $title ]] && title="(ничего)"
width=${FZF_PREVIEW_COLUMNS:-60}

zmodload zsh/net/socket 2>/dev/null
if [[ ! -S $sock ]] || ! zsocket "$sock" 2>/dev/null; then
  print -r -- "$I_STOP  $title"; print "плеер не запущен"; exit 0
fi
fd=$REPLY
props=(time-pos duration pause volume idle-active media-title playlist-pos-1 playlist-count loop-file)
for i in {1..$#props}; do print -u $fd "{\"command\":[\"get_property\",\"${props[$i]}\"],\"request_id\":$i}"; done
resp=""; got=0
while (( got < $#props )) && read -t 0.4 -r -u $fd line; do
  [[ $line == *request_id* ]] && { resp+="$line"$'\n'; (( got++ )); }
done
exec {fd}>&-
typeset -A v
while IFS=$'\t' read -r k d; do v[$k]=$d; done < <(print -r -- "$resp" | jq -r 'select(.data != null) | "\(.request_id)\t\(.data)"' 2>/dev/null)
pos=${v[1]} dur=${v[2]} paused=${v[3]} vol=${v[4]} idle=${v[5]} mt=${v[6]} pn=${v[7]} pc=${v[8]} lf=${v[9]}
[[ $idle != true && -n $mt ]] && title="$mt"           # название само меняется при переходе к следующему
(( ${pc:-0} > 1 )) && [[ $idle != true ]] && title="$title  ($pn/$pc)"

fmt() { local t=${1%.*}; [[ -z $t ]] && { print -n -- "--:--"; return; }
        (( t >= 3600 )) && printf '%d:%02d:%02d' $((t/3600)) $((t%3600/60)) $((t%60)) || printf '%02d:%02d' $((t/60)) $((t%60)); }

if [[ $idle == true ]]; then icon=$I_STOP; elif [[ $paused == true ]]; then icon=$I_PAUSE; else icon=$I_PLAY; fi
print -r -- "$icon  $title"
[[ $idle == true ]] && { print "остановлено"; exit 0; }
vtxt="$I_VOL ${vol%.*}%"; [[ $lf == inf ]] && vtxt="$I_REP  $vtxt"
[[ -z $dur && -z $pos ]] && { print -r -- "$I_WAIT загрузка   $vtxt"; exit 0; }
[[ -z $dur ]] && { print -r -- "$I_LIVE  $(fmt $pos)   $vtxt"; exit 0; }   # прямой эфир
times="$(fmt $pos) / $(fmt $dur)"
barw=$(( width - ${#times} - ${#vtxt} - 6 )); (( barw < 10 )) && barw=10
p=${pos%.*}; p=${p:-0}; d=${dur%.*}; (( d > 0 )) || d=1
filled=$(( p * barw / d )); (( filled >= barw )) && filled=$((barw-1))
bar=""; repeat $filled bar+="━"; bar+="●"; repeat $((barw-filled-1)) bar+="─"
print -r -- "$bar  $times   $vtxt"
