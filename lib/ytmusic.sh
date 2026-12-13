#!/bin/zsh
# YouTube Music via yt-dlp.
#   ytmusic.sh "query" [N]       song search (the “songs” tab) → lines "title :::  :::  ::: id"
#   ytmusic.sh --radio ID [N]    the track's radio (YouTube Music's own endless mix of similar songs, the
#                                track itself first) → lines "Artist — Title ::: 3:59 ::: Artist ::: id"
#   ytmusic.sh --albums "artist" DIR [N]   the artist's albums and singles (their YouTube Music page, else the albums search) → lines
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
# YouTube Music's own API (what its web page calls): $1 = browseId, $2 = params → the page as JSON
ytm_browse() {
  curl -fsS -m 20 'https://music.youtube.com/youtubei/v1/browse?prettyPrint=false' \
    -H 'Content-Type: application/json' -H 'Origin: https://music.youtube.com' -H 'Referer: https://music.youtube.com/' \
    --data "$(jq -cn --arg b "$1" --arg p "$2" '{context: {client: {clientName: "WEB_REMIX", clientVersion: "1.20251201.01.00", hl: "en"}},
      browseId: $b} + (if $p != "" then {params: $p} else {} end)')" 2>/dev/null
}
# albums and singles on a page: [{id, t: title, k: Album | Single | EP, y: year}]
ITEMS='[.. | .musicTwoRowItemRenderer? | select(.) | select(.navigationEndpoint.browseEndpoint.browseId? // "" | startswith("MPREb_"))
  | {id: .navigationEndpoint.browseEndpoint.browseId, t: (.title.runs[0].text // "?"),
     k: ([.subtitle.runs[]?.text] | first // "" | if test("^[0-9]{4}$") then "" else . end),
     y: ([.subtitle.runs[]?.text | select(test("^[0-9]{4}$"))] | last // "")}]'
# the “more” button of every shelf that holds albums → lines "browseId<TAB>params"
MORE='.. | .musicCarouselShelfRenderer? | select(.)
  | select([.contents[]?.musicTwoRowItemRenderer?.navigationEndpoint.browseEndpoint.browseId? // "" | startswith("MPREb_")] | any)
  | .header.musicCarouselShelfBasicHeaderRenderer | (.moreContentButton.buttonRenderer.navigationEndpoint.browseEndpoint? // .title.runs[0].navigationEndpoint.browseEndpoint?)
  | select(.browseId?) | "\(.browseId)\t\(.params // "")"'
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
  # 1) the whole discography: the artist (the first “artists” result) → their YouTube Music page, the way
  #    the browser asks for it (curl, no yt-dlp per album): the shelves of albums and singles, and the
  #    full list behind each shelf's “more” button. Tracks are read when an album opens.
  ch=$(yt-dlp --no-warnings --flat-playlist --playlist-end 3 --print '%(url)s' \
      "https://music.youtube.com/search?q=${enc}#artists" 2>/dev/null |
      sed -nE 's#.*/(browse|channel)/(UC[A-Za-z0-9_-]{22}).*#\2#p' | head -1)
  if [[ -n $ch ]] && (( $+commands[curl] )) && page=$(ytm_browse "$ch") && [[ -n $page ]]; then
    a=$(print -r -- "$page" | jq -r '[.. | (.musicImmersiveHeaderRenderer?, .musicVisualHeaderRenderer?) | select(.) | .title.runs[0].text] | first // ""')
    [[ -n $a ]] || a=$q
    all=$(print -r -- "$page" | jq -c "$ITEMS")
    for more in ${(f)"$(print -r -- "$page" | jq -r "$MORE")"}; do
      pg=$(ytm_browse "${more%%$'\t'*}" "${more#*$'\t'}") || continue
      all+=$'\n'$(print -r -- "$pg" | jq -c "$ITEMS")
    done
    # the full lists first (in the order of the shelves), then whatever was only on the page itself
    out=$(print -r -- "$all" | jq -rs --arg a "$a" '
      def clean: tostring | gsub(" ::: "; " : ") | gsub("[\t\r\n]"; " ");
      [.[1:][], .[0]] | add // [] | reduce .[] as $i ([]; if any(.[]; .id == $i.id) then . else . + [$i] end) | .[]
      | "\(.t | clean) — \($a | clean)\(if .k != "" and .k != "Album" then " · " + .k else "" end)\(if .y != "" then " · " + .y else "" end) :::  ::: \($a | clean) ::: album:\(.id)"')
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
