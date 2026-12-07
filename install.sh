#!/bin/sh
# musiCLI: установка (симлинк в ~/.local/bin) и удаление (./install.sh --uninstall).
# Данные (избранное, кеш) живут отдельно, в ~/.local/share/musicli, и при удалении не трогаются.
set -e
root=$(cd "$(dirname "$0")" && pwd)
bin="$HOME/.local/bin/musicli"

if [ "$1" = "--uninstall" ]; then
  "$root/bin/musicli" stop >/dev/null 2>&1 || true
  [ -L "$bin" ] && rm -f "$bin" && echo "удалено: $bin"
  echo "данные остались в ${XDG_DATA_HOME:-$HOME/.local/share}/musicli (удали сам, если не нужны)"
  exit 0
fi

command -v zsh >/dev/null || { echo "нужен zsh"; exit 1; }
mkdir -p "$HOME/.local/bin"
ln -sf "$root/bin/musicli" "$bin"
echo "установлено: $bin -> $root/bin/musicli"
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) echo "добавь в ~/.zshrc: export PATH=\"\$HOME/.local/bin:\$PATH\"" ;; esac
echo
if "$root/bin/musicli" doctor; then echo; echo "готово, запускай: musicli"; exit 0; fi
echo
echo "поставь недостающее:"
echo "  Arch:          sudo pacman -S zsh mpv yt-dlp fzf jq curl deno"
echo "  macOS:         brew install zsh mpv yt-dlp fzf jq curl deno"
echo "  Debian/Ubuntu: sudo apt install zsh mpv jq curl; yt-dlp, fzf (0.63+) и deno — свежие версии с их GitHub"
exit 1
