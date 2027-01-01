// A list row (icon, title, subtitle) — Spotlight's results and the
// list pages share it. `on` = selected, `cursor` = keyboard cursor;
// `badge` = small text on the right.
import QtQuick

Rectangle {
  id: row
  property string icon                // icon name or file path (UiIcon)
  property string title
  property string sub
  property string badge
  property bool on: false
  property bool cursor: false
  property real ic: 30
  property bool plate: false          // app icon on a round plate
  property bool hero: false           // the top hit: larger title
  property bool number: false         // title in the pack's number font (calc)
  // packs with spCursorDot mark the keyboard cursor with a dot, no outline
  readonly property bool dotted: Theme.n("spCursorDot", false)
  // compact plates sit centred under the top hit's larger one
  readonly property real inset: plate && !hero ? 9 : 0
  signal clicked()
  height: ic + 16
  radius: Theme.cardRadius
  readonly property bool sel: on
  property bool slider: false         // the list draws one sliding cursor itself
  scale: ma.pressed ? 0.98 : 1
  Behavior on scale { Spatial { speed: "fast" } }
  color: sel ? Theme.selBg : cursor && !slider || ma.containsMouse ? Theme.chipHover : "transparent"
  border.width: 1
  border.color: sel || cursor && !dotted && !slider ? Theme.selBorder : "transparent"
  Behavior on color { Tint {} }
  UiIcon {
    id: rowIcon
    x: 12 + row.inset
    anchors.verticalCenter: parent.verticalCenter
    name: row.plate ? "" : row.icon
    visible: !row.plate
    size: row.ic
    color: row.sel ? Theme.selFg : Theme.fg
  }
  Loader {
    active: row.plate
    anchors.fill: rowIcon
    sourceComponent: IconPlate { source: rowIcon.pathOf(row.icon); size: row.ic; lit: true }
  }
  Column {
    anchors { left: rowIcon.right; leftMargin: 12 + row.inset; right: badgeText.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
    Text {
      width: parent.width
      elide: Text.ElideRight
      text: row.title
      color: row.sel ? Theme.selFg : Theme.fg
      font.family: row.number ? Theme.n("numFont", Theme.font) : Theme.n("spTitleFont", Theme.font)
      font.pixelSize: row.number ? 30 : row.hero ? 20 : Theme.n("spTitleSize", 15)
    }
    Text {
      visible: text !== ""
      width: parent.width
      elide: Text.ElideRight
      text: row.sub
      color: row.sel ? Qt.alpha(Theme.selFg, 0.7) : Theme.muted
      font.family: Theme.n("spSubFont", Theme.font)
      font.pixelSize: Theme.n("spSubSize", 12)
      font.letterSpacing: Theme.ls(Theme.n("spSubSize", 12), "spSubSpacing")
    }
  }
  Rectangle {
    visible: row.dotted && row.cursor
    anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
    width: 6; height: 6; radius: 3
    // pops in on the row the cursor lands on
    scale: visible ? 1 : 0
    Behavior on scale { Spatial { speed: "fast" } }
    color: Theme.accent
  }
  Text {
    id: badgeText
    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
    text: row.badge
    color: Theme.accent
    font.family: Theme.font
    font.pixelSize: 12
  }
  MouseArea {
    id: ma
    anchors.fill: parent
    hoverEnabled: true
    onClicked: row.clicked()
  }
}
