#!/bin/zsh
# Фон окна: раз в секунду обновляет строку состояния, а когда mpv сам перешёл к следующему
# треку — один раз ставит на него курсор (дальше курсор твой, пока не сменится трек). Если избранное изменилось
# (например, дописался исполнитель после ♥) — перерисовывает вкладку избранного.
#   ticker.sh <сокет fzf> <pid окна> <файл, где записан текущий список: путь | FAV | NONE>
: ${MUSICLI_ROOT:=${0:A:h:h}}; . "$MUSICLI_ROOT/lib/env.zsh"
fsock="$1"; owner="$2"; specf="$3"; last=""
favf="${MUSICLI_FAV:-$MUSICLI_HOME/favorites.txt}"; zmodload -F zsh/stat b:zstat
fmtime() { local -a t; zstat -A t +mtime -- "$favf" 2>/dev/null && print -r -- $t[1]; }
favm=$(fmtime)
fzf_post() { curl -s --max-time 1 --unix-socket "$fsock" -XPOST http://localhost -d "$1" >/dev/null 2>&1; }
while sleep 1; do
  kill -0 "$owner" 2>/dev/null || exit 0                 # окно закрыли (в т.ч. крестиком) — выходим
  [[ -S $fsock ]] || continue
  fzf_post 'refresh-preview'
  m=$(fmtime)
  if [[ $m != $favm ]]; then
    favm=$m; [[ $(<"$specf" 2>/dev/null) == FAV ]] && fzf_post "reload-sync(${(qq)MUSICLI_ROOT}/bin/musicli list-now)"
  fi
  mpath=$(print -r -- '{"command":["get_property","path"]}' | "$MUSICLI_ROOT/lib/ipc" "$MUSICLI_SOCK" 2>/dev/null | jq -r '.data // empty' 2>/dev/null)
  id=""; [[ $mpath =~ '([A-Za-z0-9_-]{11})(\.[a-z0-9]+)?$' ]] && id=$match[1]
  [[ -z $id || $id == $last ]] && continue
  # ищем трек в том, что fzf показывает сейчас (с учётом фильтра; во вкладке поиска строка запроса
  # всегда занята текстом поиска, поэтому смотрим на сам список, а не на запрос)
  n=$(curl -s --max-time 1 --unix-socket "$fsock" "http://localhost?limit=100000" 2>/dev/null \
      | jq -r --arg id " ::: $id" '[.matches[].text | endswith($id)] | index(true) // empty' 2>/dev/null)
  [[ -n $n ]] || continue                                 # трека в списке нет (грузится/отфильтрован) — через секунду ещё раз
  fzf_post "pos($(( n + 1 )))" && last=$id
done
