#!/bin/zsh
# Тесты musiCLI без сети: yt-dlp подменён заглушкой, mpv играет в никуда (--ao=null --ytdl=no).
# Запуск: zsh tests/run.zsh   (твои настоящие данные не трогаются: всё во временной папке)
ROOT=${0:A:h:h}; T=$(mktemp -d "${TMPDIR:-/tmp}/musicli-test.XXXXXX")
export MUSICLI_HOME=$T/home MUSICLI_RUN=$T/run MUSICLI_ICONS= MUSICLI_UI=$T/ui
export MUSICLI_MPV_ARGS="--ao=null --ytdl=no"
mkdir -p $T/bin $MUSICLI_UI
pass=0 fail=0
ok()  { (( pass++ )); print -r -- "  ok  $1"; }
bad() { (( fail++ )); print -r -- "  FAIL $1"; [[ -n $2 ]] && print -r -- "       $2"; }
check() { local name=$1; shift; if "$@"; then ok "$name"; else bad "$name"; fi; }
M=$ROOT/bin/musicli; FAV=$ROOT/lib/fav.sh
cleanup() { print '{"command":["quit"]}' | $ROOT/lib/ipc $MUSICLI_RUN/mpv.sock >/dev/null 2>&1; rm -rf $T; }
trap cleanup EXIT                       # KEEP=1 — оставить временную папку для разбора
[[ -n $KEEP ]] && trap "print -u2 \"оставлено: $T\"" EXIT

