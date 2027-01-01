pragma Singleton
// Colors (colors.json, palette) and shape tokens (style.json, style pack) —
// both written by sway/scripts/theme.sh and reloaded live on change.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: t
  readonly property string dir: Quickshell.env("HOME") + "/.config/armoji-shell"
  property var c: ({})
  property var s: ({})

  readonly property color accent: c.accent ?? "#537ff2"
  readonly property color accentDim: c.accentDim ?? "#3957a4"
  readonly property color fg: c.fg ?? "#d4d4d4"
  readonly property color muted: c.muted ?? "#8c8c8c"
  readonly property color bg: Qt.alpha(c.bg ?? "#121212", c.bgAlpha ?? 0.55)
  // blurred wallpaper for the bar's glass, "" = none (frost.sh)
  readonly property string frost: frostF.text().trim() ? "file://" + dir + "/" + frostF.text().trim() : ""
  readonly property FileView frostF: FileView { path: t.dir + "/frost"; watchChanges: true; printErrors: false; onFileChanged: reload() }
  readonly property Process frostP: Process {
    running: true
    command: [Quickshell.env("HOME") + "/.config/sway/scripts/frost.sh"]
    onExited: t.frostF.reload()
  }
  readonly property color bgPop: Qt.alpha(c.bg ?? "#121212", c.bgPopAlpha ?? 0.58)  // dock/popups

  // style token: a color name ("accent", "fg", "muted", "accentDim", "bg",
  // "bgPop", "onAccent") or literal, optionally "<color>@<alpha>" ("accent@0.16")
  function col(key, fallback) {
    const v = String(s[key] ?? fallback)
    const at = v.indexOf("@")
    return at < 0 ? named(v) : Qt.alpha(named(v.slice(0, at)), Number(v.slice(at + 1)))
  }
  // readable text on an accent fill (black or white by luminance)
  readonly property color onAccent: 0.299 * accent.r + 0.587 * accent.g + 0.114 * accent.b > 0.55 ? "#111111" : "#ffffff"
  function named(v) {
    return v === "onAccent" ? onAccent : v === "accent" ? accent : v === "accentDim" ? accentDim
         : v === "fg" ? fg : v === "muted" ? muted : v === "bg" ? bg : v === "bgPop" ? bgPop : v
  }
  function n(key, fallback) { return s[key] ?? fallback }
  // 1px outline if the pack sets a visible border color for `key`
  // (pack values are strings, so `.a` on them would be undefined)
  function line(key) { const v = s[key]; return v && v !== "transparent" ? 1 : 0 }
  // the same for whole surfaces (bar, dock, Spotlight, popups): a pack with
  // "outline": false has none there, only on the controls inside
  function edge(key) { return s.outline === false ? 0 : line(key) }
  // room the bar takes at its edge of the screen
  readonly property real barZone: 8 + chipHeight + 2 * (groupGap + edge("border")) + 6
  // outline of a see-through surface, laid over its fill: Qt leaves the fill out
  // under a border, so a faint one shows as a separate jagged ring
  function rim(fill, line) { return Qt.tint(fill, line) }
  // pack letter-spacing is in em, Qt wants px
  function ls(px, key) { return (s[key ?? "letterSpacing"] ?? 0) * px }

  readonly property string font: n("font", "JetBrainsMono Nerd Font")
  readonly property real fontSize: n("fontSize", 13)
  readonly property real groupHeight: n("groupHeight", 28)
  readonly property real chipHeight: n("chipHeight", 22)
  readonly property real groupPad: n("groupPad", 6)
  // even gap between a bar group's outline and its chips (all four sides)
  readonly property real groupGap: n("groupGap", 4)
  readonly property real chipPad: n("chipPad", 9)
  readonly property real spacing: n("spacing", 4)
  readonly property real chipRadius: n("chipRadius", 999)
  readonly property bool iconRound: n("iconRound", false)
  readonly property color border: col("border", "transparent")
  readonly property color chipBg: col("chipBg", "#12ffffff")
  readonly property color chipHover: col("chipHover", "#24ffffff")
  // selected / active state of anything you pick (tiles, rows, cards,
  // segments): accent tint + accent outline. Hover is chipHover, no outline;
  // the keyboard cursor in Spotlight's results is chipHover + accent outline.
  readonly property color selBg: col("spSel", "accent@" + n("spSelAlpha", 0.22))
  readonly property color selBorder: Qt.alpha(accent, n("spSelBorderAlpha", 0.35))
  readonly property color selFg: col("spSelFg", "fg")

  // shape of Spotlight's page controls: pills, or `ctlRadius` corners
  readonly property bool ctlPill: n("ctlPill", true)
  readonly property real ctlRadius: n("ctlRadius", 10)
  function ctl(h) { return ctlPill ? h / 2 : Math.min(ctlRadius, h / 2) }
  // concentric corners: a shape inset by `pad` inside one with radius `outer`
  function inner(outer, pad) { return Math.max(0, outer - pad) }
  // radius of cards/rows inside the Spotlight box (concentric with it)
  readonly property real cardRadius: inner(n("spContentRadius", 16), n("spContentPad", 10))

  // round app-icon plates, and whether their icons are greyscale at rest
  // (user choice in Customize › Icons, kept in ~/.local/state/armojidots)
  readonly property bool iconPlate: n("iconPlate", false)
  property bool colorIcons: false
  readonly property bool monoIcons: iconPlate && !colorIcons
  readonly property string iconFile: Quickshell.env("HOME") + "/.local/state/armojidots/app-icon-color"
  function setColorIcons(on) {
    colorIcons = on
    Quickshell.execDetached(["sh", "-c", 'printf "%s\\n" "$1" > "$0"', iconFile, on ? "1" : "0"])
  }
  FileView { path: t.iconFile; printErrors: false; onLoaded: t.colorIcons = text().trim() === "1" }

  // Motion is Material 3 Expressive: Spatial.qml (springs: position, size,
  // shape), Effects.qml (opacity) and Tint.qml (color).
  // Shape morph while pressed: round controls go squarer (M3: full → small),
  // square-ish cards go rounder; packs with sharp corners stay sharp
  function morph(rest, pressed) { return pressed ? Math.min(rest, Math.max(6, rest * 0.45)) : rest }
  function morphCard(rest, pressed) { return pressed ? rest * 2 : rest }
  // Button group: the pressed one (index `p`, -1 = none) of `n` grows by
  // `ratio` (M3: 15 %) and its neighbours give up exactly that much
  function squish(i, p, n, w, ratio) {
    if (p < 0 || n < 2) return w
    const g = w * (ratio ?? 0.15)
    if (i === p) return w + g
    return Math.abs(i - p) !== 1 ? w : w - (p === 0 || p === n - 1 ? g : g / 2)
  }

  function parse(view) { try { return JSON.parse(view.text()) } catch (e) { return null } }
  FileView {
    path: t.dir + "/colors.json"
    watchChanges: true
    onFileChanged: reload()
    onLoaded: t.c = t.parse(this) ?? t.c
  }
  FileView {
    path: t.dir + "/style.json"
    watchChanges: true
    onFileChanged: reload()
    onLoaded: t.s = t.parse(this) ?? t.s
  }
}
