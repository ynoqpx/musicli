# musiCLI: interface language. Sourced by env.zsh.
#   Picks the language from MUSICLI_LANG (en | ru), then the saved choice
#   (`musicli lang ru`, stored in $MUSICLI_CONFIG/lang), then the system locale; English by default.
#   msg KEY [ARGS...] prints a message (printf format, no newline).
export MUSICLI_CONFIG="${MUSICLI_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/musicli}"
MUSICLI_LANGS=(en ru)

lang_detect() {
  local l=$MUSICLI_LANG
  [[ -z $l && -r $MUSICLI_CONFIG/lang ]] && l=$(<"$MUSICLI_CONFIG/lang")
  if [[ -z $l || $l == auto ]]; then
    [[ ${MUSICLI_LOCALE0:-${LC_ALL:-${LC_MESSAGES:-$LANG}}} == ru* ]] && l=ru || l=en
  fi
  (( ${MUSICLI_LANGS[(Ie)$l]} )) || l=en
  print -r -- $l
}

typeset -gA M
lang_load() { # $1 = en | ru
  M=(
    tab_fav       'favorites'
    tab_res       'search'
    tab_hist      'history'
    hist_empty    '(no history yet: searches you played something from show up here)'
    hist_line     '%s  ·  %s tracks  ·  %s ago'
    unit_m        'm'  unit_h 'h'  unit_d 'd'
    searching     'searching “%s”…'
    not_found     '(nothing found for “%s”, or no network)'
    footer        "enter play · alt+1/2/3 tabs · alt+l русский · ctrl-l $I_FAV · space pause · alt+n/p track · ctrl-r $I_REP · shift+←/→ seek · alt+↑/↓ volume · ctrl-x stop · ctrl-q quit"
    nothing       '(nothing)'
    stopped_now   '(stopped)'
    mpv_fail      'mpv did not start (check: musicli doctor)'
    need_tty      'needs a terminal'
    mktemp_fail   'cannot create %s'
    internal      'this is an internal command of the player window'
    player_off    'player not running'
    stopped       'stopped'
    loading       'loading'
    player_quit   'player stopped'
    run_owner     '%s belongs to another user'
    fav_busy      'favorites are busy in another window, try again'
    fav_busy2     'favorites are busy'
    not_track     'not a track'
    fav_removed   'removed from favorites: %s'
    fav_added     'added to favorites: %s (downloading for offline)'
    fav_artist    '%s: looking up the artist'
    dl_failed     '  failed (no network, or the track is gone)'
    synced        'downloaded %s of %s'
    no_file       'no such file: %s'
    imported      'tracks added: %s, files copied: %s'
    lang_set      'language: %s'
    lang_fixed    'language is pinned by MUSICLI_LANG=%s'
    lang_usage    'musicli lang [en | ru | auto]'
    import_usage  'musicli import FILE [DIR]'
    doc_ok        '  ok   %s'
    doc_miss      '  MISSING  %s'
    doc_js        'JS runtime for yt-dlp'
    doc_nojs      'deno (or node/bun): without it yt-dlp often cannot play YouTube'
    doc_oldfzf    '  fzf %s is too old, 0.63+ is needed (https://github.com/junegunn/fzf/releases)'
    doc_good      'all set'
    doc_bad       'something is missing, see the README'
    paths         'code:     %s\ndata:     %s\nconfig:   %s\nruntime:  %s'
    usage         'musiCLI %s — YouTube Music in your terminal

  musicli                 open the player (Ctrl-Q closes the window, music keeps playing)
  musicli pause | next | prev    control playback from anywhere (handy for hotkeys)
  musicli now             what is playing (one line, for a status bar)
  musicli stop            stop the music and quit the background mpv
  musicli sync            download all favorites for offline, fill in missing artists
  musicli import FILE [DIR]      merge favorites from a file and downloaded tracks from DIR
  musicli lang [en|ru|auto]      interface language (also Alt+L in the player)
  musicli doctor          check dependencies
  musicli paths           where the data lives
  musicli version

In the player: Alt+1 favorites · Alt+2 search · Alt+3 history (or Alt+←/→, Tab, click a tab).
'
  )
  [[ $1 == ru ]] && M+=(
    tab_fav       'избранное'
    tab_res       'поиск'
    tab_hist      'история'
    hist_empty    '(история пуста: здесь появятся поиски, из которых ты что-то слушал)'
    hist_line     '%s  ·  %s тр.  ·  %s назад'
    unit_m        'м'  unit_h 'ч'  unit_d 'д'
    searching     'ищу «%s»…'
    not_found     '(по запросу «%s» ничего не нашлось или нет сети)'
    footer        "enter играть · alt+1/2/3 вкладки · alt+l english · ctrl-l $I_FAV · space пауза · alt+n/p трек · ctrl-r $I_REP · shift+←/→ перемотка · alt+↑/↓ громкость · ctrl-x стоп · ctrl-q выход"
    nothing       '(ничего)'
    stopped_now   '(остановлено)'
    mpv_fail      'mpv не запустился (проверь: musicli doctor)'
    need_tty      'нужен терминал'
    mktemp_fail   'не создать %s'
    internal      'это внутренняя команда окна плеера'
    player_off    'плеер не запущен'
    stopped       'остановлено'
    loading       'загрузка'
    player_quit   'плеер остановлен'
    run_owner     '%s принадлежит другому пользователю'
    fav_busy      'избранное занято другим окном, попробуй ещё раз'
    fav_busy2     'избранное занято'
    not_track     'это не трек'
    fav_removed   'убрано из избранного: %s'
    fav_added     'в избранном: %s (качаю для офлайна)'
    fav_artist    '%s: ищу исполнителя'
    dl_failed     '  не вышло (нет сети или трек удалён)'
    synced        'скачано %s из %s'
    no_file       'нет файла: %s'
    imported      'добавлено треков: %s, скопировано файлов: %s'
    lang_set      'язык: %s'
    lang_fixed    'язык задан переменной MUSICLI_LANG=%s'
    doc_miss      '  НЕТ  %s'
    doc_js        'js-движок для yt-dlp'
    doc_nojs      'deno (или node/bun): без него yt-dlp часто не может играть YouTube'
    doc_oldfzf    '  fzf %s слишком старый, нужен 0.63+ (https://github.com/junegunn/fzf/releases)'
    doc_good      'всё на месте'
    doc_bad       'чего-то не хватает, см. README'
    paths         'код:       %s\nданные:    %s\nнастройки: %s\nрантайм:   %s'
    usage         'musiCLI %s — музыка из YouTube Music в терминале

  musicli                 открыть плеер (Ctrl-Q закрывает окно, музыка играет дальше)
  musicli pause | next | prev    управление из любого места (удобно на хоткеи)
  musicli now             что сейчас играет (одна строка, для статус-бара)
  musicli stop            остановить музыку и закрыть фоновый mpv
  musicli sync            докачать избранное для офлайна, дописать исполнителей
  musicli import FILE [DIR]      влить избранное из файла и скачанное из DIR
  musicli lang [en|ru|auto]      язык интерфейса (в плеере ещё Alt+L)
  musicli doctor          проверить зависимости
  musicli paths           где лежат данные
  musicli version

В плеере: Alt+1 избранное · Alt+2 поиск · Alt+3 история (или Alt+←/→, Tab, клик по вкладке).
'
  )
  return 0
}

msg() { local k=$1; shift; printf -- "${M[$k]:-$k}" "$@"; }

export MUSICLI_UI_LANG=$(lang_detect)
lang_load $MUSICLI_UI_LANG
