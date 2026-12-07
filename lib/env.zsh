# musiCLI: общие пути, локаль и иконки. Подключается всеми скриптами.
#   MUSICLI_ROOT — код (определяется сам)
#   MUSICLI_HOME — данные: избранное, офлайн-кеш, история, кеш поиска
#   MUSICLI_RUN  — временное: сокет mpv, «сейчас играет», состояние окон
# Всё переопределяется переменными окружения (песочница, тесты).
export MUSICLI_ROOT
export MUSICLI_HOME="${MUSICLI_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/musicli}"
if [[ -z $MUSICLI_RUN ]]; then
  if [[ -n $XDG_RUNTIME_DIR ]]; then MUSICLI_RUN="$XDG_RUNTIME_DIR/musicli"; else MUSICLI_RUN="${TMPDIR:-/tmp}/musicli-$UID"; fi
fi
export MUSICLI_RUN
export MUSICLI_SOCK="${MUSICLI_SOCK:-$MUSICLI_RUN/mpv.sock}"
export MUSICLI_NOW="${MUSICLI_NOW:-$MUSICLI_RUN/now.txt}"
(umask 077; mkdir -p "$MUSICLI_HOME" "$MUSICLI_RUN")
# во временной папке лежит управляющий сокет: она должна быть только нашей
if [[ ! -O $MUSICLI_RUN ]]; then print -u2 "musicli: $MUSICLI_RUN принадлежит другому пользователю"; exit 1; fi
chmod 700 "$MUSICLI_RUN" 2>/dev/null

# UTF-8 нужен для названий и иконок (на Linux C.UTF-8 есть всегда, на macOS — en_US.UTF-8)
if [[ ${LC_ALL:-${LC_CTYPE:-$LANG}} != *[Uu][Tt][Ff]8* && ${LC_ALL:-${LC_CTYPE:-$LANG}} != *[Uu][Tt][Ff]-8* ]]; then
  [[ $OSTYPE == darwin* ]] && export LC_ALL=en_US.UTF-8 || export LC_ALL=C.UTF-8
fi

# Иконки: монохромные символы, не цветные эмодзи. MUSICLI_ICONS=ascii — для терминалов без этих глифов.
if [[ $MUSICLI_ICONS == ascii ]]; then
  I_FAV='*' I_CACHED='+' I_PLAY='>' I_PAUSE='||' I_STOP='[]' I_VOL='vol' I_REP='rep' I_FIND='?' I_HIST='@' I_WAIT='..' I_LIVE='live'
else
  I_FAV='♥' I_CACHED='⤓' I_PLAY='▶' I_PAUSE='❚❚' I_STOP='■' I_VOL='♪' I_REP='↻' I_FIND='⌕' I_HIST='◷' I_WAIT='…' I_LIVE='● live'
fi
export I_FAV I_CACHED I_PLAY I_PAUSE I_STOP I_VOL I_REP I_FIND I_HIST I_WAIT I_LIVE
