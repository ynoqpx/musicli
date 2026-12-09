#!/bin/zsh
# Song search on YouTube Music via yt-dlp (the “songs” tab of music.youtube.com).
#   ytmusic.sh "query" [N]  → lines "title :::  :::  ::: id"
: ${MUSICLI_ROOT:=${0:A:h:h}}; . "$MUSICLI_ROOT/lib/env.zsh"
q="$1"; n="${2:-200}"; [[ -n $q ]] || exit 1
enc=$(jq -rn --arg q "$q" '$q|@uri')
exec yt-dlp --no-warnings --flat-playlist --playlist-end "$n" \
  --print "%(title)s :::  :::  ::: %(id)s" "https://music.youtube.com/search?q=${enc}#songs" 2>/dev/null
