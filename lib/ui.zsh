# musiCLI: the player window's header (tabs, message, status) and talking to fzf. Sourced by bin/musicli
# and lib/ticker.sh after env.zsh. No external programs: the ticker runs these every second.
#   header: line 1 tabs and a message, lines 2–3 the status the ticker keeps in $U/status
zmodload zsh/net/socket zsh/zselect

TABS=(fav alb res hist)
tablabel() { # $1 = tab → REPLY
  case $1 in fav) REPLY="$I_FAV $M[tab_fav]";; alb) REPLY="$I_ALB $M[tab_alb]";; res) REPLY="$I_FIND $M[tab_res]";; hist) REPLY="$I_HIST $M[tab_hist]";; esac
}
getmode() { local m=""; [[ -r $U/mode ]] && read -r m < "$U/mode"; [[ $m == (fav|alb|res|hist) ]] || m=fav; REPLY=$m; }
readfile() { REPLY=""; [[ -r $1 ]] && REPLY=$(<"$1"); return 0; }   # $(<f) does not fork in zsh

# “[1 ♥ favorites]   2 ◉ albums   3 ⌕ search    4 ◷ history   · message”; every tab is its label + 6 columns wide
tabs_line() { # $1 = current tab, $2 = message → REPLY
  local out="" k n=0
  for k in $TABS; do (( n++ )); tablabel $k
    if [[ $k == $1 ]]; then out+="[$n $REPLY]  "; else out+=" $n $REPLY   "; fi
  done
  [[ -n $2 ]] && out+="· $2"
  REPLY=$out
}
header_text() { # the whole header → REPLY. A search in progress ($U/busy) shows instead of the message.
  local m msg st
  getmode; m=$REPLY
  readfile "$U/busy"; msg=$REPLY; [[ -z $msg ]] && { readfile "$U/msg"; msg=$REPLY; }
  readfile "$U/status"; st=$REPLY
  tabs_line $m "$msg"
  [[ -n $st ]] && REPLY+=$'\n'"$st"
}
# which tab is at column $1 of the tabs line → REPLY (empty: none)
tab_at() {
  local k x=0; REPLY=""
  (( $1 >= 1 )) || return 0
  for k in $TABS; do tablabel $k; x=$(( x + ${#REPLY} + 6 ))
    (( $1 <= x )) && { REPLY=$k; return 0; }
  done
  REPLY=""
}

# fzf_post ACTION: one action to fzf over its --listen socket, plain HTTP (no curl, so no process is started).
# Use the “action:text” form for text: it takes everything to the end, parentheses in titles included.
fzf_post() {
  local fd body=$1 len st=""
  [[ -S $U/fzf.sock ]] && zsocket "$U/fzf.sock" 2>/dev/null || return 1; fd=$REPLY
  () { setopt localoptions nomultibyte; len=${#body} }               # Content-Length counts bytes
  print -rn -u $fd -- "POST / HTTP/1.1"$'\r\n'"Host: localhost"$'\r\n'"Content-Length: $len"$'\r\n'"Connection: close"$'\r\n\r\n'"$body"
  zselect -t 100 -r $fd && IFS= read -r -u $fd st                     # wait until fzf took it (1 s at most)
  exec {fd}>&-
  [[ $st == *' 200 '* ]]
}
