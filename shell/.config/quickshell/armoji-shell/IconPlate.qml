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
  property bool pressed: false
  width: size; height: size
  // M3 shape morph: circle at rest, rounded square when selected, more so pressed
  property real shape: pressed ? 0.24 : ring ? 0.34 : 0.5
  Behavior on shape { Spatial { speed: "fast" } }
  scale: pressed ? 0.9 : 1
  Behavior on scale { Spatial { speed: "fast" } }

  Rectangle {
    anchors.fill: parent
    radius: Math.min(0.5, p.shape) * width
    color: Theme.col("iconPlateBg", "#262626")
  }
  Rectangle {
    // pops out from under the plate
    property real out: p.ring ? 4 : -2
    Behavior on out { Spatial { speed: "fast" } }
    visible: out > -1.5
    opacity: p.ring ? 1 : 0
    Behavior on opacity { Effects { speed: "fast" } }
    anchors { fill: parent; margins: -out }
    radius: Math.min(width / 2, Math.min(0.5, p.shape) * p.width + out)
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
    Behavior on saturation { Effects {} }
  }
}
