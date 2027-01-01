// RGB page: effect and speed of one group of lights.
import QtQuick

UiRow {
  id: m
  property string effect
  property string speed
  signal effectPicked(string v)
  signal speedPicked(string v)
  readonly property var effects: ["flow", "breathe", "still"]
  readonly property var speeds: ["slow", "normal", "fast"]
  opacity: enabled ? 1 : 0.4
  UiSegment {
    options: ["Flow", "Breathe", "Still"]
    current: Math.max(0, m.effects.indexOf(m.effect))
    onPicked: i => m.effectPicked(m.effects[i])
  }
  UiSegment {
    enabled: m.effect !== "still"
    opacity: enabled ? 1 : 0.4
    options: ["Slow", "Normal", "Fast"]
    current: Math.max(0, m.speeds.indexOf(m.speed))
    onPicked: i => m.speedPicked(m.speeds[i])
  }
}
