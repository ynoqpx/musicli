<div align="center">

# musiCLI

**YouTube Music in your terminal.** Search, favorites with an offline cache, and search history.<br>
No account, no server, no browser: just `mpv` + `yt-dlp` + `fzf` and a bit of zsh.

[![License: MIT](https://img.shields.io/badge/license-MIT-e8c66a?style=flat-square)](LICENSE)
![Version](https://img.shields.io/badge/version-0.1.0-5f8ccf?style=flat-square)
![Platforms](https://img.shields.io/badge/platform-Linux%20%7C%20macOS-4fb0a5?style=flat-square)
![Shell](https://img.shields.io/badge/made%20with-zsh-c4879a?style=flat-square)

**English** · [Русский](README.ru.md)

</div>

<p align="center"><img src="assets/preview.svg" alt="musiCLI: favorites tab" width="760"></p>

## Contents

- [Features](#features)
- [Install](#install)
- [Usage](#usage)
- [How it works](#how-it-works)
- [Configuration](#configuration)
- [Development](#development)
- [License](#license)

## Features

- **Three tabs in one window:** ♥ favorites, ⌕ online search, ◷ history. Your query carries over between tabs: type in favorites, press Alt+2, and the same query is searched online.
- **Offline favorites.** Ctrl-L saves a track as `Artist — Title` and downloads it in the background (⤓). Downloaded tracks play from disk, no network needed.
- **Instant repeat searches.** Up to 200 tracks per query; the last 300 queries are cached.
- **Music keeps playing** after you close the window. One background `mpv` per user; open as many windows as you like.
- **English and Russian UI.** Press Alt+L to switch on the fly; the choice is remembered.
- **Scriptable:** `musicli pause | next | prev | now` for hotkeys and status bars (waybar, polybar, tmux).
- **Small and private:** about 500 lines of zsh, no telemetry, data stays in `~/.local/share/musicli`.

## Install

**Homebrew** (macOS and Linux), dependencies included:

```sh
brew install ynoqpx/tap/musicli
```

**From git:**

```sh
git clone https://github.com/ynoqpx/musicli ~/.local/src/musicli
~/.local/src/musicli/install.sh
```

The installer links `musicli` into `~/.local/bin` and checks dependencies:

| needs | notes |
|---|---|
| `zsh`, `mpv`, `jq`, `curl` | from your package manager |
| `yt-dlp` | keep it fresh: YouTube changes often |
| `fzf` ≥ 0.63 | older versions lack the features the UI uses |
| `deno` (or `node` / `bun`) | JS runtime yt-dlp needs to play YouTube |

```sh
sudo pacman -S zsh mpv yt-dlp fzf jq curl deno     # Arch
brew install zsh mpv yt-dlp fzf jq curl deno       # macOS
```

Update with `git -C ~/.local/src/musicli pull`, remove with `install.sh --uninstall` (your favorites stay).

> [!TIP]
> On macOS, turn on **“Use Option as Meta key”** in your terminal, otherwise Alt shortcuts won't work.

## Usage

Run `musicli`. Switch tabs with **Alt+1 / Alt+2 / Alt+3**, `Alt+←/→`, `Tab`, or a mouse click on the tab.

| key | action |
|---|---|
| `Enter` / double-click | play; the queue is the rest of the list from this track |
| `Space` / `Ctrl-P` | pause; while you are typing a query, `Space` types a space |
| `Alt+N` / `Alt+P` | next / previous track |
| `Ctrl-L` | ♥ add to favorites and download for offline (⤓); again to remove |
| `Ctrl-R` | ↻ repeat the current track |
| `Shift+←/→` | seek ±10 s |
| `Alt+↑/↓` | volume |
| `Ctrl-S` | search again, bypassing the cache |
| `Alt+L` | switch language: English ⇄ Russian |
| `Ctrl-X` | stop |
| `Ctrl-Q` / `Esc` | close the window (music keeps playing) |

Commands for hotkeys and status bars:

```
musicli                         open the player
musicli pause | next | prev     control playback without a window
musicli now                     current track as one line (▶ / ❚❚)
musicli stop                    stop music and quit the background mpv
musicli sync                    download all favorites for offline, fill in missing artists
musicli lang [en|ru|auto]       interface language (auto = follow the system locale)
musicli import FILE [DIR]       merge favorites from a file, plus downloaded tracks from DIR
musicli doctor | paths | version
```

## How it works

```
 musicli (fzf window) ──┐
 musicli (fzf window) ──┼── IPC socket ──► mpv --idle  (one per user)
 musicli pause / now ───┘                     ▲
                                              │ youtu.be/<id>  or  cache/<id>.m4a
 yt-dlp ── search: music.youtube.com “songs” ─┘
```

- Search goes through yt-dlp on YouTube Music's *songs* tab and takes 5–10 s (a spinner runs in the header).
- A favorite is fetched once more in the background: the audio file, plus the artist and duration from the track's own page.
- History only keeps searches you actually played something from.

| path | contents |
|---|---|
| `~/.local/share/musicli/favorites.txt` | favorites, one per line: `Artist — Title ::: 3:59 ::: Artist ::: id` |
| `~/.local/share/musicli/cache/` | downloaded favorites |
| `~/.local/share/musicli/history.txt`, `search/` | history and search cache |
| `$XDG_RUNTIME_DIR/musicli/` | mpv socket and per-window state (yours only, `0700`) |

## Configuration

Everything is set with environment variables:

| variable | what it does |
|---|---|
| `MUSICLI_HOME` | data folder (default `~/.local/share/musicli`) |
| `MUSICLI_RUN` | runtime folder for sockets (default `$XDG_RUNTIME_DIR/musicli`) |
| `MUSICLI_MPV_ARGS` | extra mpv options, e.g. `--volume=50` |
| `MUSICLI_ICONS=ascii` | plain ASCII if your font lacks ♥ ⤓ ▶ ❚❚ ■ ↻ ♪ ⌕ ◷ |
| `MUSICLI_LANG` | `en` or `ru`; overrides `musicli lang` and the locale |

The language is picked in this order: `MUSICLI_LANG`, then the choice saved by `musicli lang` / Alt+L
(in `~/.config/musicli/lang`), then the system locale (`ru_*` gives Russian). English otherwise.

## Development

```sh
zsh tests/run.zsh      # offline tests: yt-dlp is stubbed, mpv plays to nowhere
scripts/sandbox        # run the player on throwaway data, your favorites stay untouched
```

```
bin/musicli       the window (fzf) and CLI commands
lib/ytmusic.sh    search      lib/fav.sh      favorites, offline cache, artist lookup
lib/play.sh       queue       lib/status.sh   now-playing line
lib/ticker.sh     background refresh          lib/ipc   mpv socket client in pure zsh
lib/lang.zsh      UI texts (en, ru) and language choice
```

## License

[MIT](LICENSE) © [ynoqpx](https://github.com/ynoqpx) and Claude (Anthropic).

musiCLI is not affiliated with YouTube or Google. It plays what yt-dlp can reach; respect the terms of the services you use.
