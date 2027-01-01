#!/bin/sh
# armojidots installer (Arch-based distros).
#
#   ./install.sh              install: packages, configs, theme
#   ./install.sh --name       change the name in the terminal greeting
#   ./install.sh --fingerprint  finger for the login screen and sudo
#   ./install.sh --uninstall  unlink the configs, restore what was backed up,
#                             remove what the installer added (packages stay)
#
# Nothing is overwritten: any existing file a config would replace is moved
# to ~/.local/state/armojidots/backup-<date>/ first, and every change is
# recorded in ~/.local/state/armojidots/install.manifest for --uninstall.
#
# Test hook: ARMOJI_NO_SYSTEM=1 skips packages, sudo steps, services and the
# live theme apply (for dry runs with a throwaway $HOME).
set -eu

REPO=$(cd "$(dirname "$0")" && pwd -P)
DOTS="$HOME/dotfiles"                       # the scripts expect the repo here
STATE="$HOME/.local/state/armojidots"
MANIFEST="$STATE/install.manifest"
CONF="$HOME/.config/armojidots/user.conf"
NO_SYSTEM=${ARMOJI_NO_SYSTEM:-0}

STOW_PKGS="sway shell styles waybar elephant kitty swayidle fish fastfetch starship gtk cursor environment-d"
# linked file by file: a folded ~/.local/share/icons would put every app's
# icons (and the icon theme) inside the repo
FILE_PKGS="icons"

# Everything the desktop calls, nothing else. Sorted into official repo vs
# AUR at runtime (some are in CachyOS's repos but AUR-only on plain Arch).
PACKAGES="swayfx-git swaysome swaybg swayidle swaylock autotiling
quickshell qmltermwidget kitty fish starship fastfetch toilet stow
elephant elephant-desktopapplications elephant-calc
grim slurp wl-clipboard wl-mirror wlsunset jq cava playerctl wireplumber
brightnessctl libnotify python python-pillow python-numpy imagemagick zenity xdg-utils curl
polkit-gnome xorg-xrandr
pavucontrol nemo bluetuith-bin nwg-displays
adw-gtk-theme bibata-cursor-theme inter-font ttf-roboto ttf-roboto-mono
ttf-geist ttf-geist-mono ttf-jetbrains-mono-nerd
sddm sddm-silent-theme weston"

say()  { printf '\033[1;36m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mxx\033[0m %s\n' "$*" >&2; exit 1; }
ask() {  # ask <prompt> <default> -> answer on stdout (default on empty / EOF)
  printf '%s [%s]: ' "$1" "$2" >&2
  read -r a || a=""
  printf '%s' "${a:-$2}"
}
yes_no() { case $(ask "$1" "${2:-Y}") in [Yy]*) return 0 ;; *) return 1 ;; esac; }
record() { mkdir -p "$STATE"; printf '%s\n' "$*" >> "$MANIFEST"; }

# ── greeting name ────────────────────────────────────────────────────
set_name() {
  name=$(ask "Your name for the terminal greeting" "${1:-$USER}")
  name=$(printf '%s' "$name" | tr -cd '[:alnum:] ._-' | cut -c1-16)
  [ -n "$name" ] || name=$USER
  mkdir -p "$(dirname "$CONF")"
  printf 'NAME=%s\n' "$name" > "$CONF"
  upper=$(printf '%s' "$name" | tr '[:lower:]' '[:upper:]')
  logo="$HOME/.config/fastfetch/logo.txt"
  mkdir -p "$(dirname "$logo")"
  # "$1" = fastfetch's first logo color (the palette accent)
  if command -v toilet >/dev/null; then
    toilet -f pagga "HI $upper" | sed 's/^/$1/' > "$logo"
  else
    printf '$1HI %s\n' "$upper" > "$logo"
  fi
  say "Greeting set to: HI $upper"
}

