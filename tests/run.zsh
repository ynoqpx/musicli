#!/bin/zsh
# Offline tests for musiCLI: yt-dlp is stubbed, mpv plays to nowhere (--ao=null --ytdl=no).
# Run: zsh tests/run.zsh   (your real data is never touched: everything lives in a temp folder)
ROOT=${0:A:h:h}; T=$(mktemp -d "${TMPDIR:-/tmp}/musicli-test.XXXXXX"); T=${T:A}   # macOS TMPDIR ends in “/”
export MUSICLI_HOME=$T/home MUSICLI_RUN=$T/run MUSICLI_ICONS= MUSICLI_UI=$T/ui MUSICLI_LANG=en XDG_CONFIG_HOME=$T/config
export MUSICLI_MPV_ARGS="--ao=null --ytdl=no"
mkdir -p $T/bin $MUSICLI_UI
pass=0 fail=0
zmodload zsh/datetime
ok()  { (( pass++ )); print -r -- "  ok  $1"; }
bad() { (( fail++ )); print -r -- "  FAIL $1"; [[ -n $2 ]] && print -r -- "       $2"; }
check() { local name=$1; shift; if "$@"; then ok "$name"; else bad "$name"; fi; }
M=$ROOT/bin/musicli; FAV=$ROOT/lib/fav.sh
cleanup() { print '{"command":["quit"]}' | $ROOT/lib/ipc $MUSICLI_RUN/mpv.sock >/dev/null 2>&1; [[ -n $tk ]] && kill $tk 2>/dev/null; [[ -n $KEEP ]] || rm -rf $T; }
trap cleanup EXIT                       # KEEP=1 keeps the temp folder for inspection
[[ -n $KEEP ]] && trap "cleanup; print -u2 \"kept: $T\"" EXIT