# заглушка yt-dlp: поиск отдаёт N треков (без исполнителя, как настоящий), скачивание создаёт файл,
# -O печатает исполнителя «Band N - Topic» и длительность; --no-simulate без -O не нужен
cat > $T/bin/yt-dlp <<'S'
#!/bin/zsh
end=30 out="" url="" pr="" dl=1
while (( $# )); do case $1 in --playlist-end) end=$2; shift;; -o) out=$2; shift;; -O) pr=1; shift;; --no-simulate) ;; -*) ;; *) url=$1;; esac; shift; done
[[ -n $pr && -z $out ]] && dl=0
if [[ $url == *music.youtube.com/search* ]]; then
  for i in {1..$end}; do printf 'Song %d :::  :::  ::: id%09d\n' $i $i; done
else id=${url##*v=}
  [[ -n $pr ]] && printf 'Band %d - Topic\t3:%02d\n' $((10#${id#id})) $((10#${id#id}))
  (( dl )) && { f=${out//\%\(id\)s/$id}; f=${f//\%\(ext\)s/m4a}; print x > $f; }
fi
S
chmod +x $T/bin/yt-dlp; export PATH=$T/bin:$PATH
line() { printf 'Song %d :::  :::  ::: id%09d' $1 $1; }

print "вкладки"
print fav > $MUSICLI_UI/mode
check "клик по своей вкладке ничего не делает" test -z "$(FZF_CLICK_HEADER_COLUMN=5 $M click)"
check "клик по «поиск»"   eval '[[ $(FZF_CLICK_HEADER_COLUMN=22 $M click) == disable-search* ]]'
print fav > $MUSICLI_UI/mode
check "клик по «история»" eval '[[ $(FZF_CLICK_HEADER_COLUMN=35 $M click) == enable-search*hist* || $(<$MUSICLI_UI/mode) == hist ]]'
print fav > $MUSICLI_UI/mode
check "клик мимо вкладок" test -z "$(FZF_CLICK_HEADER_COLUMN=60 $M click)"
print fav > $MUSICLI_UI/mode; $M next-tab >/dev/null; m1=$(<$MUSICLI_UI/mode); $M next-tab >/dev/null; m2=$(<$MUSICLI_UI/mode); $M next-tab >/dev/null; m3=$(<$MUSICLI_UI/mode)
check "Tab по кругу fav→res→hist→fav" test "$m1 $m2 $m3" = "res hist fav"
$M prev-tab >/dev/null; check "Shift-Tab назад fav→hist" test "$(<$MUSICLI_UI/mode)" = hist
check "текст запроса переносится" eval '[[ $(FZF_QUERY="abc" $M go fav >/dev/null; <$MUSICLI_UI/q) == abc ]]'

print "избранное"
$FAV toggle "$(line 1)" >/dev/null; $FAV toggle "$(line 2)" >/dev/null; sleep 0.5
check "добавлено 2"                 test $(wc -l < $MUSICLI_HOME/favorites.txt) -eq 2
check "скачано для офлайна"         test -f $MUSICLI_HOME/cache/id000000001.m4a
check "list: новые сверху, с метками" eval '[[ $($FAV list | head -1) == "♥ ⤓ "*"Song 2 "* ]]'
check "в избранном «исполнитель — название»" eval '[[ $(grep id000000002 $MUSICLI_HOME/favorites.txt) == "Band 2 — Song 2 ::: 3:02 ::: Band 2 ::: id000000002" ]]'
check "mark помечает только избранное" eval '[[ $(print -l "$(line 1)" "$(line 3)" | $FAV mark | tr "\n" "|") == "♥ Song 1"*"|Song 3"* ]]'
$FAV toggle "♥ ⤓ $(line 1)" >/dev/null
check "убрано (строка с метками понимается)" test $(wc -l < $MUSICLI_HOME/favorites.txt) -eq 1
check "файл удалён с диска"         test ! -e $MUSICLI_HOME/cache/id000000001.m4a
check "мусор не добавляется"        eval '[[ $($FAV toggle "(история пуста) ::: ") == "это не трек" ]]'
print -l "$(line 2)" "$(line 7)" "мусор" > $T/old.txt; mkdir $T/oldcache; print y > $T/oldcache/id000000007.m4a
check "import: только новые"        eval '[[ $($FAV import $T/old.txt $T/oldcache) == *"треков: 1, скопировано файлов: 1" ]]'
check "import: файл в кеше"         test -f $MUSICLI_HOME/cache/id000000007.m4a
print "Band 7 — Song 7 :::  :::  ::: id000000007" > $T/f7; grep -v id000000007 $MUSICLI_HOME/favorites.txt >> $T/f7; cp $T/f7 $MUSICLI_HOME/favorites.txt
$FAV sync >/dev/null
check "sync дописывает исполнителя старым" eval '[[ $(grep -c " ::: Band [27] ::: " $MUSICLI_HOME/favorites.txt) -eq 2 ]]'
check "имя исполнителя не дублируется" eval '[[ $(grep id000000007 $MUSICLI_HOME/favorites.txt) == "Band 7 — Song 7 ::: 3:07 ::: Band 7 ::: id000000007" ]]'

print "поиск и история"
print res > $MUSICLI_UI/mode
out=$($M search "boards")
check "200 результатов, как в ytm" test $(print -r -- "$out" | wc -l) -eq 200
check "избранное помечено в поиске" eval '[[ $(print -r -- "$out" | sed -n 2p) == "♥ Song 2"* ]]'
check "результаты в кеше"         test $(cat $MUSICLI_HOME/search/*.txt | wc -l) -eq 200
check "короткий запрос не ищет"     test -z "$(rm -f $MUSICLI_UI/cur; $M search b)"
check "история не пишется от набора" test ! -e $MUSICLI_HOME/history.txt
check "повтор запроса — из кеша"    eval '[[ $(PATH=/usr/bin:/bin $M search "boards" | wc -l) -eq 200 ]]'

print "плеер"
# мёртвый сокет от упавшего mpv не должен мешать запуску
python3 -c "import socket,sys; s=socket.socket(socket.AF_UNIX); s.bind(sys.argv[1])" $MUSICLI_RUN/mpv.sock
check "мёртвый сокет на месте"      test -S $MUSICLI_RUN/mpv.sock
$M _start-mpv
check "mpv запускается поверх мёртвого сокета" eval 'print "{\"command\":[\"get_version\"]}" | $ROOT/lib/ipc $MUSICLI_RUN/mpv.sock >/dev/null'
get() { print -r -- "{\"command\":[\"get_property\",\"$1\"]}" | $ROOT/lib/ipc $MUSICLI_RUN/mpv.sock | jq -r '.data'; }
check "ipc: код 1 без mpv"          eval '! print "{}" | $ROOT/lib/ipc $T/nope.sock'
$M enter "$(line 5)" >/dev/null
check "очередь с выбранного по кругу" test "$(get playlist-count)" = 200
check "первым — выбранный трек"     eval '[[ $(get "playlist/0/filename") == *id000000005 ]]'
check "избранное играет с диска"    eval '[[ $(get "playlist/197/filename") == $MUSICLI_HOME/cache/id000000002.m4a && $(get "playlist/2/filename") == $MUSICLI_HOME/cache/id000000007.m4a ]]'
check "Enter в поиске пишет историю" eval '[[ $(head -1 $MUSICLI_HOME/history.txt) == "boards ::: "*" ::: 200" ]]'
print -l "$(line 1)" > $T/short.txt
$ROOT/lib/play.sh "$(line 99)" $T/short.txt
check "трека нет в списке — играет он, не чужой" eval '[[ $(get playlist-count) == 1 && $(get "playlist/0/filename") == *id000000099 ]]'
print hist > $MUSICLI_UI/mode
check "Enter в истории — назад к поиску" eval '[[ $($M enter "boards  ·  200 тр. ::: boards") == disable-search*transform-query* ]]'
$M mpv set_property pause true
check "mpv: команды доходят"        test "$(get pause)" = true
check "now: что играет"             eval '[[ $($M now) == "❚❚ "* ]]'
$M stop >/dev/null; sleep 0.3
check "stop закрывает mpv"          test ! -S $MUSICLI_RUN/mpv.sock

print "\n$pass ok, $fail fail"; (( fail == 0 ))
