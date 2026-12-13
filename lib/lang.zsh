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
    tab_alb       'albums'
    tab_res       'search'
    tab_hist      'history'
    hist_empty    '(no history yet: searches you played something from show up here)'
    hist_line     '%s  ·  %s tracks  ·  %s ago'
    unit_m        'm'  unit_h 'h'  unit_d 'd'
    searching     'searching “%s”…'
    radio_loading 'radio: finding songs like “%s”…'
    radio_on      'radio: %s · %s tracks'
    radio_fail    '(no radio for “%s”, or no network)'
    radio_none    'radio: nothing plays and no track is selected'
    not_found     '(nothing found for “%s”, or no network)'
    alb_empty     '(no albums yet: search “@artist” in the search tab, ctrl-l on an album keeps it here)'
    alb_back      '← back to the albums'
    alb_searching 'looking for albums of “%s”…'
    alb_loading   'loading the album “%s”…'
    alb_none      '(no albums for “%s”, or no network)'
    alb_fail      '(the album did not load: no network?)'
    alb_open      '%s · %s tracks'
    not_album     'not an album'
    alb_added     'album added to favorites: %s'
    alb_removed   'album removed from favorites: %s'
    footer        "enter play · space pause · shift+←/→ track · shift+↑/↓ volume · ctrl-f/b seek · ctrl-r $I_REP repeat
tab tabs · @artist albums · ctrl-l $I_FAV · ctrl-o radio · ctrl-s search again · ctrl-t русский · ctrl-x stop · ctrl-q quit"
    nothing       '(nothing)'
    stopped_now   '(stopped)'
    mpv_fail      'mpv did not start (check: musicli doctor)'
    mpv_busy      'mpv does not answer (busy? try again, or: musicli stop)'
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
    doc_nompris   '  mpv-mpris: not found (optional: media keys and the desktop player widget)'
    doc_good      'all set'
    doc_bad       'something is missing, see the README'
    paths         'code:     %s\ndata:     %s\nconfig:   %s\nruntime:  %s'
    usage         'musiCLI %s — YouTube Music in your terminal

  musicli                 open the player (Ctrl-Q closes the window, music keeps playing)
  musicli pause | next | prev    control playback from anywhere (handy for hotkeys)
  musicli now             what is playing (one line, for a status bar)
  musicli radio           after this track, play songs like it (YouTube Music radio)
  musicli stop            stop the music and quit the background mpv
  musicli sync            download all favorites for offline, fill in missing artists
  musicli import FILE [DIR]      merge favorites from a file and downloaded tracks from DIR
  musicli lang [en|ru|auto]      interface language (also Ctrl-T in the player)
  musicli doctor          check dependencies
  musicli paths           where the data lives
  musicli version

