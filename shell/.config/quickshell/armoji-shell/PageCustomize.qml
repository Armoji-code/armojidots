// Spotlight page: everything about the look in one place, one tab at a time.
// The tab is the page name itself (/style, /colors, /fonts …), so commands
// open their tab directly; "customize" alone opens the first one.
import QtQuick

Item {
  id: pg
  required property var host
  readonly property var tabs: ["style", "colors", "wallpaper", "fonts", "cursor", "icons", "fetch", "rgb"]
  readonly property string tab: tabs.includes(host.page) ? host.page : "style"
  implicitWidth: Math.max(seg.implicitWidth, body.item?.implicitWidth ?? 0)
  implicitHeight: seg.height + 16 + (body.item?.implicitHeight ?? 0)

  UiSegment {
    id: seg
    // centred in the box as it springs wider or narrower, so it never moves
    x: (pg.boxW - width) / 2
    options: ["Style", "Colors", "Wallpaper", "Fonts", "Cursor", "Icons", "Fetch", "RGB"]
    current: pg.tabs.indexOf(pg.tab)
    onPicked: i => pg.host.page = pg.tabs[i]
  }
  readonly property real boxW: host.pageW || width
  // changing tabs: only this part slides, the way the tab bar went
  property int at: 0
  Component.onCompleted: at = tabs.indexOf(tab)
  onTabChanged: {
    const i = tabs.indexOf(tab)
    swap.from = i < at ? -1 : 1
    at = i
    swap.restart()
  }
  ParallelAnimation {
    id: swap
    property int from: 1
    Effects { target: body; property: "opacity"; from: 0; to: 1 }
    Spatial { target: slide; property: "x"; from: 36 * swap.from; to: 0 }
  }
  Loader {
    id: body
    x: (pg.boxW - width) / 2
    transform: Translate { id: slide }
    y: seg.height + 16
    width: pg.width
    sourceComponent: ({ style: styleC, colors: colorsC, wallpaper: wallC, fonts: fontsC, cursor: cursorC, icons: iconsC, fetch: fetchC, rgb: rgbC })[pg.tab]
  }
  Component { id: styleC; PageStyle { host: pg.host } }
  Component { id: colorsC; PageColors { host: pg.host } }
  Component { id: wallC; PageWallpaper { host: pg.host } }
  Component { id: fontsC; PageFonts { host: pg.host } }
  Component { id: cursorC; PageCursor { host: pg.host } }
  Component { id: iconsC; PageIcons { host: pg.host } }
  Component { id: fetchC; PageFetch { host: pg.host } }
  Component { id: rgbC; PageRgb { host: pg.host } }
}
