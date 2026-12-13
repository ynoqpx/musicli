#!/bin/zsh
# YouTube Music via yt-dlp.
#   ytmusic.sh "query" [N]       song search (the “songs” tab) → lines "title :::  :::  ::: id"
#   ytmusic.sh --radio ID [N]    the track's radio (YouTube Music's own endless mix of similar songs, the
#                                track itself first) → lines "Artist — Title ::: 3:59 ::: Artist ::: id"
#   ytmusic.sh --albums "artist" DIR [N]   the artist's albums (YouTube Music's “albums” tab) → lines
#                                "Album — Artist · 1986 ::: 8 ::: Artist ::: album:ID"; each album's
#                                tracks are saved to DIR/ID.txt (lines as for the radio)
#   ytmusic.sh --album ID DIR    one album: its tracks to DIR/ID.txt, prints its album line
: ${MUSICLI_ROOT:=${0:A:h:h}}; . "$MUSICLI_ROOT/lib/env.zsh"
if [[ $1 == --album ]]; then
  id="$2" dir="$3"; [[ $id =~ '^[A-Za-z0-9_-]{8,}$' && -n $dir ]] || exit 1
  mkdir -p "$dir"
  case $id in MPREb_*) url="https://music.youtube.com/browse/$id";; *) url="https://music.youtube.com/playlist?list=$id";; esac
  # one flat request: the album's title, artist and its track list (yt-dlp turns MPREb_ into the OLAK5uy_ playlist)
  js=$(yt-dlp --no-warnings --flat-playlist -J "$url" 2>/dev/null) || exit 1
  ja='def clean: tostring | gsub(" ::: "; " : ") | gsub("[\t\r\n]"; " ");
      def art: tostring | sub(" - Topic$"; "") | clean;
      def ok: . != null and . != "" and . != "NA";
      ([.artists[0]?, .artist, .channel, .uploader, .entries[0].channel?, .entries[0].uploader?] | map(select(ok)) | first // "" | art) as $a'
  tr=$(print -r -- "$js" | jq -r "$ja"' | .entries[]? | select(.id | ok) | (.title // "" | clean) as $t
      | ([.artists[0]?, .channel, .uploader] | map(select(ok)) | first // $a | art) as $ta
      | (if .duration then "\((.duration / 60 | floor)):\(.duration % 60 | floor | tostring | if length < 2 then "0" + . else . end)" else "" end) as $d
      | "\(if $ta == "" or ($t | startswith($ta)) then $t else "\($ta) — \($t)" end) ::: \($d) ::: \($ta) ::: \(.id)"') || exit 1
  [[ -n $tr ]] || exit 1
  print -r -- "$tr" > "$dir/$id.txt.$$" && mv -f "$dir/$id.txt.$$" "$dir/$id.txt"
  print -r -- "$js" | jq -r --arg id "$id" --argjson n $(print -r -- "$tr" | wc -l) "$ja"' |
      (.title // "?" | clean | sub("^Album - "; "")) as $t | (.release_year // "" | tostring) as $y
      | "\($t)\(if $a != "" then " — " + $a else "" end)\(if $y != "" then " · " + $y else "" end) ::: \($n) ::: \($a) ::: album:\($id)"'
  exit
fi
if [[ $1 == --albums ]]; then
  q="$2" dir="$3" n="${4:-30}"; [[ -n $q && -n $dir ]] || exit 1
  enc=$(jq -rn --arg q "$q" '$q|@uri')
  # the search gives only links (no titles): each album is read on its own, 6 at a time
  ids=( ${(f)"$(yt-dlp --no-warnings --flat-playlist --playlist-end "$n" --print '%(url)s' \
      "https://music.youtube.com/search?q=${enc}#albums" 2>/dev/null |
      sed -nE 's#.*(/browse/|[?&]list=)([A-Za-z0-9_-]+).*#\2#p' | awk '!seen[$0]++')"} )
  (( $#ids )) || exit 1
  tmp=$(mktemp -d "$MUSICLI_RUN/albums.XXXXXX") || exit 1
  i=0; for id in $ids; do (( i++ ))
    "${0:A}" --album "$id" "$dir" > "$tmp/$i" 2>/dev/null &
    (( i % 6 )) || wait
  done; wait
  out=$(for (( k=1; k<=i; k++ )); do [[ -s $tmp/$k ]] && print -r -- "$(<$tmp/$k)"; done); rm -rf -- "$tmp"
  [[ -n $out ]] || exit 1
  # the artist's own albums first; if none match the query (a typo, another spelling), all of them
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
