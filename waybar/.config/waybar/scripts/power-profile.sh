#!/bin/sh
# Bar power-profile pill: `watch` streams the current profile (so changes by
# battery-watch.sh, TLP or firmware show up), click (`toggle`) cycles
# power-saver → balanced → performance → …
#
# Writes /sys/firmware/acpi/platform_profile directly (thinkpad_acpi's DYTC
# interface) — no power-profiles-daemon. TLP 1.11 also writes it on resume
# and AC change (its PLATFORM_PROFILE_ON_* defaults); battery-watch.sh
# re-asserts the wanted profile right after. A click is saved as a manual
# pick that battery-watch keeps until the next plug/unplug/low.
# Group-wheel write access is set up by /etc/tmpfiles.d/platform-profile.conf.

PP=/sys/firmware/acpi/platform_profile
MANUAL=${XDG_RUNTIME_DIR:-/tmp}/power-profile.manual

# platform_profile's own vocabulary is low-power/balanced/performance;
# map to the power-saver/balanced/performance names used everywhere else
# in this config (bar classes, tooltip)
name() {
  case "$1" in
    low-power) echo "power-saver" ;;
    *) echo "$1" ;;
  esac
}
raw() {
  case "$1" in
    power-saver) echo "low-power" ;;
    *) echo "$1" ;;
  esac
}
status() {
  n=$(name "$(cat "$PP" 2>/dev/null)")
  case "$n" in
    performance) icon="󰓅" ;;
    balanced)    icon="󰾅" ;;
    power-saver) icon="󰾆" ;;
    *)           icon="󰾅" ;;
  esac
  printf '{"text":"%s","tooltip":"Power: %s","class":"%s"}\n' "$icon" "$(echo "$n" | sed s/power-//)" "$n"
}

case "$1" in
  status) status ;;
  watch)
    last=""
    while :; do
      s=$(status)
      [ "$s" != "$last" ] && echo "$s" && last=$s
      sleep 1
    done
    ;;
  toggle)
    case "$(name "$(cat "$PP" 2>/dev/null)")" in
      power-saver) next=balanced ;;
      balanced)    next=performance ;;
      performance) next=power-saver ;;
      *)           next=balanced ;;
    esac
    raw "$next" > "$PP" && raw "$next" > "$MANUAL"
    ;;
esac
