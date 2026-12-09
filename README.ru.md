<div align="center">

# musiCLI

**YouTube Music прямо в терминале.** Поиск, избранное с офлайн-кешем и история.<br>
Без аккаунта, без сервера, без браузера: только `mpv` + `yt-dlp` + `fzf` и немного zsh.

[![License: MIT](https://img.shields.io/badge/license-MIT-e8c66a?style=flat-square)](LICENSE)
![Version](https://img.shields.io/badge/version-0.1.0-5f8ccf?style=flat-square)
![Platforms](https://img.shields.io/badge/platform-Linux%20%7C%20macOS-4fb0a5?style=flat-square)
![Shell](https://img.shields.io/badge/made%20with-zsh-c4879a?style=flat-square)

[English](README.md) · **Русский**

</div>

<p align="center"><img src="assets/preview.ru.svg" alt="musiCLI: вкладка избранного" width="760"></p>

## Содержание

- [Возможности](#возможности)
- [Установка](#установка)
- [Как пользоваться](#как-пользоваться)
- [Как устроено](#как-устроено)
- [Настройки](#настройки)
- [Разработка](#разработка)
- [Лицензия](#лицензия)

## Возможности

- **Три вкладки в одном окне:** ♥ избранное, ⌕ поиск онлайн, ◷ история. Набранный текст переходит между вкладками: набрал в избранном, нажал Alt+2, и тот же запрос ищется онлайн.
- **Избранное без сети.** Ctrl-L сохраняет трек как `Исполнитель — Название` и в фоне скачивает его (⤓). Скачанное играет с диска.
- **Повторный поиск мгновенный.** До 200 треков за запрос, кешируются последние 300 запросов.
- **Музыка играет и после закрытия окна.** Один фоновый `mpv` на пользователя, окон можно открыть сколько угодно.
- **Английский и русский интерфейс.** Alt+L переключает на лету, выбор запоминается.
- **Управление из скриптов:** `musicli pause | next | prev | now` для хоткеев и статус-баров (waybar, polybar, tmux).
- **Маленький и приватный:** около 500 строк zsh, никакой телеметрии, данные лежат в `~/.local/share/musicli`.

## Установка

**Homebrew** (macOS и Linux), зависимости поставятся сами:

```sh
brew install ynoqpx/tap/musicli
```

**Из git:**

```sh
git clone https://github.com/ynoqpx/musicli ~/.local/src/musicli
~/.local/src/musicli/install.sh
```

Установщик кладёт ссылку `musicli` в `~/.local/bin` и проверяет зависимости:

| что нужно | заметки |
|---|---|
| `zsh`, `mpv`, `jq`, `curl` | из пакетного менеджера |
| `yt-dlp` | держи свежим: YouTube часто всё меняет |
| `fzf` ≥ 0.63 | в старых версиях нет того, на чём построено окно |
| `deno` (или `node` / `bun`) | JS-движок, без него yt-dlp часто не может играть YouTube |

```sh
sudo pacman -S zsh mpv yt-dlp fzf jq curl deno     # Arch
brew install zsh mpv yt-dlp fzf jq curl deno       # macOS
```

Обновление: `git -C ~/.local/src/musicli pull`. Удаление: `install.sh --uninstall` (избранное останется).

> [!TIP]
> На macOS включи в терминале **«Option как Meta»**, иначе Alt-клавиши не дойдут.

## Как пользоваться

Запуск: `musicli`. Вкладки: **Alt+1 / Alt+2 / Alt+3**, `Alt+←/→`, `Tab` или клик мышью по вкладке.

| клавиша | что делает |
|---|---|
| `Enter` / двойной клик | играть; очередь — весь список с этого трека |
| `Space` / `Ctrl-P` | пауза; пока печатаешь запрос, `Space` ставит пробел |
| `Alt+N` / `Alt+P` | следующий / предыдущий трек |
| `Ctrl-L` | ♥ в избранное и скачать для офлайна (⤓); повторно — убрать |
| `Ctrl-R` | ↻ повтор трека |
| `Shift+←/→` | перемотка ±10 с |
| `Alt+↑/↓` | громкость |
| `Ctrl-S` | искать заново, мимо кеша |
| `Alt+L` | сменить язык: русский ⇄ английский |
| `Ctrl-X` | стоп |
| `Ctrl-Q` / `Esc` | закрыть окно (музыка играет дальше) |

Команды для хоткеев и статус-бара:

```
musicli                         открыть плеер
musicli pause | next | prev     управление без окна
musicli now                     что играет, одной строкой (▶ / ❚❚)
musicli stop                    остановить музыку и закрыть фоновый mpv
musicli sync                    докачать избранное для офлайна, дописать исполнителей
musicli lang [en|ru|auto]       язык интерфейса (auto — как в системе)
musicli import FILE [DIR]       влить избранное из файла и уже скачанные треки из DIR
musicli doctor | paths | version
```

## Как устроено

```
 musicli (окно fzf) ──┐
 musicli (окно fzf) ──┼── IPC-сокет ──► mpv --idle  (один на пользователя)
 musicli pause / now ─┘                    ▲
                                           │ youtu.be/<id>  или  cache/<id>.m4a
 yt-dlp ── поиск: вкладка «песни» music.youtube.com
```

- Поиск идёт через yt-dlp по вкладке «песни» YouTube Music и занимает 5–10 с (в шапке крутится индикатор).
- Для трека из избранного в фоне делается ещё один запрос: скачивается аудио, а со страницы трека берутся исполнитель и длительность.
- В историю попадают только поиски, из которых ты что-то включал.

| где | что |
|---|---|
| `~/.local/share/musicli/favorites.txt` | избранное, строка `Исполнитель — Название ::: 3:59 ::: Исполнитель ::: id` |
| `~/.local/share/musicli/cache/` | скачанное избранное |
| `~/.local/share/musicli/history.txt`, `search/` | история и кеш поиска |
| `$XDG_RUNTIME_DIR/musicli/` | сокет mpv и состояние окон (только твоё, `0700`) |

## Настройки

Всё задаётся переменными окружения:

| переменная | что делает |
|---|---|
| `MUSICLI_HOME` | папка данных (по умолчанию `~/.local/share/musicli`) |
| `MUSICLI_RUN` | папка для сокетов (по умолчанию `$XDG_RUNTIME_DIR/musicli`) |
| `MUSICLI_MPV_ARGS` | свои опции mpv, например `--volume=50` |
| `MUSICLI_ICONS=ascii` | простые символы, если шрифт не рисует ♥ ⤓ ▶ ❚❚ ■ ↻ ♪ ⌕ ◷ |
| `MUSICLI_LANG` | `en` или `ru`; важнее `musicli lang` и локали |

Язык выбирается так: `MUSICLI_LANG`, потом выбор из `musicli lang` / Alt+L (лежит в `~/.config/musicli/lang`),
потом локаль системы (`ru_*` — русский). Иначе английский. Чтобы всегда был русский: `musicli lang ru`.

## Разработка

```sh
zsh tests/run.zsh      # тесты без сети: yt-dlp подменён заглушкой, mpv играет в никуда
scripts/sandbox        # плеер на отдельных данных, твоё избранное не тронет
```

```
bin/musicli       окно (fzf) и команды
lib/ytmusic.sh    поиск       lib/fav.sh      избранное, офлайн-кеш, исполнители
lib/play.sh       очередь     lib/status.sh   строка «сейчас играет»
lib/ticker.sh     фоновое обновление окна     lib/ipc   клиент сокета mpv на чистом zsh
lib/lang.zsh      тексты интерфейса (en, ru) и выбор языка
```

## Лицензия

[MIT](LICENSE) © [ynoqpx](https://github.com/ynoqpx) и Claude (Anthropic).

musiCLI не связан с YouTube и Google. Он играет то, до чего дотягивается yt-dlp; соблюдай правила сервисов, которыми пользуешься.
