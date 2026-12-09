#!/bin/zsh
# Фон окна: раз в секунду обновляет строку состояния, а когда mpv сам перешёл к следующему
# треку — ставит на него курсор (если ты ничего не набираешь). Если избранное изменилось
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
  last=$id
  q=$(curl -s --max-time 1 --unix-socket "$fsock" http://localhost 2>/dev/null | jq -r '.query // ""' 2>/dev/null)
  [[ -n $q ]] && continue                                # что-то набираешь — не мешаем
  spec=$(<"$specf" 2>/dev/null)
  case $spec in
    FAV)    src=$("$MUSICLI_ROOT/lib/fav.sh" list) ;;
    NONE|"") continue ;;
    *)      [[ -f $spec ]] || continue; src=$(<"$spec") ;;
  esac
  n=$(print -r -- "$src" | grep -n -- " ::: ${id}\$" | head -1 | cut -d: -f1)
  [[ -n $n ]] && fzf_post "pos($n)"
done
