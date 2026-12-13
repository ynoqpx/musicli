#!/bin/zsh
# YouTube Music via yt-dlp.
#   ytmusic.sh "query" [N]       song search (the “songs” tab) → lines "title :::  :::  ::: id"
#   ytmusic.sh --radio ID [N]    the track's radio (YouTube Music's own endless mix of similar songs, the
#                                track itself first) → lines "Artist — Title ::: 3:59 ::: Artist ::: id"
#   ytmusic.sh --albums "artist" DIR [N]   the artist's albums (the Releases of their channel, else the albums search) → lines
#                                "Album — Artist · 1986 ::: 8 ::: Artist ::: album:ID"; albums found by
#                                the search also get their tracks saved to DIR/ID.txt (lines as for the radio)
#   ytmusic.sh --album ID DIR    one album: its tracks to DIR/ID.txt, prints its album line
: ${MUSICLI_ROOT:=${0:A:h:h}}; . "$MUSICLI_ROOT/lib/env.zsh"
# one album per yt-dlp -J line (stdin) → its tracks to $1/ID.txt, its album line to stdout. ID is the one the
# album was asked for (MPREb_… from the search, kept in original_url), so favorites and the cache keep it.
JA='def clean: tostring | gsub(" ::: "; " : ") | gsub("[\t\r\n]"; " ");
  def art: tostring | sub(" - Topic$"; "") | clean;
  def ok: . != null and . != "" and . != "NA";
  ([.artists[0]?, .artist, .channel, .uploader, .entries[0].channel?, .entries[0].uploader?] | map(select(ok)) | first // "" | art) as $a
  | [ .entries[]? | select(.id | ok) | (.title // "" | clean) as $t
      | ([.artists[0]?, .channel, .uploader] | map(select(ok)) | first // $a | art) as $ta
      | (if .duration then "\((.duration / 60 | floor)):\(.duration % 60 | floor | tostring | if length < 2 then "0" + . else . end)" else "" end) as $d
      | "\(if $ta == "" or ($t | startswith($ta)) then $t else "\($ta) — \($t)" end) ::: \($d) ::: \($ta) ::: \(.id)" ] as $tr
  | ((try (.original_url | capture("(/browse/|[?&]list=)(?<i>[A-Za-z0-9_-]+)").i) catch null) // .id // "") as $id
  | (.title // "?" | clean | sub("^Album - "; "")) as $t | (.release_year // "" | tostring) as $y
  | "\($id)\t\($t)\(if $a != "" then " — " + $a else "" end)\(if $y != "" then " · " + $y else "" end) ::: \($tr | length) ::: \($a) ::: album:\($id)", $tr[]'
album_js() {
  local l out id; local -a ls
  while IFS= read -r l; do
    out=$(print -r -- "$l" | jq -r "$JA" 2>/dev/null) || continue
    ls=("${(@f)out}"); id=${ls[1]%%$'\t'*}
    (( $#ls > 1 )) && [[ $id =~ '^[A-Za-z0-9_-]{8,}$' ]] || continue
    print -rl -- "${(@)ls[2,-1]}" > "$1/$id.txt.$$" && mv -f "$1/$id.txt.$$" "$1/$id.txt"
    print -r -- "${ls[1]#*$'\t'}"
  done
}
album_url() { case $1 in MPREb_*) REPLY="https://music.youtube.com/browse/$1";; *) REPLY="https://music.youtube.com/playlist?list=$1";; esac; }
if [[ $1 == --album ]]; then
  id="$2" dir="$3"; [[ $id =~ '^[A-Za-z0-9_-]{8,}$' && -n $dir ]] || exit 1
  mkdir -p "$dir"; album_url "$id"
  # one flat request: the album's title, artist and its track list (yt-dlp turns MPREb_ into the OLAK5uy_ playlist)
  out=$(yt-dlp --no-warnings --flat-playlist -J "$REPLY" 2>/dev/null | album_js "$dir")
  [[ -n $out ]] && print -r -- "$out"
  exit
fi
if [[ $1 == --albums ]]; then
  q="$2" dir="$3" n="${4:-60}"; [[ -n $q && -n $dir ]] || exit 1
  mkdir -p "$dir"; enc=$(jq -rn --arg q "$q" '$q|@uri')
  # 1) the whole discography: the artist's channel (the first “artists” result), its Releases tab, newest
  #    first. One request lists every album and single with its title; the tracks are read when one opens.
  ch=$(yt-dlp --no-warnings --flat-playlist --playlist-end 3 --print '%(url)s' \
      "https://music.youtube.com/search?q=${enc}#artists" 2>/dev/null |
      sed -nE 's#.*/(browse|channel)/(UC[A-Za-z0-9_-]{22}).*#\2#p' | head -1)
  if [[ -n $ch ]]; then
    out=$(yt-dlp --no-warnings --flat-playlist --playlist-end 300 \
        --print $'%(id)s\t%(title)s\t%(playlist_channel,playlist_uploader,channel,uploader)s' \
        "https://www.youtube.com/channel/$ch/releases" 2>/dev/null |
      Q="$q" awk -F'\t' '$1 ~ /^[A-Za-z0-9_-]+$/ && length($1) >= 8 && $2 != "" && $2 != "NA" && !seen[$1]++ {
        a = $3; sub(/ - Topic$/, "", a); if (a == "NA" || a == "") a = ENVIRON["Q"]
        t = $2; gsub(/ ::: /, " : ", t); gsub(/ ::: /, " : ", a)
        print t " — " a " :::  ::: " a " ::: album:" $1 }')
    [[ -n $out ]] && { print -r -- "$out"; exit; }
  fi
  # 2) otherwise the albums search (YouTube gives about 25 there):
  # the search gives only links (no titles), so every album is read: P yt-dlp at once, each reads its
  # share of the list in one run (one start, not one per album); the shares keep the search order
  ids=( ${(f)"$(yt-dlp --no-warnings --flat-playlist --playlist-end "$n" --print '%(url)s' \
      "https://music.youtube.com/search?q=${enc}#albums" 2>/dev/null |
      sed -nE 's#.*(/browse/|[?&]list=)([A-Za-z0-9_-]+).*#\2#p' | awk '!seen[$0]++')"} )
  (( $#ids )) || exit 1
  tmp=$(mktemp -d "$MUSICLI_RUN/albums.XXXXXX") || exit 1
  P=12; per=$(( ($#ids + P - 1) / P )); k=0
  for (( i=1; i<=$#ids; i+=per )); do (( k++ ))
    urls=(); for id in "${(@)ids[i,i+per-1]}"; do album_url "$id"; urls+=("$REPLY"); done
    yt-dlp -i --no-warnings --flat-playlist -J "${urls[@]}" 2>/dev/null | album_js "$dir" > "$tmp/$k" &
  done; wait
  out=$(for (( j=1; j<=k; j++ )); do [[ -s $tmp/$j ]] && print -r -- "$(<$tmp/$j)"; done); rm -rf -- "$tmp"
  [[ -n $out ]] || exit 1
  # the artist's own albums; if none match the query (a typo, another spelling), all of them
  mine=$(print -r -- "$out" | Q="$q" awk -F' ::: ' 'index(tolower($3), tolower(ENVIRON["Q"]))')
  print -r -- "${mine:-$out}"
  exit
fi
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
