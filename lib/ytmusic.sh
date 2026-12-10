#!/bin/zsh
# YouTube Music via yt-dlp.
#   ytmusic.sh "query" [N]       song search (the “songs” tab) → lines "title :::  :::  ::: id"
#   ytmusic.sh --radio ID [N]    the track's radio (YouTube Music's own endless mix of similar songs, the
#                                track itself first) → lines "Artist — Title ::: 3:59 ::: Artist ::: id"
: ${MUSICLI_ROOT:=${0:A:h:h}}; . "$MUSICLI_ROOT/lib/env.zsh"
if [[ $1 == --radio ]]; then
  id="$2"; n="${3:-100}"; [[ $id =~ '^[A-Za-z0-9_-]{11}$' ]] || exit 1
  # flat list: no page per track, ~3 s for 50. Uploader is the artist (“Band - Topic” for auto channels).
  yt-dlp --no-warnings --flat-playlist --playlist-end "$n" --print $'%(id)s\t%(uploader)s\t%(title)s\t%(duration_string)s' \
      "https://music.youtube.com/watch?v=$id&list=RDAMVM$id" 2>/dev/null |
    awk -F'\t' '!seen[$1]++ && $3 != "" {
      a = $2; sub(/ - Topic$/, "", a); if (a == "NA") a = ""; d = ($4 == "NA") ? "" : $4
      t = $3; gsub(/ ::: /, " : ", t); gsub(/ ::: /, " : ", a)
      print ((a == "" || index(t, a) == 1) ? t : a " — " t) " ::: " d " ::: " a " ::: " $1 }'
  exit
fi
q="$1"; n="${2:-200}"; [[ -n $q ]] || exit 1
enc=$(jq -rn --arg q "$q" '$q|@uri')
exec yt-dlp --no-warnings --flat-playlist --playlist-end "$n" \
  --print "%(title)s :::  :::  ::: %(id)s" "https://music.youtube.com/search?q=${enc}#songs" 2>/dev/null