# ── uninstall ────────────────────────────────────────────────────────
uninstall() {
  [ -f "$MANIFEST" ] || die "nothing to uninstall (no $MANIFEST)"
  say "Unlinking configs"
  # shellcheck disable=SC2086
  stow -D -d "$REPO" -t "$HOME" $STOW_PKGS $FILE_PKGS 2>/dev/null || warn "stow -D reported problems"
  # newest entries first, so restores happen after their links are gone
  tac "$MANIFEST" | while read -r kind path; do
    case "$kind" in
      backup)  # backup <backup dir>|<relative path>
        src="${path%%|*}/${path#*|}"; dst="$HOME/${path#*|}"
        if [ -e "$src" ] || [ -L "$src" ]; then
          if [ -e "$dst" ] || [ -L "$dst" ]; then warn "kept $dst (exists; backup stays in $src)"
          else mkdir -p "$(dirname "$dst")"; mv "$src" "$dst"; fi
        fi ;;
      file) rm -f "$path" ;;
      dir)  rm -rf "$path" ;;
      emptydir) rmdir "$path" 2>/dev/null || true ;;   # user content stays
      link) [ -L "$path" ] && rm -f "$path" ;;
      sudo) [ "$NO_SYSTEM" = 1 ] || sudo rm -rf "$path" ;;
      gsettings) [ "$NO_SYSTEM" = 1 ] || gsettings reset org.gnome.desktop.interface "$path" 2>/dev/null || true ;;
      dm)      # the display manager that was active before ours
        [ "$NO_SYSTEM" = 1 ] || { sudo systemctl disable sddm 2>/dev/null; sudo systemctl enable "$path"; } ;;
      sddm-on) [ "$NO_SYSTEM" = 1 ] || sudo systemctl disable sddm 2>/dev/null || true ;;
      fingerprint) [ "$NO_SYSTEM" = 1 ] || sh "$REPO/fingerprint/setup.sh" undo || warn "fingerprint setup not fully undone" ;;
      sddm-theme)   # theme.sh sddm-setup: put SilentSDDM back on its own config
        [ "$NO_SYSTEM" = 1 ] || sudo sh -c '[ -f "$1/metadata.desktop.bak" ] && mv "$1/metadata.desktop.bak" "$1/metadata.desktop"
          rm -f "$1/configs/armoji.conf" "$1/backgrounds/armoji.jpg"; rm -rf /usr/local/share/fonts/armojidots' sh "$path" ;;
    esac
  done
  rm -rf "$HOME/.config/armoji-shell" "$HOME/.config/armojidots"
  mv "$MANIFEST" "$MANIFEST.uninstalled-$(date +%Y%m%d-%H%M%S)"
  say "Done. Packages were left installed; remove any you don't need with pacman -Rns."
  echo "    $PACKAGES" | tr '\n' ' '; echo
}

