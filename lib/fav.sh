#!/bin/zsh
# Избранное. Строка файла: "название ::: длительность ::: автор ::: id" (формат ytm — совместим).
# Поиск отдаёт только название: исполнителя и длительность дописываем при скачивании → "Исполнитель — Название".
#   fav.sh toggle "<строка>"   — добавить/убрать трек, печатает сообщение
#   fav.sh mark                — stdin → stdout, трекам из избранного ставится метка
#   fav.sh list                — избранное, новые сверху (метка «скачано» = есть офлайн)
#   fav.sh cached ID           — путь к скачанному файлу (код 1, если нет)
#   fav.sh sync                — докачать всё избранное, чего нет в кеше
#   fav.sh import FILE [CACHE] — влить избранное из файла (и скачанные файлы из папки CACHE)
: ${MUSICLI_ROOT:=${0:A:h:h}}; . "$MUSICLI_ROOT/lib/env.zsh"
umask 077
F="${MUSICLI_FAV:-$MUSICLI_HOME/favorites.txt}"
C="${MUSICLI_CACHE:-$MUSICLI_HOME/cache}"
[[ -f $F ]] || : > "$F"; mkdir -p "$C"
EXT='(m4a|webm|opus|mp3|mp4)'
isid() { [[ $1 =~ '^[A-Za-z0-9_-]{11}$' ]]; }
cached() { local f; for f in $C/$1.${~EXT}(N); do print -r -- "$f"; return 0; done; return 1; }
META='%(artists.0,artist,creator,uploader)s	%(duration_string)s'
# качает трек и печатает «исполнитель<TAB>длительность» (meta — то же без скачивания)
download() { yt-dlp -q --no-warnings --no-playlist --no-simulate -O "$META" -f 'bestaudio[ext=m4a]/bestaudio' -o "$C/%(id)s.%(ext)s" "https://www.youtube.com/watch?v=$1"; }
meta() { yt-dlp -q --no-warnings --no-playlist -O "$META" "https://www.youtube.com/watch?v=$1"; }
isfav() { grep -q -- " ::: $1\$" "$F"; }
lock() { zmodload zsh/system; : >> "$F.lock"; zsystem flock -t 5 "$F.lock"; }
setmeta() ( # $1 = id, stdin = «исполнитель<TAB>длительность»: дописывает их в строку избранного, если там пусто
  local a d; IFS=$'\t' read -r a d || return 0
  a=${a% - Topic}; [[ $a == NA ]] && a=""; [[ $d == NA ]] && d=""
  [[ -n $a || -n $d ]] && lock || return 0
  ID=$1 A=$a D=$d awk -F' ::: ' -v OFS=' ::: ' '
    NF == 4 && $4 == ENVIRON["ID"] {
      if ($3 == "" && ENVIRON["A"] != "") { $3 = ENVIRON["A"]; if (!index(tolower($1), tolower($3))) $1 = $3 " — " $1 }
      if ($2 == "") $2 = ENVIRON["D"] }
    { print }' "$F" > "$F.meta" && mv "$F.meta" "$F"
)                                                     # подоболочка: блокировка снимается сразу

case "$1" in
  toggle)
    lock || { print "избранное занято другим окном, попробуй ещё раз"; exit 0; }
    line="${2#"$I_FAV "}"; line="${line#"$I_CACHED "}"; id="${line##* ::: }"; title="${line%% ::: *}"
    isid "$id" || { print "это не трек"; exit 0; }
    [[ -s $F ]] && cp -p "$F" "$F.bak"                # копия перед любым изменением
    if isfav "$id"; then
      grep -v -- " ::: $id\$" "$F" > "$F.tmp"; mv "$F.tmp" "$F"
      rm -f -- $C/$id.${~EXT}(N) $C/$id.*.part(N) $C/$id.part(N)
      print -r -- "$I_STOP убрано из избранного: $title"
    else
      print -r -- "$line" >> "$F"
      # качаем в фоне, полностью отвязано от fzf; если трек успели убрать — не оставляем файл
      # заодно дописываем исполнителя: в избранном видно «Исполнитель — Название»
      ( download "$id" | setmeta "$id"; isfav "$id" || rm -f -- $C/$id.${~EXT}(N) ) </dev/null >/dev/null 2>&1 &!
      print -r -- "$I_FAV в избранном: $title (качаю для офлайна)"
    fi ;;
  mark)
    typeset -A fav
    while IFS= read -r l; do [[ -n $l ]] && fav[${l##* ::: }]=1; done < "$F"
    while IFS= read -r l; do
      if (( ${+fav[${l##* ::: }]} )); then print -r -- "$I_FAV $l"; else print -r -- "$l"; fi
    done ;;
  list)
    lines=("${(@f)$(<$F)}")
    for (( i=${#lines}; i>0; i-- )); do
      l=${lines[i]}; [[ -z $l ]] && continue
      if cached "${l##* ::: }" >/dev/null; then print -r -- "$I_FAV $I_CACHED $l"; else print -r -- "$I_FAV $l"; fi
    done ;;
  cached) isid "$2" && cached "$2" ;;
  sync)
    total=0; got=0
    for l in "${(@f)$(<$F)}"; do
      [[ -z $l ]] && continue; id="${l##* ::: }"; isid "$id" || continue; (( total++ ))
      a="${${l#* ::: * ::: }%% ::: *}"                          # поле «автор»
      if cached "$id" >/dev/null; then
        (( got++ )); [[ -z $a ]] && { print -r -- "$I_FAV ${l%% ::: *}: ищу исполнителя"; meta "$id" | setmeta "$id"; }
        continue
      fi
      print -r -- "$I_CACHED ${l%% ::: *}"
      if download "$id" | setmeta "$id"; (( ! pipestatus[1] )); then (( got++ )); else print "  не вышло (нет сети или трек удалён)"; fi
    done
    print "скачано $got из $total" ;;
  import)
    src="$2"; cdir="$3"
    [[ -r $src ]] || { print -u2 "нет файла: $src"; exit 1; }
    lock || { print -u2 "избранное занято"; exit 1; }
    [[ -s $F ]] && cp -p "$F" "$F.bak"
    added=0 files=0
    for l in "${(@f)$(<$src)}"; do
      l=${l#"$I_FAV "}; l=${l#"$I_CACHED "}; id="${l##* ::: }"
      isid "$id" || continue
      isfav "$id" || { print -r -- "$l" >> "$F"; (( added++ )); }
      if [[ -n $cdir ]] && ! cached "$id" >/dev/null; then
        for f in $cdir/$id.${~EXT}(N); do cp -p -- "$f" "$C/" && (( files++ )); break; done
      fi
    done
    print "добавлено треков: $added, скопировано файлов: $files" ;;
  *) print -u2 "fav.sh: toggle | mark | list | cached | sync | import"; exit 1 ;;
esac
