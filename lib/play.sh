#!/bin/zsh
# Plays the selected track and queues everything after it in the list (then wraps around, 200 at most).
#   play.sh "<list line>" <list file | FAV> [keep]
# keep (the radio): if that track is the one playing, it is not restarted; the queue after it is replaced.
# The queue goes to mpv as one playlist file (one IPC command, not 200): titles show right away from it,
# and downloaded favorites play from disk.
: ${MUSICLI_ROOT:=${0:A:h:h}}; . "$MUSICLI_ROOT/lib/env.zsh"
L="$MUSICLI_ROOT/lib"; C="${MUSICLI_CACHE:-$MUSICLI_HOME/cache}"
strip() { local t="$1"; t=${t#"$I_FAV "}; REPLY="${t#"$I_CACHED "}"; }
isid() { [[ $1 =~ '^[A-Za-z0-9_-]{11}$' ]]; }

strip "$1"; sel=$REPLY; selid="${sel##* ::: }"; list="$2"
isid "$selid" || exit 0
keep=0
if [[ $3 == keep ]]; then
  p=$(print -r -- '{"command":["get_property","path"]}' | "$L/ipc" "$MUSICLI_SOCK" 2>/dev/null | jq -r '.data // empty' 2>/dev/null)
  [[ $p =~ '([A-Za-z0-9_-]{11})(\.[a-z0-9]+)?$' && $match[1] == $selid ]] && keep=1
fi
if [[ $list == FAV ]]; then lines=("${(@f)$("$L/fav.sh" list)}")
elif [[ -s $list ]]; then lines=("${(@f)$(<"$list")}")
else lines=(); fi

# find the selected track; if it is not in the list (still loading), play just that one
start=0; for (( i=1; i<=${#lines}; i++ )); do [[ ${lines[i]##* ::: } == $selid ]] && { start=$i; break; }; done
if (( start )); then queue=("${(@)lines[start,-1]}" "${(@)lines[1,start-1]}"); else queue=("$sel"); fi
(( keep )) && queue=("${(@)queue[2,-1]}")       # the playing track stays where it is

# M3U: “#EXTINF:-1,title” then the file (downloaded) or the YouTube link
m3u="$MUSICLI_RUN/queue.$$.m3u"; out=("#EXTM3U")
for l in "${(@)queue[1,200]}"; do
  strip "$l"; l=$REPLY; id="${l##* ::: }"; isid "$id" || continue
  t="${${l%% ::: *}//[$'\t\r\n']/ }"
  f=( $C/$id.(m4a|webm|opus|mp3|mp4)(N[1]) )
  out+=("#EXTINF:-1,$t" "${f[1]:-https://youtu.be/$id}")
done
print -rl -- $out > "$m3u.tmp" && mv -f "$m3u.tmp" "$MUSICLI_RUN/queue.m3u" || exit 1

if (( keep )); then   # playlist-clear drops every entry but the playing one, the new queue goes after it
  cmds=$(jq -cn --arg f "$MUSICLI_RUN/queue.m3u" '{command:["playlist-clear"]}, {command:["loadlist",$f,"append"]}')
  print -r -- "$cmds" | "$L/ipc" "$MUSICLI_SOCK" >/dev/null; exit
fi
print -r -- "${sel%% ::: *}" > "$MUSICLI_NOW"                # until mpv reports its own title
cmds=$(jq -cn --arg f "$MUSICLI_RUN/queue.m3u" '{command:["loadlist",$f,"replace"]}, {command:["set_property","pause",false]}')
print -r -- "$cmds" | "$L/ipc" "$MUSICLI_SOCK" >/dev/null
(( $? == 2 )) || exit                    # played, or mpv is busy: never start a second one next to it
# no mpv (closed with `musicli stop`, or it crashed): start it again
"$MUSICLI_ROOT/bin/musicli" _start-mpv 2>/dev/null && print -r -- "$cmds" | "$L/ipc" "$MUSICLI_SOCK" >/dev/null