# ── install ──────────────────────────────────────────────────────────
backup_conflicts() {
  stamp="backup-$(date +%Y%m%d-%H%M%S)"
  dir="$STATE/$stamp"
  for pkg in $STOW_PKGS $FILE_PKGS; do
    ( cd "$REPO/$pkg" && find . \( -type f -o -type l \) ) | sed 's|^\./||' | while read -r rel; do
      dst="$HOME/$rel"
      { [ -e "$dst" ] || [ -L "$dst" ]; } || continue
      case "$(readlink -f "$dst" 2>/dev/null)" in "$REPO"/*) continue ;; esac   # already ours
      mkdir -p "$dir/$(dirname "$rel")"
      mv "$dst" "$dir/$rel"
      record backup "$dir|$rel"
    done
  done
  [ -d "$dir" ] && say "Existing configs moved to $dir" || true
}

packages() {
  command -v pacman >/dev/null || die "pacman not found: armojidots needs an Arch-based distro"
  say "Installing base tools"
  sudo pacman -S --needed --noconfirm base-devel git
  repo="" aur=""
  for p in $PACKAGES; do
    if pacman -Si "$p" >/dev/null 2>&1; then repo="$repo $p"; else aur="$aur $p"; fi
  done
  say "Official packages:$repo"
  # shellcheck disable=SC2086
  sudo pacman -S --needed $repo
  [ -n "$aur" ] || return 0
  helper=$(command -v yay || command -v paru || true)
  if [ -z "$helper" ]; then
    yes_no "No AUR helper found. Build yay from the AUR?" || die "AUR packages needed:$aur"
    tmp=$(mktemp -d)
    git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$tmp/yay-bin"
    (cd "$tmp/yay-bin" && makepkg -si --noconfirm)
    rm -rf "$tmp"
    helper=yay
  fi
  say "AUR packages:$aur"
  # shellcheck disable=SC2086
  "$helper" -S --needed $aur
}

user_setup() {
  set_name "$(sed -n 's/^NAME=//p' "$CONF" 2>/dev/null)"
  record file "$HOME/.config/fastfetch/logo.txt"

  layouts=$(ask "Keyboard layouts, comma-separated xkb codes (e.g. us,de)" "us")
  layouts=$(printf '%s' "$layouts" | tr -cd 'a-z0-9,()_-')
  printf '# generated by install.sh — your keyboard layouts\ninput type:keyboard xkb_layout "%s"\n' \
    "${layouts:-us}" > "$HOME/.config/sway/keyboard.conf"
  record file "$HOME/.config/sway/keyboard.conf"

  # copied, not linked: what you add or delete later stays out of the repo
  mkdir -p "$HOME/Pictures/Wallpapers" "$REPO/wallpapers" "$STATE"
  for f in "$REPO"/extras/Wallpapers/*; do
    dst="$HOME/Pictures/Wallpapers/$(basename "$f")"
    [ -e "$dst" ] || { cp "$f" "$dst"; record file "$dst"; }
  done
  # start on one of them, with the palette taken from it
  if [ ! -e "$REPO/wallpapers/current" ]; then
    ln -sfn "$HOME/Pictures/Wallpapers/648115.jpg" "$REPO/wallpapers/current"
    [ -f "$STATE/theme" ] || echo wallpaper > "$STATE/theme"
  fi

  # drop-in folders for fonts / cursors / icons / fetch images, linked where apps look
  # (theme.sh scan-themes; Spotlight's Customize tabs rescan them)
  for d in Themes Themes/Fonts Themes/Cursors Themes/Icons Themes/Fetch; do
    [ -d "$HOME/$d" ] || { mkdir -p "$HOME/$d"; record emptydir "$HOME/$d"; }
  done
  for f in "$REPO"/extras/Themes/*/*; do
    dst="$HOME/Themes/${f#"$REPO"/extras/Themes/}"
    [ -e "$f" ] && [ ! -e "$dst" ] && { cp -r "$f" "$dst"; record dir "$dst"; }
  done
  mkdir -p "$HOME/.local/share/fonts"
  if [ ! -e "$HOME/.local/share/fonts/Themes" ]; then
    ln -s "$HOME/Themes/Fonts" "$HOME/.local/share/fonts/Themes"
    record link "$HOME/.local/share/fonts/Themes"
  fi

  if [ ! -d "$HOME/.local/share/icons/Slot-Multicolor-Dark-Icons" ]; then
    sh "$REPO/assets/install-icon-theme.sh" >/dev/null
    record dir "$HOME/.local/share/icons/Slot-Multicolor-Dark-Icons"
  fi

  font="$HOME/.local/share/fonts/armojidots/BitcountGridSingle.ttf"
  if ! fc-list 2>/dev/null | grep -q "Bitcount Grid Single" && [ "$NO_SYSTEM" != 1 ]; then
    mkdir -p "$(dirname "$font")"
    if curl -fsSL -o "$font" \
      "https://github.com/google/fonts/raw/main/ofl/bitcountgridsingle/BitcountGridSingle%5BCRSV,ELSH,ELXP,slnt,wght%5D.ttf"; then
      fc-cache -f >/dev/null 2>&1 || true
      record dir "$(dirname "$font")"
    else warn "couldn't download Bitcount Grid Single (Nothing OS clock font) — skipped"; fi
  fi
}

system_setup() {
  [ "$NO_SYSTEM" = 1 ] && return 0
  if command -v elephant >/dev/null; then elephant service enable >/dev/null 2>&1 || warn "elephant service enable failed"; fi
  for k in gtk-theme icon-theme font-name monospace-font-name cursor-theme cursor-size; do record gsettings "$k"; done

  yes_no "Apply the two system tweaks (sidebar terminal colors, shell priority)? Needs sudo" || return 0
  # the sidebar's terminal widget only reads color schemes from its own dir
  schemes=/usr/lib/qt6/qml/QMLTermWidget/color-schemes
  if [ -d "$schemes" ]; then
    sudo ln -sf "$HOME/.config/armoji-shell/terminal.colorscheme" "$schemes/armoji.colorscheme"
    record sudo "$schemes/armoji.colorscheme"
  fi
  # CachyOS's ananicy-cpp runs every `qs` as a background service (nice 10)
  if command -v ananicy-cpp >/dev/null; then
    sudo mkdir -p /etc/ananicy.d/00-armoji
    echo '{ "name": "qs", "nice": -6 }' | sudo tee /etc/ananicy.d/00-armoji/armoji.rules >/dev/null
    record sudo /etc/ananicy.d/00-armoji
  fi
}

