# musiCLI

Музыка из YouTube Music прямо в терминале: поиск, избранное с офлайн-кешем, история.
Без аккаунта, без сервера, без браузера: `mpv` + `yt-dlp` + `fzf` и немного zsh.

```
 ▶  Glory Box  (1/200)
 ━━━━━━━━━━━●──────────────────────────────  01:42 / 05:01   ♪ 70%
   1 ♥ избранное   [2 ⌕ поиск]   3 ◷ история
 ⌕ > portishead
 > ♥ ⤓ Glory Box
     Wandering Star
     Roads
```

## Установка

macOS и Linux с Homebrew — зависимости поставятся сами:

```sh
brew install ynoqpx/tap/musicli
```

Или из git:

```sh
git clone https://github.com/ynoqpx/musicli ~/.local/src/musicli
~/.local/src/musicli/install.sh
```

Установщик кладёт `musicli` в `~/.local/bin` и проверяет зависимости:
**zsh, mpv, yt-dlp, fzf ≥ 0.63, jq, curl** и JS-движок для yt-dlp (**deno**, либо node/bun).
Обновление: `git -C ~/.local/src/musicli pull`. Удаление: `install.sh --uninstall`.

Linux и macOS. На macOS включи в терминале «Option as Meta», иначе Alt-клавиши не дойдут.

## Как пользоваться

`musicli` открывает плеер. Вкладки: **Alt+1** ♥ избранное · **Alt+2** ⌕ поиск · **Alt+3** ◷ история.
Переключать можно ещё `Alt+←/→`, `Tab` или кликом по вкладке. Набранный текст переходит между вкладками:
набрал в избранном, нажал Alt+2, и тот же запрос ищется онлайн.

| клавиша | что делает |
|---|---|
| Enter / двойной клик | играть; очередь — весь список с этого трека |
| Space / Ctrl-P | пауза (Space — когда строка поиска пуста) |
| Alt+N / Alt+P | следующий / предыдущий трек |
| Ctrl-L | ♥ в избранное и скачать для офлайна (⤓); повторно — убрать |
| Ctrl-R | ↻ повтор трека |
| Shift+←/→ | перемотка ±10 с |
| Alt+↑/↓ | громкость |
| Ctrl-S | поиск заново, мимо кеша |
| Ctrl-X | стоп |
| Ctrl-Q / Esc | закрыть окно (музыка играет дальше) |

Команды для хоткеев и статус-бара:

```
musicli pause | next | prev     управление без окна
musicli now                     что играет (для waybar/polybar/tmux)
musicli stop                    остановить и закрыть фоновый mpv
musicli sync                    докачать всё избранное для офлайна
musicli import FILE [DIR]       влить избранное из файла и уже скачанные треки из DIR
musicli doctor | paths | version
```

## Как устроено

Один фоновый `mpv --idle` на пользователя, им управляют через IPC-сокет. Можно открыть сколько угодно
окон: играет одна музыка, состояние вкладок у каждого окна своё. Поиск идёт через yt-dlp по вкладке «песни» YouTube Music,
до 200 треков за раз (5–10 с, в шапке крутится индикатор). Результаты кешируются
(последние 300 запросов), повторный поиск мгновенный. В историю попадают только поиски, из которых ты что-то включал.

| где | что |
|---|---|
| `~/.local/share/musicli/favorites.txt` | избранное, строка `название ::: ::: ::: id` |
| `~/.local/share/musicli/cache/` | скачанное избранное (играет с диска, без сети) |
| `~/.local/share/musicli/history.txt`, `search/` | история и кеш поиска |
| `$XDG_RUNTIME_DIR/musicli/` | сокет mpv и состояние окон (только для тебя, 0700) |

Настройки — переменными окружения:
`MUSICLI_HOME`, `MUSICLI_RUN` (где данные), `MUSICLI_MPV_ARGS` (свои опции mpv, например `--volume=50`),
`MUSICLI_ICONS=ascii` (если терминал не рисует ♥ ⤓ ▶ ❚❚ ■ ↻ ♪ ⌕ ◷).

## Разработка

```sh
zsh tests/run.zsh      # тесты без сети: yt-dlp подменён заглушкой, mpv без звука
scripts/sandbox        # плеер на отдельных данных, твоё избранное не тронет
```

## Авторы

[ynoqpx](https://github.com/ynoqpx) и Claude (Anthropic). Лицензия MIT.

---

## English

**musiCLI** is a terminal music player for YouTube Music: search, favorites with offline cache, search history.
No account, no server: `mpv` + `yt-dlp` + `fzf` glued with zsh. The UI is in Russian.

Install: `brew install ynoqpx/tap/musicli`, or `git clone https://github.com/ynoqpx/musicli ~/.local/src/musicli && ~/.local/src/musicli/install.sh`.
Needs zsh, mpv, yt-dlp, fzf ≥ 0.63, jq, curl and deno (or node/bun) for yt-dlp. Linux and macOS.

Tabs: Alt+1 favorites, Alt+2 search, Alt+3 history (also Alt+←/→, Tab, mouse click).
Enter play, Space pause, Alt+N/P next/prev, Ctrl-L favorite + download, Ctrl-R repeat, Shift+←/→ seek,
Alt+↑/↓ volume, Ctrl-X stop, Ctrl-Q close the window (music keeps playing; `musicli stop` stops it).

Data lives in `~/.local/share/musicli`. Tests: `zsh tests/run.zsh` (offline).

Authors: [ynoqpx](https://github.com/ynoqpx) and Claude (Anthropic). MIT license.
