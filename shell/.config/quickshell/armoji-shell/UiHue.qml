// Hue slider for Spotlight's pages: moved() while dragging, done() after.
import QtQuick

Rectangle {
  id: strip
  property real hue: 0
  signal moved(real h)
  signal done()
  anchors.verticalCenter: parent?.verticalCenter
  width: 200; height: 22; radius: Theme.ctl(22)
  gradient: Gradient {
    orientation: Gradient.Horizontal
    GradientStop { position: 0.0; color: "#ff0000" } GradientStop { position: 0.17; color: "#ffff00" }
    GradientStop { position: 0.33; color: "#00ff00" } GradientStop { position: 0.5; color: "#00ffff" }
    GradientStop { position: 0.67; color: "#0000ff" } GradientStop { position: 0.83; color: "#ff00ff" }
    GradientStop { position: 1.0; color: "#ff0000" }
  }
  Rectangle {
    x: strip.hue * strip.width - 4; y: -3
    width: 8; height: strip.height + 6; radius: 4
    color: "transparent"; border.width: 2; border.color: "white"
  }
  MouseArea {
    anchors.fill: parent
    function set(m) { strip.moved(Math.max(0, Math.min(0.999, m.x / width))) }
    onPressed: m => set(m)
    onPositionChanged: m => set(m)
    onReleased: strip.done()
  }
}
