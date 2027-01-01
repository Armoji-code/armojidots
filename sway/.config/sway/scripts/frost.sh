#!/bin/sh
# Small blurred copy of the wallpaper for the bar's glass (shell: Frost.qml).
# The compositor's blur is on or off per pixel, so its edge is jagged on round
# corners; the bar only ever covers the wallpaper, so it can bring its own.
# Run by wallpaper-pick.sh and at shell start; does nothing if up to date.
WALL=$(readlink -f "$HOME/dotfiles/wallpapers/current") || exit 0
OUT="$HOME/.config/armoji-shell"
[ -f "$WALL" ] || { : > "$OUT/frost"; exit 0; }
name="frost-$(printf '%s %s' "$WALL" "$(stat -c %Y "$WALL")" | cksum | cut -d' ' -f1).png"
if [ ! -f "$OUT/$name" ]; then
  # a quarter of 1080p is plenty for something this soft
  magick "$WALL[0]" -resize '480x270^' -blur 0x5 -depth 8 "$OUT/$name.tmp.png" && mv "$OUT/$name.tmp.png" "$OUT/$name" || exit 1
fi
[ "$(cat "$OUT/frost" 2>/dev/null)" = "$name" ] || echo "$name" > "$OUT/frost"
for f in "$OUT"/frost-*.png; do [ "$f" = "$OUT/$name" ] || rm -f "$f"; done