# yt-dlp stub: search returns N tracks (no artist, like the real one), a download creates a file,
# -O prints the artist “Band N - Topic” and the duration
cat > $T/bin/yt-dlp <<'S'
#!/bin/zsh
end=30 out="" url="" pr="" dl=1 js="" urls=()
while (( $# )); do case $1 in --playlist-end) end=$2; shift;; -o) out=$2; shift;; -O) pr=1; shift;; -J) js=1;; --no-simulate) ;; -*) ;; *) url=$1; urls+=$1;; esac; shift; done
if [[ -n $js && $url == */browse/MPREb_* ]]; then   # albums, one JSON line each (as yt-dlp -J with several links)
  for url in $urls; do
    n=${url: -2}; n=$((10#$n)); a="Band X - Topic"; (( n == 4 )) && a="Other"; [[ $url == *many* ]] && a="Many"; [[ $url == *rel* ]] && a="Relband - Topic"
    (( n == 3 )) && { print -r -- '{"title":"Album - Record 3","channel":"Band X - Topic","release_year":1999,"entries":[]}'; continue; }
    print -r -- "{\"id\":\"OLAK5uy_x$n\",\"original_url\":\"$url\",\"title\":\"Album - Record $n\",\"channel\":\"$a\",\"release_year\":$((2000 + n)),\"entries\":[{\"id\":\"id00000050$n\",\"title\":\"Track A$n\",\"duration\":185,\"channel\":\"$a\"},{\"id\":\"id00000060$n\",\"title\":\"Track B$n\",\"duration\":61.0}]}"
  done; exit 0
fi
[[ -n $pr && -z $out ]] && dl=0
if [[ $url == *nobody* ]]; then :           # finds nothing
elif [[ $url == *music.youtube.com/search*relband*'#artists' ]]; then   # an artist whose channel has Releases
  print https://music.youtube.com/browse/UCrelband0123456789abcde
elif [[ $url == *'#artists' ]]; then :      # no artist channel: the albums search is used
elif [[ $url == *music.youtube.com/search*many*'#albums' ]]; then   # an artist with 50 albums
  for i in {1..50}; do printf 'https://music.youtube.com/browse/MPREb_many00%02d\n' $i; done | head -$end
elif [[ $url == *music.youtube.com/search*'#albums' ]]; then   # albums: links only; 3 by “Band X”, 1 by someone else
  for i in 1 2 3 4; do print "https://music.youtube.com/browse/MPREb_alb00000$i"; done
elif [[ $url == *music.youtube.com/search* ]]; then
  for i in {1..$end}; do printf 'Song %d :::  :::  ::: id%09d\n' $i $i; done
elif [[ $url == *list=RDAMVM* ]]; then     # radio: the track itself, 20 like it, a repeat, one without an artist
  s=${${url#*v=}%%&*}; n=$((10#${s#id}))
  printf '%s\tBand %d - Topic\tSong %d\t3:%02d\n' $s $n $n $n
  for i in {301..320}; do printf 'id%09d\tBand %d\tSong %d\t4:00\n' $i $i $i; done
  printf '%s\tBand %d - Topic\tSong %d\t3:%02d\n' $s $n $n $n; printf 'id000000399\tNA\tLonely Song\tNA\n'
else id=${url##*v=}
  [[ -n $pr ]] && printf 'Band %d - Topic\t3:%02d\n' $((10#${id#id})) $((10#${id#id}))
  (( dl )) && { f=${out//\%\(id\)s/$id}; f=${f//\%\(ext\)s/m4a}; print x > $f; }
fi
S
# curl stub: YouTube Music's API. The artist page: an “Albums” shelf (2 of them, a “more” button), a “Singles”
# shelf, a “Videos” shelf; behind “more”: all 70 albums
cat > $T/bin/curl <<'S'
#!/bin/zsh
d=""; while (( $# )); do [[ $1 == --data ]] && { d=$2; shift; }; shift; done
b=$(print -r -- "$d" | jq -r .browseId)
two() { jq -cn --arg id "$1" --arg t "$2" --arg k "$3" --arg y "$4" '{musicTwoRowItemRenderer: {title: {runs: [{text: $t}]},
  subtitle: {runs: [{text: $k}, {text: " • "}, {text: $y}]}, navigationEndpoint: {browseEndpoint: {browseId: $id}}}}'; }
case $b in
  UCrelband0123456789abcde)
    jq -cn --argjson a1 "$(two MPREb_rel01 'Release 1' Album 2001)" --argjson a2 "$(two MPREb_rel02 'Release 2' Album 2002)" \
      --argjson s1 "$(two MPREb_rel71 'One Single' Single 2020)" '{header: {musicImmersiveHeaderRenderer: {title: {runs: [{text: "Relband"}]}}},
      contents: {singleColumnBrowseResultsRenderer: {tabs: [{tabRenderer: {content: {sectionListRenderer: {contents: [
        {musicCarouselShelfRenderer: {header: {musicCarouselShelfBasicHeaderRenderer: {title: {runs: [{text: "Albums"}]},
           moreContentButton: {buttonRenderer: {navigationEndpoint: {browseEndpoint: {browseId: "MPADUCrelband", params: "p1"}}}}}},
         contents: [$a1, $a2]}},
        {musicCarouselShelfRenderer: {header: {musicCarouselShelfBasicHeaderRenderer: {title: {runs: [{text: "Singles"}]}}}, contents: [$s1]}},
        {musicCarouselShelfRenderer: {header: {musicCarouselShelfBasicHeaderRenderer: {title: {runs: [{text: "Videos",
           navigationEndpoint: {browseEndpoint: {browseId: "VLOLAK5uy_videos"}}}]}}}, contents: []}}]}}}}]}}}' ;;
  MPADUCrelband)
    [[ $(print -r -- "$d" | jq -r .params) == p1 ]] || exit 22
    for i in {1..70}; do two $(printf 'MPREb_rel%02d' $i) "Release $i" Album $((2000 + i)); done | jq -cs '{contents: {singleColumnBrowseResultsRenderer:
      {tabs: [{tabRenderer: {content: {sectionListRenderer: {contents: [{gridRenderer: {items: .}}]}}}}]}}}' ;;
  *) exit 22 ;;
esac
S
chmod +x $T/bin/yt-dlp $T/bin/curl; export PATH=$T/bin:$PATH
line() { printf 'Song %d :::  :::  ::: id%09d' $1 $1; }
waitfor() { local i; for i in {1..50}; do eval "$1" 2>/dev/null && return 0; sleep 0.1; done; return 1; }   # 5 s at most

print "tabs"
print fav > $MUSICLI_UI/mode
check "clicking the current tab does nothing" test -z "$(FZF_CLICK_HEADER_COLUMN=5 $M click)"
check "click on “albums”" eval '[[ $(FZF_CLICK_HEADER_COLUMN=22 $M click) == enable-search* && $(<$MUSICLI_UI/mode) == alb ]]'
print fav > $MUSICLI_UI/mode
check "click on “search”" eval '[[ $(FZF_CLICK_HEADER_COLUMN=36 $M click) == disable-search* ]]'
print fav > $MUSICLI_UI/mode
check "click on “history”" eval '[[ $(FZF_CLICK_HEADER_COLUMN=50 $M click) == enable-search*hist* || $(<$MUSICLI_UI/mode) == hist ]]'
print fav > $MUSICLI_UI/mode
check "click outside the tabs" test -z "$(FZF_CLICK_HEADER_COLUMN=75 $M click)"
print fav > $MUSICLI_UI/mode; ms=()
for i in 1 2 3 4; do $M next-tab >/dev/null; ms+=$(<$MUSICLI_UI/mode); done
check "Tab cycles fav→alb→res→hist→fav" test "$ms" = "alb res hist fav"
$M prev-tab >/dev/null; check "Shift-Tab goes back fav→hist" test "$(<$MUSICLI_UI/mode)" = hist
check "the query carries over" eval '[[ $(FZF_QUERY="abc" $M go fav >/dev/null; <$MUSICLI_UI/q) == abc ]]'

print "favorites"
$FAV toggle "$(line 1)" >/dev/null; $FAV toggle "$(line 2)" >/dev/null
waitfor '[[ -f $MUSICLI_HOME/cache/id000000001.m4a && $(grep -c " ::: Band " $MUSICLI_HOME/favorites.txt) -eq 2 ]]'   # downloads run detached
check "2 added"                     test $(wc -l < $MUSICLI_HOME/favorites.txt) -eq 2
check "downloaded for offline"      test -f $MUSICLI_HOME/cache/id000000001.m4a
check "list: newest first, with marks" eval '[[ $($FAV list | head -1) == "♥ ⤓ "*"Song 2 "* ]]'
check "favorites show “artist — title”" eval '[[ $(grep id000000002 $MUSICLI_HOME/favorites.txt) == "Band 2 — Song 2 ::: 3:02 ::: Band 2 ::: id000000002" ]]'
check "mark tags favorites only" eval '[[ $(print -l "$(line 1)" "$(line 3)" | $FAV mark | tr "\n" "|") == "♥ Song 1"*"|Song 3"* ]]'
$FAV toggle "♥ ⤓ $(line 1)" >/dev/null
check "removed (a line with marks is understood)" test $(wc -l < $MUSICLI_HOME/favorites.txt) -eq 1
check "file deleted from disk"      test ! -e $MUSICLI_HOME/cache/id000000001.m4a
check "garbage is not added"        eval '[[ $($FAV toggle "(no history yet) ::: ") == "not a track" ]]'
print -l "$(line 2)" "$(line 7)" "garbage" > $T/old.txt; mkdir $T/oldcache; print y > $T/oldcache/id000000007.m4a
check "import: only new ones"       eval '[[ $($FAV import $T/old.txt $T/oldcache) == *"tracks added: 1, files copied: 1" ]]'
check "import: file in the cache"   test -f $MUSICLI_HOME/cache/id000000007.m4a
print "Band 7 — Song 7 :::  :::  ::: id000000007" > $T/f7; grep -v id000000007 $MUSICLI_HOME/favorites.txt >> $T/f7; cp $T/f7 $MUSICLI_HOME/favorites.txt
$FAV sync >/dev/null
check "sync fills in missing artists" eval '[[ $(grep -c " ::: Band [27] ::: " $MUSICLI_HOME/favorites.txt) -eq 2 ]]'
check "the artist is not repeated" eval '[[ $(grep id000000007 $MUSICLI_HOME/favorites.txt) == "Band 7 — Song 7 ::: 3:07 ::: Band 7 ::: id000000007" ]]'

print "search and history"
print res > $MUSICLI_UI/mode
out=$($M search "lofi")
check "200 results" test $(print -r -- "$out" | wc -l) -eq 200
check "favorites are marked in search" eval '[[ $(print -r -- "$out" | sed -n 2p) == "♥ Song 2"* ]]'
check "results are cached"        test $(cat $MUSICLI_HOME/search/*.txt | wc -l) -eq 200
check "a short query does not search" test -z "$(rm -f $MUSICLI_UI/cur; $M search b)"
check "typing alone does not write history" test ! -e $MUSICLI_HOME/history.txt
check "a repeated query comes from the cache" eval '[[ $(PATH=/usr/bin:/bin $M search "lofi" | wc -l) -eq 200 ]]'

print "albums"
print res > $MUSICLI_UI/mode; rm -f $MUSICLI_UI/msg
out=$($M search "@ band x ")
check "@artist: the artist's albums, nothing else" eval '[[ $(print -r -- "$out" | tr "\n" "|") == "◉ Record 1 — Band X · 2001 ::: 2 ::: Band X ::: album:MPREb_alb000001|◉ Record 2 — Band X · 2002 ::: 2 ::: Band X ::: album:MPREb_alb000002|" ]]'
check "@artist: album tracks are cached" eval '[[ $(head -1 $MUSICLI_HOME/albums/MPREb_alb000001.txt) == "Band X — Track A1 ::: 3:05 ::: Band X ::: id000000501" && $(tail -1 $MUSICLI_HOME/albums/MPREb_alb000001.txt) == "Band X — Track B1 ::: 1:01 ::: Band X ::: id000000601" ]]'
check "@artist: up to 60 albums, in the search order" eval '[[ $($M search "@many" | wc -l) -eq 49 && $($M search "@many" | sed -n 2p) == "◉ Record 2 — Many · 2002 ::: "* ]]'
rel=$($M search "@relband")
check "@artist: the whole discography from the artist's page" eval '[[ $(print -r -- "$rel" | wc -l) -eq 71 && ${rel%%$'"'"'\n'"'"'*} == "◉ Release 1 — Relband · 2001 :::  ::: Relband ::: album:MPREb_rel01" && $(print -r -- "$rel" | tail -1) == "◉ One Single — Relband · Single · 2020 :::  ::: Relband ::: album:MPREb_rel71" ]]'
$M enter "$(print -r -- "$rel" | sed -n 5p)" >/dev/null
check "a release opens: its tracks are read then" eval '[[ $($M list-now | head -1) == "Relband — Track A5 ::: 3:05 ::: Relband ::: id000000505" ]]'
rm -f $MUSICLI_UI/open.res
check "@x: too short, no search" test -z "$(rm -f $MUSICLI_UI/cur; $M search "@x")"
$M search "@band x" >/dev/null
alb1=$(print -r -- "$out" | head -1)
check "Enter on an album opens it" eval '[[ $($M enter "$alb1") == transform-header*reload*list-now* ]]'
list=$($M list-now)
check "the album's tracks, “back” last" eval '[[ $(print -r -- "$list" | wc -l) -eq 3 && ${list%%$'"'"'\n'"'"'*} == "Band X — Track A1 ::: "* && ${list##*$'"'"'\n'"'"'} == *" ::: back:" && $(<$MUSICLI_UI/msg) == "Record 1 — Band X · 2001 · 2 tracks" ]]'
check "the same query keeps the album open" eval '[[ $($M search "@band x" | wc -l) -eq 3 ]]'
check "Ctrl-L on an album: favorite albums" eval '$M like "$alb1" >/dev/null; [[ $(<$MUSICLI_HOME/albums.txt) == "Record 1 — Band X · 2001 ::: 2 ::: Band X ::: album:MPREb_alb000001" && $(<$MUSICLI_UI/msg) == "♥ album added"* ]]'
check "Esc leaves the album" eval '[[ $($M esc) == transform-header*list-now* && ! -e $MUSICLI_UI/open.res && $($M list-now | head -1) == "♥ ◉ Record 1"* ]]'
check "Esc elsewhere closes the window" eval '[[ $($M esc) == abort ]]'
check "Enter on “back” leaves the album" eval '$M enter "$alb1" >/dev/null; $M enter "x ::: ::: ::: back:" >/dev/null; [[ ! -e $MUSICLI_UI/open.res ]]'
print alb > $MUSICLI_UI/mode
check "albums tab: favorite albums" eval '[[ $($M list-now) == "♥ ◉ Record 1 — Band X · 2001 ::: 2 ::: Band X ::: album:MPREb_alb000001" ]]'
rm -f $MUSICLI_HOME/albums/MPREb_alb000001.txt
check "albums tab: Enter opens, clears the filter" eval '[[ $($M enter "♥ ◉ Record 1 — Band X · 2001 ::: 2 ::: Band X ::: album:MPREb_alb000001") == *clear-query*reload* ]]'
check "an album missing from the cache is read again" eval '[[ $($M list-now | head -1) == "Band X — Track A1 ::: "* ]]'
$M like "♥ ◉ Record 1 — Band X · 2001 ::: 2 ::: Band X ::: album:MPREb_alb000001" >/dev/null; rm -f $MUSICLI_UI/open.alb
check "Ctrl-L again removes it" eval '[[ ! -s $MUSICLI_HOME/albums.txt && $($M list-now) == "(no albums yet"* ]]'
check "not an album is not added" eval '[[ $($FAV album-toggle "x ::: ::: ::: id000000001") == "not an album" ]]'
check "no albums: says so" eval '[[ $(rm -f $MUSICLI_UI/open.res; print res > $MUSICLI_UI/mode; $M search "@nobody here") == "(no albums for “nobody here”"* ]]'
$M search lofi >/dev/null                # back to the track list the player tests use

print "language"
check "English by default"         eval '[[ $(MUSICLI_LANG= $M lang) == en ]]'
check "a Russian locale gives Russian" eval '[[ $(MUSICLI_LANG= LANG=ru_RU.UTF-8 LC_ALL= LC_MESSAGES= MUSICLI_LOCALE0= $M lang) == ru ]]'
MUSICLI_LANG= $M lang ru >/dev/null
check "musicli lang ru is remembered" eval '[[ $(MUSICLI_LANG= $M lang) == ru && $(MUSICLI_LANG= $FAV toggle "x ::: ") == "это не трек" ]]'
check "MUSICLI_LANG beats the saved choice" eval '[[ $($M lang) == en ]]'
print fav > $MUSICLI_UI/mode
check "Alt+L switches the language" eval '[[ $(MUSICLI_LANG= $M lang-toggle) == change-footer\(enter\ play* && $(MUSICLI_LANG= $M lang) == en ]]'
check "an unknown language is an error" eval '! $M lang de 2>/dev/null'
MUSICLI_LANG= $M lang auto >/dev/null; print res > $MUSICLI_UI/mode

print "player"
# a stale socket from a crashed mpv must not block the start
python3 -c "import socket,sys; s=socket.socket(socket.AF_UNIX); s.bind(sys.argv[1])" $MUSICLI_RUN/mpv.sock
check "stale socket is in place"    test -S $MUSICLI_RUN/mpv.sock
$M _start-mpv
check "mpv starts over a stale socket" eval 'print "{\"command\":[\"get_version\"]}" | $ROOT/lib/ipc $MUSICLI_RUN/mpv.sock >/dev/null'
check "mpv has no controlling terminal" eval '[[ $(ps -o tty= -p $(pgrep -f "input-ipc-server=$MUSICLI_RUN/mpv.sock" | head -1) | tr -d " ") == "?"* ]]'
get() { print -r -- "{\"command\":[\"get_property\",\"$1\"]}" | $ROOT/lib/ipc $MUSICLI_RUN/mpv.sock | jq -r '.data'; }
check "ipc: exit 1 without mpv"     eval '! print "{}" | $ROOT/lib/ipc $T/nope.sock'
$M enter "$(line 5)" >/dev/null
check "queue starts at the selected track and wraps" test "$(get playlist-count)" = 200
check "the selected track comes first" eval '[[ $(get "playlist/0/filename") == *id000000005 ]]'
check "favorites play from disk"    eval '[[ $(get "playlist/197/filename") == $MUSICLI_HOME/cache/id000000002.m4a && $(get "playlist/2/filename") == $MUSICLI_HOME/cache/id000000007.m4a ]]'
check "Enter in search writes history" eval '[[ $(head -1 $MUSICLI_HOME/history.txt) == "lofi ::: "*" ::: 200" ]]'
print -rl -- MPREb_alb000002 "Record 2" > $MUSICLI_UI/open.res
FZF_SOCK= $M enter "Band X — Track B2 :::  ::: Band X ::: id000000602" >/dev/null
check "a track of an open album plays the album" eval '[[ $(get playlist-count) == 2 && $(get "playlist/0/filename") == *id000000602 && $(get "playlist/1/filename") == *id000000502 ]]'
rm -f $MUSICLI_UI/open.res
print -l "$(line 1)" > $T/short.txt
$ROOT/lib/play.sh "$(line 99)" $T/short.txt
check "a track missing from the list plays itself, not another" eval '[[ $(get playlist-count) == 1 && $(get "playlist/0/filename") == *id000000099 ]]'
print hist > $MUSICLI_UI/mode
check "Enter in history goes back to search" eval '[[ $($M enter "lofi  ·  200 tracks ::: lofi") == disable-search*transform-query* ]]'
print 1 > $MUSICLI_UI/typing     # what the change binding does on an edit of the query
check "Space while typing types a space" eval '[[ $(FZF_QUERY=abc $M space) == "put( )" ]]'
$M mpv set_property pause false
print 0 > $MUSICLI_UI/typing     # what the up/down bindings do
check "Space in the list pauses"    eval '[[ -z $(FZF_QUERY=abc $M space) && $(get pause) == true ]]'
print 1 > $MUSICLI_UI/typing; FZF_SOCK=x $M enter "$(line 5)" >/dev/null; sleep 0.3
check "Space after Enter pauses"    eval '[[ $(<$MUSICLI_UI/typing) == 0 && -z $(FZF_QUERY=abc $M space) && $(get pause) == true ]]'
print 1 > $MUSICLI_UI/typing
check "Space with an empty query pauses" eval '[[ -z $(FZF_QUERY= $M space) && $(get pause) == false ]]'
check "the queue goes to mpv as one playlist file" eval '[[ $(grep -c "^#EXTINF:-1,Song " $MUSICLI_RUN/queue.m3u) -eq 200 && -z $(ls $MUSICLI_RUN/queue.*.m3u* 2>/dev/null) ]]'

# the bug that heated Macs: a batch of commands must not deadlock mpv (its replies overflow the 8 KB
# macOS socket buffer, mpv spins at 100% CPU). 500 commands in one go: all answered, quickly
typeset -F t0=$EPOCHREALTIME
n=$(for i in {1..500}; do print '{"command":["get_property","volume"]}'; done | $ROOT/lib/ipc $MUSICLI_RUN/mpv.sock | grep -c '"error":"success"')
check "ipc: 500 commands, no deadlock" eval "(( n == 500 && EPOCHREALTIME - t0 < 5 ))"
mpvpid=$(pgrep -f "input-ipc-server=$MUSICLI_RUN/mpv.sock" | head -1)
cpu() { ps -o time= -p $mpvpid | awk '{n=split($1,a,":"); s=0; for(i=1;i<=n;i++) s=s*60+a[i]; print s}'; }  # macOS m:ss.cc, Linux hh:mm:ss
c0=$(cpu); sleep 3; c1=$(cpu)
check "mpv stays cool after a 200-track queue" eval "(( c1 - c0 < 2 ))"
check "ipc: exit 2 when nobody listens" eval 'print "{}" | $ROOT/lib/ipc $T/nope.sock; (( $? == 2 ))'

# the window's status: a real playing source (a sine from lavfi), the ticker keeps $U/status current
print -r -- 100 > $MUSICLI_UI/cols
print '{"command":["loadfile","av://lavfi:sine=frequency=440:duration=600"]}' | $ROOT/lib/ipc $MUSICLI_RUN/mpv.sock >/dev/null
$M mpv set_property pause false
$ROOT/lib/ticker.sh $$ $MUSICLI_UI </dev/null >/dev/null 2>&1 &!; tk=$!
waitfor '[[ $(<$MUSICLI_UI/status 2>/dev/null) == "▶  "*$'"'"'\n'"'"'*" / "* ]]'
check "ticker: status shows ▶, the title and a progress bar" eval '[[ $(<$MUSICLI_UI/status) == "▶  "*$'"'"'\n'"'"'*"●"*"/"*"♪ "* ]]'
$M mpv set_property pause true
check "ticker: a pause shows at once" waitfor '[[ $(head -1 $MUSICLI_UI/status) == "❚❚  "* ]]'
sleep 1; kids=$(pgrep -P $tk | wc -l | tr -d " ")
check "ticker: starts nothing while paused (just its jq)" test "$kids" -le 1
read -r bw < $MUSICLI_UI/barw
FZF_CLICK_HEADER_LINE=3 FZF_CLICK_HEADER_COLUMN=$(( bw / 2 + 1 )) $M click
check "a click on the bar seeks there" eval '(( $(get percent-pos | cut -d. -f1) >= 45 && $(get percent-pos | cut -d. -f1) <= 55 ))'
kill $tk 2>/dev/null; tk=""
$M mpv set_property pause true
check "mpv: commands get through"   test "$(get pause)" = true
check "now: what is playing"        eval '[[ $($M now) == "❚❚ "* ]]'
# fzf leaves raw mode if a key's command runs over 1 s, then keys echo over the UI (macOS: mpv is slow
# to answer while it opens a stream), so Enter and player keys must return fast even when mpv hangs
python3 -c "import socket,sys,time; s=socket.socket(socket.AF_UNIX); s.bind(sys.argv[1]); s.listen(); c=s.accept(); time.sleep(10)" $T/slow.sock &
slowpid=$!; sleep 0.3; print res > $MUSICLI_UI/mode
typeset -F t0=$EPOCHREALTIME
MUSICLI_SOCK=$T/slow.sock FZF_SOCK=x $M enter "$(line 5)" >/dev/null
check "Enter returns fast while mpv hangs" eval "(( EPOCHREALTIME - t0 < 1 ))"
t0=$EPOCHREALTIME; MUSICLI_SOCK=$T/slow.sock FZF_SOCK=x $M mpv seek 10
check "player keys return fast while mpv hangs" eval "(( EPOCHREALTIME - t0 < 1 ))"
kill $slowpid 2>/dev/null

print "radio"
r1=$($ROOT/lib/ytmusic.sh --radio id000000005)
check "radio: “artist — title”, the track first, no repeats" eval '[[ ${r1%%$'"'"'\n'"'"'*} == "Band 5 — Song 5 ::: 3:05 ::: Band 5 ::: id000000005" && $(print -r -- "$r1" | grep -c id000000005) -eq 1 && $(print -r -- "$r1" | wc -l) -eq 22 ]]'
check "radio: no artist, no “NA”" eval '[[ $(print -r -- "$r1" | tail -1) == "Lonely Song :::  :::  ::: id000000399" ]]'
python3 -c "import wave,sys; w=wave.open(sys.argv[1],'wb'); w.setnchannels(1); w.setsampwidth(1); w.setframerate(8000); w.writeframes(bytes([128])*8000*60)" $T/id000000005.wav
print -r -- "{\"command\":[\"loadfile\",\"$T/id000000005.wav\"]}" | $ROOT/lib/ipc $MUSICLI_RUN/mpv.sock >/dev/null
$M mpv set_property pause false; waitfor '[[ $(get path) == *id000000005.wav ]]'
print fav > $MUSICLI_UI/mode; rm -f $MUSICLI_UI/hold
out=$(FZF_SOCK=x FZF_QUERY=abc $M ui-radio "♥ ⤓ $(line 5)")
check "Ctrl-O: to the search tab, query cleared, the radio loads" eval '[[ $out == disable-search*change-query\(\)*reload\(*radio-list\) && $(<$MUSICLI_UI/mode) == res && -e $MUSICLI_UI/hold ]]'
list=$($M radio-list)
check "the radio shows in the list" eval '[[ $(print -r -- "$list" | wc -l) -eq 22 && ${list%%$'"'"'\n'"'"'*} == *"Band 5 — Song 5 ::: "* && $(<$MUSICLI_UI/msg) == "radio: "*" · 22 tracks" ]]'
waitfor '(( $(get playlist-count) == 22 ))'
check "the playing track goes on, the radio is queued after it" eval '[[ $(get path) == *id000000005.wav && $(get playlist-pos) == 0 && $(get playlist-count) == 22 && $(get "playlist/1/filename") == *id000000301 ]]'
check "radio writes no history" eval '[[ -z $(<$MUSICLI_UI/curq) ]]'
out=$($M radio)
check "musicli radio: the playing track's radio" eval '[[ $out == "radio: "*" · 22 tracks" && $(get path) == *id000000005.wav && $(get playlist-count) == 22 ]]'
$M stop >/dev/null; sleep 0.3
check "stop quits mpv"              test ! -S $MUSICLI_RUN/mpv.sock
print hist > $MUSICLI_UI/mode
check "Ctrl-O in history with nothing playing says so" eval '[[ $($M ui-radio "lofi ::: lofi") == "transform-header("* && $(<$MUSICLI_UI/msg) == "radio: nothing plays"* ]]'

print "\n$pass ok, $fail fail"; (( fail == 0 ))
