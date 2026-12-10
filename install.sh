#!/bin/sh
# musiCLI installer: links bin/musicli into ~/.local/bin; `./install.sh --uninstall` removes the link.
# Your data (favorites, offline cache) lives in ~/.local/share/musicli and is never touched here.
set -e
root=$(cd "$(dirname "$0")" && pwd)
bin="$HOME/.local/bin/musicli"

# messages: Russian if MUSICLI_LANG=ru or the system locale is Russian, English otherwise
lang=${MUSICLI_LANG:-$(cat "${XDG_CONFIG_HOME:-$HOME/.config}/musicli/lang" 2>/dev/null || true)}
case $lang in en|ru) ;; *) case ${LC_ALL:-${LC_MESSAGES:-$LANG}} in ru*) lang=ru ;; *) lang=en ;; esac ;; esac
say() { if [ "$lang" = ru ]; then echo "$2"; else echo "$1"; fi; }

if [ "$1" = "--uninstall" ]; then
  "$root/bin/musicli" stop >/dev/null 2>&1 || true
  [ -L "$bin" ] && rm -f "$bin" && say "removed: $bin" "удалено: $bin"
  data="${XDG_DATA_HOME:-$HOME/.local/share}/musicli"
  say "your data is still in $data (delete it yourself if you don't need it)" \
      "данные остались в $data (удали сам, если не нужны)"
  exit 0
fi

command -v zsh >/dev/null || { say "zsh is required" "нужен zsh"; exit 1; }
mkdir -p "$HOME/.local/bin"
ln -sf "$root/bin/musicli" "$bin"
say "installed: $bin -> $root/bin/musicli" "установлено: $bin -> $root/bin/musicli"
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *)
  say "add to your ~/.zshrc: export PATH=\"\$HOME/.local/bin:\$PATH\"" \
      "добавь в ~/.zshrc: export PATH=\"\$HOME/.local/bin:\$PATH\"" ;; esac
echo
if "$root/bin/musicli" doctor; then echo; say "done, run: musicli" "готово, запускай: musicli"; exit 0; fi
echo
say "install what's missing:" "поставь недостающее:"
echo "  Arch:          sudo pacman -S zsh mpv yt-dlp fzf jq curl deno"
echo "  macOS:         brew install mpv yt-dlp fzf jq deno      (or all at once: brew install ynoqpx/tap/musicli)"
say  "  Debian/Ubuntu: sudo apt install zsh mpv jq curl; get fresh yt-dlp, fzf (0.63+) and deno from their GitHub releases" \
     "  Debian/Ubuntu: sudo apt install zsh mpv jq curl; yt-dlp, fzf (0.63+) и deno — свежие версии с их GitHub"
exit 1
