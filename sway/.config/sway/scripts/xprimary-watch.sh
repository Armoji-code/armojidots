#!/bin/bash
# Mark the biggest output as the XWayland RandR primary, at login and again on
# every hotplug. Proton/Wine games (all Steam games) treat the primary as "the"
# monitor; with none set they take the first one listed, which here is the
# portrait side screen, so they launched at 1080p in the wrong aspect ratio.
exec 9> "${XDG_RUNTIME_DIR:-/tmp}/xprimary-watch.lock"
flock -n 9 || exit 0

apply() {
  local out
  out=$(swaymsg -t get_outputs --raw | jq -r '[.[] | select(.active)] | max_by(.current_mode.width * .current_mode.height) | .name // empty')
  [ -n "$out" ] && DISPLAY="${DISPLAY:-:0}" xrandr --output "$out" --primary 2>/dev/null
}
apply

swaymsg -t subscribe -m '["output"]' 9>&- | while read -r _; do
  sleep 2                                      # let the hotplug burst (and mirror-watch) settle
  while read -r -t 0.2 _; do :; done           # drop the rest of the burst
  apply
done
