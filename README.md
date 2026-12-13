<div align="center">

# musiCLI

**YouTube Music in your terminal.** Search, favorites with an offline cache, and search history.<br>
No account, no server, no browser: just `mpv` + `yt-dlp` + `fzf` and a bit of zsh.

[![License: MIT](https://img.shields.io/badge/license-MIT-e8c66a?style=flat-square)](LICENSE)
![Version](https://img.shields.io/badge/version-0.4.0-5f8ccf?style=flat-square)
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

- **Four tabs in one window:** ♥ favorites, ◉ albums, ⌕ online search, ◷ history. Your query carries over between tabs: type in favorites, press Tab, and the same query is searched online.
- **Offline favorites.** Ctrl-L saves a track as `Artist — Title` and downloads it in the background (⤓). Downloaded tracks play from disk, no network needed.
- **Albums.** Search `@artist` (e.g. `@radiohead`) to get the artist's albums instead of a flat list of tracks. Enter opens an album and shows its tracks (Enter plays from that track to the end of the album); Esc goes back. Ctrl-L on an album keeps it in the ◉ albums tab.
- **Radio.** Ctrl-O on any track plays an endless mix of songs like it (YouTube Music's own radio). If that track is playing, it goes on and the mix follows.
- **Instant repeat searches.** Up to 200 tracks per query; the last 300 queries are cached.
- **Music keeps playing** after you close the window. One background `mpv` per user; open as many windows as you like.
- **English and Russian UI.** Press Ctrl-T to switch on the fly; the choice is remembered.
- **Works the same on macOS and Linux.** No key needs Alt/Option, so nothing to set up in Terminal, iTerm2, kitty or Ghostty.
- **Light on the battery.** An open window starts no processes while it waits: the status follows mpv's events. Playing costs about what mpv alone does.
- **Scriptable:** `musicli pause | next | prev | now` for hotkeys and status bars (waybar, polybar, tmux).
- **Small and private:** about 850 lines of zsh, no telemetry, data stays in `~/.local/share/musicli`.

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
brew install mpv yt-dlp fzf jq deno                # macOS (zsh and curl come with it)
```

Update: `brew update && brew upgrade musicli` (Homebrew), or `git -C ~/.local/src/musicli pull` (git); then `musicli stop` once to restart mpv.
Remove with `install.sh --uninstall` (your favorites stay).

## Usage

Run `musicli`. Switch tabs with **Tab / Shift-Tab** or a mouse click on the tab. The header shows what
plays: title, place in the queue, a progress bar (click it to seek), time and volume.

| key | action |
|---|---|
| `Enter` / double-click | play; the queue is the rest of the list from this track |
| `Space` | pause; while you are typing a query it types a space (after `↑`/`↓`, `Enter` or a player key it pauses again) |
| `Ctrl-P` | pause, always |
| `Shift+→` / `Shift+←` | next / previous track |
| `Shift+↑` / `Shift+↓` | volume ±5 |
| `Ctrl-F` / `Ctrl-B` | seek +10 / −10 s; or click the progress bar |
| `Ctrl-L` | ♥ add to favorites and download for offline (⤓); again to remove. On an album: keep it in the ◉ albums tab |
| `Ctrl-O` | radio: songs like the selected track, in the search tab (in history: like the playing one) |
| `Ctrl-R` | ↻ repeat the current track |
| `Ctrl-S` | in the search tab: search again, bypassing the cache |
| `Ctrl-T` | switch language: English ⇄ Russian |
| `Ctrl-X` | stop |
| `@artist` in search | the artist's albums; `Enter` on an album lists its tracks |
| `Esc` | in an open album: back to the albums; otherwise closes the window |
| `Ctrl-Q` | close the window (music keeps playing) |

No key needs Alt, so on a Mac it all works without “Use Option as Meta”. Ctrl+arrows and the F-keys are
left alone too: macOS gives them to Mission Control and the media keys. Where Alt works, the old keys still
do: `Alt+1…4` tabs, `Alt+N/P` track, `Alt+↑/↓` volume, `Alt+L` language, `Alt+R` radio.

On macOS the media keys (⏯ ⏭ ⏮), AirPods and Control Center's *Now Playing* control the player as is.
On Linux install the `mpv-mpris` plugin (`sudo pacman -S mpv-mpris`, `sudo apt install mpv-mpris`): musicli finds
and loads it by itself, then run `musicli stop` once to restart mpv. Or bind `musicli pause | next | prev` to keys.

Commands for hotkeys and status bars:

```
musicli                         open the player
musicli pause | next | prev     control playback without a window
musicli now                     current track as one line (▶ / ❚❚)
musicli radio                   after the current track, play songs like it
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
- The queue goes to mpv as one playlist file; every other command is sent one at a time, waiting for its reply.
- The window's status comes from mpv's own events (`observe_property`); fzf gets it over its `--listen` socket,
  written by zsh itself. Nothing is polled and no process is started per tick.
- A favorite is fetched once more in the background: the audio file, plus the artist and duration from the track's own page.
- History only keeps searches you actually played something from.

| path | contents |
|---|---|
| `~/.local/share/musicli/favorites.txt` | favorites, one per line: `Artist — Title ::: 3:59 ::: Artist ::: id` |
| `~/.local/share/musicli/cache/` | downloaded favorites |
| `~/.local/share/musicli/albums.txt`, `albums/` | favorite albums and the album cache (track lists) |
| `~/.local/share/musicli/history.txt`, `search/` | history and search cache |
| `$XDG_RUNTIME_DIR/musicli/` (macOS: `$TMPDIR/musicli-<uid>/`) | mpv socket and per-window state (yours only, `0700`) |

## Configuration

Everything is set with environment variables:

| variable | what it does |
|---|---|
| `MUSICLI_HOME` | data folder (default `~/.local/share/musicli`) |
| `MUSICLI_RUN` | runtime folder for sockets (default `$XDG_RUNTIME_DIR/musicli`, on macOS `$TMPDIR/musicli-<uid>`) |
| `MUSICLI_MPV_ARGS` | extra mpv options, e.g. `--volume=50` |
| `MUSICLI_ICONS=ascii` | plain ASCII if your font lacks ♥ ⤓ ▶ ❚❚ ■ ↻ ♪ ⌕ ◷ |
| `MUSICLI_LANG` | `en` or `ru`; overrides `musicli lang` and the locale |

The language is picked in this order: `MUSICLI_LANG`, then the choice saved by `musicli lang` / Ctrl-T
(in `~/.config/musicli/lang`), then the system locale (`ru_*` gives Russian). English otherwise.

## Development

```sh
zsh tests/run.zsh      # offline tests: yt-dlp is stubbed, mpv plays to nowhere
scripts/sandbox        # run the player on throwaway data, your favorites stay untouched
```

```
bin/musicli       the window (fzf) and CLI commands
lib/ytmusic.sh    search      lib/fav.sh      favorites, offline cache, artist lookup
lib/play.sh       queue       lib/ui.zsh      header (tabs, status), talking to fzf
lib/ticker.sh     the status: follows mpv's events      lib/ipc   mpv socket client in pure zsh
lib/lang.zsh      UI texts (en, ru) and language choice
```

## License

[MIT](LICENSE) © [ynoqpx](https://github.com/ynoqpx) and Claude (Anthropic).

musiCLI is not affiliated with YouTube or Google. It plays what yt-dlp can reach; respect the terms of the services you use.
