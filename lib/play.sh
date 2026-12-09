#!/bin/zsh
# Plays the selected track and queues everything after it in the list (then wraps around, 200 at most).
#   play.sh "<list line>" <list file | FAV>
: ${MUSICLI_ROOT:=${0:A:h:h}}; . "$MUSICLI_ROOT/lib/env.zsh"
L="$MUSICLI_ROOT/lib"; C="${MUSICLI_CACHE:-$MUSICLI_HOME/cache}"
strip() { local t="$1"; t=${t#"$I_FAV "}; print -r -- "${t#"$I_CACHED "}"; }
isid() { [[ $1 =~ '^[A-Za-z0-9_-]{11}$' ]]; }

# track lines → mpv commands (one jq for the whole queue). $1 = replace|append for the first track
emit() {
  local flag=$1 l id t f
  while IFS= read -r l; do
    l=$(strip "$l"); id="${l##* ::: }"; isid "$id" || continue
    t="${${l%% ::: *}//$'\t'/ }"
    f=( $C/$id.(m4a|webm|opus|mp3|mp4)(N[1]) )                  # downloaded: play from disk
    print -r -- "$flag"$'\t'"${f[1]:-https://youtu.be/$id}"$'\t'"$t"; flag=append
  done | jq -cR 'split("\t") as [$f,$s,$t]
    | {command:["loadfile",$s,$f,-1,("force-media-title=%" + ($t|utf8bytelength|tostring) + "%" + $t)]}'
}

sel="$(strip "$1")"; selid="${sel##* ::: }"; list="$2"
isid "$selid" || exit 0
if [[ $list == FAV ]]; then lines=("${(@f)$("$L/fav.sh" list)}")
elif [[ -s $list ]]; then lines=("${(@f)$(<"$list")}")
else lines=(); fi

# find the selected track; if it is not in the list (still loading), play just that one
start=0; for (( i=1; i<=${#lines}; i++ )); do [[ ${lines[i]##* ::: } == $selid ]] && { start=$i; break; }; done
if (( start )); then queue=("${(@)lines[start,-1]}" "${(@)lines[1,start-1]}"); else queue=("$sel"); fi

print -r -- "${sel%% ::: *}" > "$MUSICLI_NOW"                # until mpv reports its own title
{ print -rl -- "${(@)queue[1,200]}" | emit replace
  print -r -- '{"command":["set_property","pause",false]}'
} | "$L/ipc" "$MUSICLI_SOCK" >/dev/null
