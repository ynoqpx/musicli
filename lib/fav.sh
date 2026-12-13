#!/bin/zsh
# Favorites. One line per track: "title ::: duration ::: artist ::: id" (same format as ytm).
# Search only returns the title: the artist and duration are added while downloading → "Artist — Title".
#   fav.sh toggle "<line>"     — add/remove a track, prints a message
#   fav.sh mark                — stdin → stdout, marks tracks that are in favorites
#   fav.sh list                — favorites, newest first (the “downloaded” mark = available offline)
#   fav.sh cached ID           — path to the downloaded file (exit 1 if none)
#   fav.sh sync                — download every favorite missing from the cache
#   fav.sh import FILE [CACHE] — merge favorites from FILE (and downloaded files from the CACHE folder)
# Favorite albums: albums.txt, one album line per album ("Album — Artist · 1986 ::: 8 ::: Artist ::: album:ID");
# its tracks live in the album cache (albums/ID.txt), read again from YouTube Music when missing.
#   fav.sh album-toggle "<line>" — add/remove an album, prints a message
#   fav.sh album-list          — favorite albums, newest first
: ${MUSICLI_ROOT:=${0:A:h:h}}; . "$MUSICLI_ROOT/lib/env.zsh"
umask 077
F="${MUSICLI_FAV:-$MUSICLI_HOME/favorites.txt}"
C="${MUSICLI_CACHE:-$MUSICLI_HOME/cache}"
A="${MUSICLI_ALBUMS:-$MUSICLI_HOME/albums.txt}"
[[ -f $F ]] || : > "$F"; [[ -f $A ]] || : > "$A"; mkdir -p "$C"
EXT='(m4a|webm|opus|mp3|mp4)'
isid() { [[ $1 =~ '^[A-Za-z0-9_-]{11}$' ]]; }
cached() { local f; for f in $C/$1.${~EXT}(N); do print -r -- "$f"; return 0; done; return 1; }
META='%(artists.0,artist,creator,uploader)s	%(duration_string)s'
# downloads a track and prints “artist<TAB>duration” (meta: the same without downloading)
download() { yt-dlp -q --no-warnings --no-playlist --no-simulate -O "$META" -f 'bestaudio[ext=m4a]/bestaudio' -o "$C/%(id)s.%(ext)s" "https://www.youtube.com/watch?v=$1"; }
meta() { yt-dlp -q --no-warnings --no-playlist -O "$META" "https://www.youtube.com/watch?v=$1"; }
isfav() { grep -q -- " ::: $1\$" "$F"; }
lock() { zmodload zsh/system; : >> "$F.lock"; zsystem flock -t 5 "$F.lock"; }
setmeta() ( # $1 = id, stdin = “artist<TAB>duration”: fills them into the favorites line where empty
  local a d; IFS=$'\t' read -r a d || return 0
  a=${a% - Topic}; [[ $a == NA ]] && a=""; [[ $d == NA ]] && d=""
  [[ -n $a || -n $d ]] && lock || return 0
  ID=$1 A=$a D=$d awk -F' ::: ' -v OFS=' ::: ' '
    NF == 4 && $4 == ENVIRON["ID"] {
      if ($3 == "" && ENVIRON["A"] != "") { $3 = ENVIRON["A"]; if (!index(tolower($1), tolower($3))) $1 = $3 " — " $1 }
      if ($2 == "") $2 = ENVIRON["D"] }
    { print }' "$F" > "$F.meta" && mv "$F.meta" "$F"
)                                                     # subshell: the lock is released right away