In the player: Tab / Shift-Tab switch tabs (or click one), Enter plays, Space pauses,
Shift+←/→ previous/next track, Shift+↑/↓ volume, Ctrl-F/Ctrl-B seek ±10 s (or click the bar),
Ctrl-O radio: songs like the selected track.
Search “@artist” for the albums of an artist: Enter opens an album, Ctrl-L keeps it in the albums tab.
No key needs Alt (Option), so it works in any Mac terminal as is; Alt+1…4, Alt+N/P, Alt+↑/↓
and Alt+L still work where Alt does.
'
  )
  [[ $1 == ru ]] && M+=(
    tab_fav       'избранное'
    tab_alb       'альбомы'
    tab_res       'поиск'
    tab_hist      'история'
    hist_empty    '(история пуста: здесь появятся поиски, из которых ты что-то слушал)'
    hist_line     '%s  ·  %s тр.  ·  %s назад'
    unit_m        'м'  unit_h 'ч'  unit_d 'д'
    searching     'ищу «%s»…'
    radio_loading 'радио: ищу похожее на «%s»…'
    radio_on      'радио: %s · треков: %s'
    radio_fail    '(для «%s» радио нет или нет сети)'
    radio_none    'радио: ничего не играет и трек не выбран'
    not_found     '(по запросу «%s» ничего не нашлось или нет сети)'
    alb_empty     '(альбомов пока нет: найди «@исполнитель» во вкладке поиска, ctrl-l на альбоме добавит его сюда)'
    alb_back      '← назад к альбомам'
    alb_searching 'ищу альбомы «%s»…'
    alb_loading   'загружаю альбом «%s»…'
    alb_none      '(альбомов «%s» не нашлось или нет сети)'
    alb_fail      '(альбом не загрузился: нет сети?)'
    alb_open      '%s · треков: %s'
    not_album     'это не альбом'
    alb_added     'альбом в избранном: %s'
    alb_removed   'альбом убран из избранного: %s'
    footer        "enter играть · space пауза · shift+←/→ трек · shift+↑/↓ громкость · ctrl-f/b перемотка · ctrl-r $I_REP повтор
tab вкладки · @артист альбомы · ctrl-l $I_FAV · ctrl-o радио · ctrl-s искать заново · ctrl-t english · ctrl-x стоп · ctrl-q выход"
    nothing       '(ничего)'
    stopped_now   '(остановлено)'
    mpv_fail      'mpv не запустился (проверь: musicli doctor)'
    mpv_busy      'mpv не отвечает (занят? попробуй ещё раз или: musicli stop)'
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
    lang_usage    'musicli lang [en | ru | auto]'
    import_usage  'musicli import FILE [DIR]'
    doc_ok        '  ok   %s'
    doc_miss      '  НЕТ  %s'
    doc_js        'js-движок для yt-dlp'
    doc_nojs      'deno (или node/bun): без него yt-dlp часто не может играть YouTube'
    doc_oldfzf    '  fzf %s слишком старый, нужен 0.63+ (https://github.com/junegunn/fzf/releases)'
    doc_nompris   '  mpv-mpris: не найден (по желанию: медиаклавиши и виджет плеера на рабочем столе)'
    doc_good      'всё на месте'
    doc_bad       'чего-то не хватает, см. README'
    paths         'код:       %s\nданные:    %s\nнастройки: %s\nрантайм:   %s'
    usage         'musiCLI %s — музыка из YouTube Music в терминале

  musicli                 открыть плеер (Ctrl-Q закрывает окно, музыка играет дальше)
  musicli pause | next | prev    управление из любого места (удобно на хоткеи)
  musicli now             что сейчас играет (одна строка, для статус-бара)
  musicli radio           после этого трека играть похожие (радио YouTube Music)
  musicli stop            остановить музыку и закрыть фоновый mpv
  musicli sync            докачать избранное для офлайна, дописать исполнителей
  musicli import FILE [DIR]      влить избранное из файла и скачанное из DIR
  musicli lang [en|ru|auto]      язык интерфейса (в плеере ещё Ctrl-T)
  musicli doctor          проверить зависимости
  musicli paths           где лежат данные
  musicli version

В плеере: Tab / Shift-Tab — вкладки (или клик по вкладке), Enter — играть, Space — пауза,
Shift+←/→ — предыдущий/следующий трек, Shift+↑/↓ — громкость, Ctrl-F/Ctrl-B — перемотка ±10 с
(или клик по полосе), Ctrl-O — радио: похожие на выбранный трек.
Поиск «@исполнитель» покажет его альбомы: Enter открывает альбом, Ctrl-L кладёт его во вкладку альбомов.
Ни одна клавиша не требует Alt (Option), поэтому всё работает в любом терминале на Mac без
настройки; Alt+1…4, Alt+N/P,
Alt+↑/↓ и Alt+L тоже работают, где есть Alt.
'
  )
  return 0
}

msg() { local k=$1; shift; printf -- "${M[$k]:-$k}" "$@"; }

export MUSICLI_UI_LANG=$(lang_detect)
lang_load $MUSICLI_UI_LANG
