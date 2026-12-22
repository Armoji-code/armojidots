// An app icon on a round dark plate, greyscale until `lit` (packs with
// iconPlate; Customize › Icons can keep the colours on). `ring`: accent ring.
import QtQuick
import QtQuick.Effects

Item {
  id: p
  property url source
  property real size: 56
  property real peak: size           // largest size it will be drawn at
  property bool lit: false
  property bool ring: false
  width: size; height: size

  Rectangle {
    anchors.fill: parent
    radius: width / 2
    color: Theme.col("iconPlateBg", "#262626")
  }
  Rectangle {
    visible: p.ring
    anchors { fill: parent; margins: -4 }
    radius: width / 2
    color: "transparent"
    border.width: 2
    border.color: Theme.accent
  }
  // drawn once at peak size; the effect scales that texture
  Image {
    id: img
    visible: false
    width: Math.ceil(p.peak * 0.6); height: width
    sourceSize: Qt.size(width * 2, height * 2)
    fillMode: Image.PreserveAspectFit
    source: p.source
    asynchronous: true
    layer.enabled: true
    layer.smooth: true
    layer.mipmap: true
    layer.textureSize: Qt.size(width * 2, height * 2)
  }
  MultiEffect {
    anchors.centerIn: parent
    width: p.size * 0.6; height: width
    source: img
    autoPaddingEnabled: false
    saturation: p.lit || !Theme.monoIcons ? 0 : -1
    Behavior on saturation { NumberAnimation { duration: 140 } }
  }
}