# SDDM + SilentSDDM as the login screen, on Wayland, kept in the palette /
# style by theme.sh (sddm-setup). Another display manager is switched off and
# comes back on --uninstall.
login_setup() {
  [ "$NO_SYSTEM" = 1 ] && return 0
  [ -d /usr/share/sddm/themes/silent ] || { warn "SilentSDDM isn't installed — login screen left as is"; return 0; }
  yes_no "Use SDDM with the SilentSDDM theme as your login screen, synced to your theme? Needs sudo" || return 0
  cur=$(basename "$(readlink -f /etc/systemd/system/display-manager.service 2>/dev/null)" .service)
  if [ "$cur" != sddm ]; then
    if [ -n "$cur" ] && [ "$cur" != display-manager ]; then sudo systemctl disable "$cur"; record dm "$cur"
    else record sddm-on -; fi
    sudo systemctl enable sddm
  fi
  sudo mkdir -p /etc/sddm.conf.d /etc/pacman.d/hooks
  sudo tee /etc/sddm.conf.d/10-armojidots.conf >/dev/null <<'EOF'
# armojidots: SilentSDDM on Wayland (Weston kiosk draws the greeter, so no
# Xorg stays running after login); colors / wallpaper / font from theme.sh
[General]
DisplayServer=wayland
InputMethod=qtvirtualkeyboard
GreeterEnvironment=QML2_IMPORT_PATH=/usr/share/sddm/themes/silent/components/,QT_IM_MODULE=qtvirtualkeyboard

[Theme]
Current=silent
EOF
  record sudo /etc/sddm.conf.d/10-armojidots.conf
  # a theme package update rewrites metadata.desktop: point it back at ours
  sudo tee /etc/pacman.d/hooks/armojidots-sddm.hook >/dev/null <<'EOF'
[Trigger]
Operation = Install
Operation = Upgrade
Type = Package
Target = sddm-silent-theme
Target = sddm-silent-theme-git

[Action]
Description = armojidots: keep SilentSDDM on the theme-synced config
When = PostTransaction
Exec = /bin/sed -i "s|^ConfigFile=.*|ConfigFile=configs/armoji.conf|" /usr/share/sddm/themes/silent/metadata.desktop
EOF
  record sudo /etc/pacman.d/hooks/armojidots-sddm.hook
  "$HOME/.config/sway/scripts/theme.sh" sddm-setup >/dev/null 2>&1 || warn "login screen sync failed (theme.sh sddm-setup)"
  record sddm-theme /usr/share/sddm/themes/silent
}

install() {
  [ "$(id -u)" != 0 ] || die "run as your normal user, not root (sudo is asked when needed)"
  if [ "$REPO" != "$(readlink -f "$DOTS" 2>/dev/null || echo "$DOTS")" ]; then
    [ -e "$DOTS" ] || [ -L "$DOTS" ] && die "$DOTS already exists and isn't this repo — move it, or clone armojidots there"
    ln -s "$REPO" "$DOTS"; record link "$DOTS"
  fi

  cat <<EOF

  armojidots will:
    • install the packages the desktop needs (pacman + AUR, --needed)
    • move configs it would replace to $STATE/backup-<date>/
    • link its configs into ~/.config with GNU Stow
    • ask your name (terminal greeting) and keyboard layouts
    • install its icon theme, wallpapers (~/Pictures/Wallpapers) and cursors (~/Themes)
    • offer SDDM + SilentSDDM as the login screen, matched to your theme
  Undo any time with: ./install.sh --uninstall

EOF
  yes_no "Continue?" || exit 0

  [ "$NO_SYSTEM" = 1 ] || packages
  command -v stow >/dev/null || die "stow is missing"
  backup_conflicts
  say "Linking configs"
  mkdir -p "$HOME/.config" "$HOME/.local/share/icons" "$HOME/.local/state"
  # shellcheck disable=SC2086
  stow -d "$REPO" -t "$HOME" $STOW_PKGS
  # shellcheck disable=SC2086
  stow --no-folding -d "$REPO" -t "$HOME" $FILE_PKGS
  user_setup
  system_setup
  mkdir -p "$STATE"
  if [ "$NO_SYSTEM" != 1 ]; then
    say "Generating colors and the Material style"
    "$HOME/.config/sway/scripts/theme.sh" style material >/dev/null 2>&1 || warn "theme.sh reported errors (it retries at login)"
    "$HOME/.config/sway/scripts/theme.sh" cursor Bibata-Modern-Classic 24 >/dev/null 2>&1
    record file "$HOME/.config/sway/cursor.conf"
    record file "$HOME/.config/environment.d/user-cursor.conf"
  fi
  login_setup
  say "Installed. Reboot (or log out) and pick \"SwayFX\" (sway) at the login screen."
  say "Fingerprint reader? Run ./install.sh --fingerprint"
}

case "${1:-}" in
  --uninstall) uninstall ;;
  --name)      set_name "$(sed -n 's/^NAME=//p' "$CONF" 2>/dev/null)" ;;
  --fingerprint) record fingerprint -; sh "$REPO/fingerprint/setup.sh" apply ;;
  ""|--install) install ;;
  *) die "usage: ./install.sh [--name | --fingerprint | --uninstall]" ;;
esac
