# musiCLI: shared paths, locale, icons and language. Sourced by every script.
#   MUSICLI_ROOT — the code (found automatically)
#   MUSICLI_HOME — data: favorites, favorite albums, offline cache, history, search and album cache
#   MUSICLI_RUN  — runtime: mpv socket, “now playing”, per-window state
# Everything can be overridden with environment variables (sandbox, tests).
export MUSICLI_ROOT
export MUSICLI_HOME="${MUSICLI_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/musicli}"
if [[ -z $MUSICLI_RUN ]]; then
  if [[ -n $XDG_RUNTIME_DIR ]]; then MUSICLI_RUN="$XDG_RUNTIME_DIR/musicli"; else MUSICLI_RUN="${TMPDIR:-/tmp}/musicli-$UID"; fi
fi
export MUSICLI_RUN
export MUSICLI_SOCK="${MUSICLI_SOCK:-$MUSICLI_RUN/mpv.sock}"
export MUSICLI_NOW="${MUSICLI_NOW:-$MUSICLI_RUN/now.txt}"
(umask 077; mkdir -p "$MUSICLI_HOME" "$MUSICLI_RUN")

# the system locale, saved before the override below: it picks the UI language
export MUSICLI_LOCALE0="${MUSICLI_LOCALE0:-${LC_ALL:-${LC_MESSAGES:-$LANG}}}"
# UTF-8 is needed for titles and icons (Linux always has C.UTF-8, macOS has en_US.UTF-8)
if [[ ${LC_ALL:-${LC_CTYPE:-$LANG}} != *[Uu][Tt][Ff]8* && ${LC_ALL:-${LC_CTYPE:-$LANG}} != *[Uu][Tt][Ff]-8* ]]; then
  [[ $OSTYPE == darwin* ]] && export LC_ALL=en_US.UTF-8 || export LC_ALL=C.UTF-8
fi

# Icons: monochrome symbols, not color emoji. MUSICLI_ICONS=ascii for terminals without these glyphs.
if [[ $MUSICLI_ICONS == ascii ]]; then
  I_FAV='*' I_CACHED='+' I_PLAY='>' I_PAUSE='||' I_STOP='[]' I_VOL='vol' I_REP='rep' I_FIND='?' I_HIST='@' I_WAIT='..' I_LIVE='live' I_ALB='o'
else
  I_FAV='♥' I_CACHED='⤓' I_PLAY='▶' I_PAUSE='❚❚' I_STOP='■' I_VOL='♪' I_REP='↻' I_FIND='⌕' I_HIST='◷' I_WAIT='…' I_LIVE='● live' I_ALB='◉'
fi
export I_FAV I_CACHED I_PLAY I_PAUSE I_STOP I_VOL I_REP I_FIND I_HIST I_WAIT I_LIVE I_ALB

# Run a command in a new session, with no controlling terminal: nothing it starts (mpv, yt-dlp, deno)
# can open /dev/tty and knock fzf's terminal out of raw mode. macOS has no setsid(1), perl does the same.
# Always call it in the background (`detached cmd ... &!`): it execs, so the background subshell becomes
# the command itself instead of a zsh that waits for it as long as mpv lives.
detached() {
  if (( $+commands[setsid] )); then exec setsid "$@"
  elif (( $+commands[perl] )); then exec perl -MPOSIX -e 'unless (POSIX::setsid() > 0) { exit 0 if fork; POSIX::setsid() } exec @ARGV or die "exec $ARGV[0]: $!\n"' -- "$@"
  else exec "$@"; fi
}

# UI language: msg KEY [ARGS] (texts and language choice live in lang.zsh)
. "$MUSICLI_ROOT/lib/lang.zsh"

# the runtime folder holds the control socket, so it must be ours alone
if [[ ! -O $MUSICLI_RUN ]]; then print -u2 "musicli: $(msg run_owner "$MUSICLI_RUN")"; exit 1; fi
chmod 700 "$MUSICLI_RUN" 2>/dev/null
