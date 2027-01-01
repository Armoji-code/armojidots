#!/bin/sh
# Fingerprint for the login screen and sudo (the lock screen needs no setup).
# Run through install.sh:  ./install.sh --fingerprint   (again after a theme
# update that brings back the plain login screen). --uninstall undoes it.
#
#   setup.sh apply | undo
# Each changed file is kept next to itself as <file>.before-armojidots.
# Test hook: ARMOJI_ROOT=<dir> works on a copy of / there, without sudo.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd -P)
ROOT=${ARMOJI_ROOT:-}
SUDO=sudo; [ -z "$ROOT" ] || SUDO=
PAM="$ROOT/etc/pam.d"
LIB="$ROOT/usr/local/lib/armojidots"
SCREEN="$ROOT/usr/share/sddm/themes/silent/components/LoginScreen.qml"
OLD=before-armojidots

say()  { printf '\033[1;36m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
yes_no() { printf '%s [Y/n]: ' "$1" >&2; read -r a || a=""; case "$a" in [nN]*) return 1 ;; esac; }

# put <lines> in front of the first line matching <regex> in <pam file>
add_rules() {
  if grep -q armojidots "$1"; then say "$1 is already set up"; return 0; fi
  grep -qE "$2" "$1" || { warn "$1 looks different than expected, left alone"; return 1; }
  tmp=$(mktemp)
  LINES_IN="$3" awk -v re="$2" '!done && $0 ~ re { print ENVIRON["LINES_IN"]; done = 1 } { print }' "$1" > "$tmp"
  $SUDO cp -p "$1" "$1.$OLD"
  $SUDO install -m 644 "$tmp" "$1"
  rm -f "$tmp"
  say "$1 set up"
}

reader() {
  [ -z "$ROOT" ] || return 0
  sudo pacman -S --needed fprintd
  if lsusb 2>/dev/null | grep -q '27c6:55a4' && ! pacman -Q libfprint-goodix55b4 >/dev/null 2>&1; then
    warn "This Goodix reader (27c6:55a4) needs the AUR driver libfprint-goodix55b4."
    warn "Its pairing key has to match too: read the package's notes. Don't flash the firmware."
    helper=$(command -v yay || command -v paru || true)
    if [ -n "$helper" ] && yes_no "Install that driver?"; then "$helper" -S --needed libfprint-goodix55b4; fi
  fi
  list=$(fprintd-list "$USER" 2>&1 || true)
  case "$list" in
    *"No devices"*) warn "No supported fingerprint reader found"; exit 1 ;;
    *"no fingers enrolled"*)
      say "Enrolling your right index finger: quick, firm, flat touches"
      sudo fprintd-enroll -f right-index-finger "$USER" ;;
  esac
  fprintd-list "$USER" 2>&1 | grep -qi 'finger$' || { warn "No finger enrolled, nothing changed"; exit 1; }
}

apply() {
  reader
  if yes_no "Ask for a finger on sudo (then the password)?"; then
    add_rules "$PAM/sudo" '^auth' "# armojidots: touch the reader, or wait 10 s / fail 3 times for the password.
# Only in a terminal: background sudo (Updates page) goes straight to password.
auth		[success=ignore default=1]	pam_succeed_if.so quiet tty =~ /dev/*
auth		sufficient	pam_fprintd.so max-tries=3 timeout=10" || true
  fi
  [ -f "$SCREEN" ] && [ -f "$PAM/sddm" ] || { warn "SDDM with SilentSDDM isn't set up, login screen skipped"; return 0; }
  yes_no "Log in with a finger (Enter to type the password)?" || return 0
  if grep -q armojidots "$SCREEN"; then say "Login screen is already set up"
  elif patch --dry-run -s "$SCREEN" "$HERE/login-screen.patch" >/dev/null 2>&1; then
    $SUDO cp -p "$SCREEN" "$SCREEN.$OLD"
    $SUDO patch -s --no-backup-if-mismatch "$SCREEN" "$HERE/login-screen.patch"
    say "Login screen set up"
  else
    warn "This SilentSDDM version doesn't fit the patch, login screen left alone"; return 0
  fi
  $SUDO install -Dm755 "$HERE/empty-password" "$LIB/empty-password"
  add_rules "$PAM/sddm" '^auth' "# armojidots: an empty password means \"use the finger\" (the login theme sends
# one over and over). It never counts as a wrong password; a typed one goes
# straight to the normal login.
auth        required    pam_shells.so
auth        requisite   pam_nologin.so
auth        [success=ignore default=1]  pam_exec.so quiet quiet_log expose_authtok /usr/local/lib/armojidots/empty-password
auth        [success=done default=die]  pam_fprintd.so max-tries=1 timeout=5" || true
}

undo() {
  for f in "$PAM/sudo" "$PAM/sddm" "$SCREEN"; do
    [ -f "$f.$OLD" ] || continue
    # a package update may have replaced ours: then only the backup goes
    if grep -q armojidots "$f"; then $SUDO mv "$f.$OLD" "$f"; else $SUDO rm -f "$f.$OLD"; fi
  done
  $SUDO rm -f "$LIB/empty-password"
}

case "${1:-}" in apply) apply ;; undo) undo ;; *) echo "usage: setup.sh apply | undo" >&2; exit 1 ;; esac
