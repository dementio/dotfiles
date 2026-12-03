#!/bin/bash
set -euo pipefail # Added -e for fail-fast and pipefail for safer pipelines

_error() {
  echo >&2 ":: $*"
}

if [[ $EUID -eq 0 ]]; then
   _error "Run this script as your standard user, it will call sudo when needed."
   exit 1
fi

echo ":: Updating system and installing common utils..."
sudo apt-get update
sudo apt-get -y dist-upgrade

# Removed python-dev, ntpdate. Added python3-dev, pipx, stow, yt-dlp
sudo apt-get -y install vim axel gpm elinks build-essential exuberant-ctags python3-pip \
python3-dev pipx colormake bash-completion colordiff ccze expect flex byacc libncurses-dev \
irssi irssi-dev lshw pastebinit p7zip-full beep screen setserial autoconf \
libsqlite3-dev tmux exfat-fuse yara curl surfraw rbenv fontconfig stow yt-dlp

echo ":: Setting up dotfiles using GNU Stow..."
cd ~/dotfiles

BACKUP_DIR="$HOME/.dotfiles_backup/$(date +%Y%m%d-%H%M%S)"
STOW_EXCLUDES=("unnethack" "Bash-Snippets" "vim_runtime" ".git" ".github")

mapfile -t STOW_PACKAGES < <(
  find . -maxdepth 1 -mindepth 1 -type d -printf '%f\n' | sort
)

for pkg in "${STOW_PACKAGES[@]}"; do
  skip=false
  for ex in "${STOW_EXCLUDES[@]}"; do
    [[ "$pkg" == "$ex" ]] && skip=true && break
  done
  $skip && continue

  while IFS= read -r rel_path; do
    target="$HOME/$rel_path"
    if [[ -e "$target" && ! -L "$target" ]]; then
      mkdir -p "$BACKUP_DIR/$(dirname "$rel_path")"
      mv "$target" "$BACKUP_DIR/$rel_path"
      echo "   Backed up existing ~/$rel_path -> $BACKUP_DIR/$rel_path"
    fi
  done < <(cd "$pkg" && find . -mindepth 1 \( -type f -o -type l \) | sed 's|^\./||')

  stow --restow --target="$HOME" "$pkg"
done

command -v fc-cache >/dev/null 2>&1 && fc-cache -f || true

echo ":: Installing Python CLI tools via pipx..."
# pipx isolates dependencies but symlinks the binary to your PATH
pipx ensurepath
pipx install glances
pipx install speedtest-cli

echo ":: Adding sr elvi to path..."
surfraw-update-path -add

if [[ -d ~/dotfiles/unnethack ]]; then
  echo ":: Building & installing UnNetHack..."
  (
    cd ~/dotfiles/unnethack
    [[ -f Makefile ]] && make clean || true
    if [[ -x ./configure ]]; then
      [[ -f /usr/share/misc/config.guess ]] && cp -f /usr/share/misc/config.guess sys/autoconf/config.guess
      [[ -f /usr/share/misc/config.sub ]] && cp -f /usr/share/misc/config.sub sys/autoconf/config.sub
      ./configure --enable-curses-graphics --enable-score-on-botl
    fi
    [[ -f include/tradstdc.h ]] && sed -i '/#define __warn_unused_result__/d' include/tradstdc.h
    make
    sudo make install
  )
  sudo ln -fs ~/dotfiles/nethack/.nethackrc /usr/local/share/unnethack/unnethackrc.default
fi

echo ":: Updating command-not-found..."
command -v update-command-not-found >/dev/null 2>&1 && sudo update-command-not-found || true

echo "Change .irssi/config:19"
command -v beep >/dev/null 2>&1 && beep || true