case "$1" in
  toggle)
    lock || { msg fav_busy; print; exit 0; }
    line="${2#"$I_FAV "}"; line="${line#"$I_CACHED "}"; id="${line##* ::: }"; title="${line%% ::: *}"
    isid "$id" || { msg not_track; print; exit 0; }
    [[ -s $F ]] && cp -p "$F" "$F.bak"                # backup before any change
    if isfav "$id"; then
      grep -v -- " ::: $id\$" "$F" > "$F.tmp"; mv "$F.tmp" "$F"
      rm -f -- $C/$id.${~EXT}(N) $C/$id.*.part(N) $C/$id.part(N)
      print -r -- "$I_STOP $(msg fav_removed "$title")"
    else
      print -r -- "$line" >> "$F"
      # download in the background, fully detached from fzf; if the track was removed meanwhile, drop the file
      # and fill in the artist, so favorites show “Artist — Title”
      detached "${0:A}" fetch "$id" </dev/null >/dev/null 2>&1 &!
      print -r -- "$I_FAV $(msg fav_added "$title")"
    fi ;;
  mark)   # albums get their icon; favorite tracks and albums a ♥
    typeset -A fav
    while IFS= read -r l; do [[ -n $l ]] && fav[${l##* ::: }]=1; done < "$F"
    while IFS= read -r l; do [[ -n $l ]] && fav[${l##* ::: }]=1; done < "$A"
    while IFS= read -r l; do
      id=${l##* ::: }; [[ $id == album:* ]] && l="$I_ALB $l"
      if (( ${+fav[$id]} )); then print -r -- "$I_FAV $l"; else print -r -- "$l"; fi
    done ;;
  album-toggle)
    lock || { msg fav_busy; print; exit 0; }
    line="${2#"$I_FAV "}"; line="${line#"$I_ALB "}"; id="${line##* ::: }"; title="${line%% ::: *}"
    [[ $id =~ '^album:[A-Za-z0-9_-]{8,}$' ]] || { msg not_album; print; exit 0; }
    [[ -s $A ]] && cp -p "$A" "$A.bak"
    if grep -q -- " ::: $id\$" "$A"; then
      grep -v -- " ::: $id\$" "$A" > "$A.tmp"; mv "$A.tmp" "$A"
      print -r -- "$I_STOP $(msg alb_removed "$title")"
    else
      print -r -- "$line" >> "$A"
      print -r -- "$I_FAV $(msg alb_added "$title")"
    fi ;;
  album-list)
    lines=("${(@f)$(<$A)}")
    for (( i=${#lines}; i>0; i-- )); do
      l=${lines[i]}; [[ -n $l ]] && print -r -- "$I_FAV $I_ALB $l"
    done ;;
  list)
    lines=("${(@f)$(<$F)}")
    for (( i=${#lines}; i>0; i-- )); do
      l=${lines[i]}; [[ -z $l ]] && continue
      if cached "${l##* ::: }" >/dev/null; then print -r -- "$I_FAV $I_CACHED $l"; else print -r -- "$I_FAV $l"; fi
    done ;;
  fetch)  # internal: download one favorite and fill in its artist (started detached by toggle)
    id="$2"; isid "$id" || exit 1
    download "$id" | setmeta "$id"; isfav "$id" || rm -f -- $C/$id.${~EXT}(N) ;;
  cached) isid "$2" && cached "$2" ;;
  sync)
    total=0; got=0
    for l in "${(@f)$(<$F)}"; do
      [[ -z $l ]] && continue; id="${l##* ::: }"; isid "$id" || continue; (( total++ ))
      a="${${l#* ::: * ::: }%% ::: *}"                          # the “artist” field
      if cached "$id" >/dev/null; then
        (( got++ )); [[ -z $a ]] && { print -r -- "$I_FAV $(msg fav_artist "${l%% ::: *}")"; meta "$id" | setmeta "$id"; }
        continue
      fi
      print -r -- "$I_CACHED ${l%% ::: *}"
      if download "$id" | setmeta "$id"; (( ! pipestatus[1] )); then (( got++ )); else msg dl_failed; print; fi
    done
    msg synced $got $total; print ;;
  import)
    src="$2"; cdir="$3"
    [[ -r $src ]] || { msg no_file "$src" >&2; print -u2; exit 1; }
    lock || { msg fav_busy2 >&2; print -u2; exit 1; }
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
    msg imported $added $files; print ;;
  *) print -u2 "fav.sh: toggle | mark | list | cached | sync | import | album-toggle | album-list"; exit 1 ;;
esac
