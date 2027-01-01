import QtQuick
import Quickshell
import Quickshell.Bluetooth

Chip {
  readonly property var ad: Bluetooth.defaultAdapter
  readonly property int n: ad ? ad.devices.values.filter(d => d.connected).length : 0
  text: !ad?.enabled ? "󰂲" : n ? "󰂱 " + n : "󰂯"
  icon: n === 0
  tip: "Bluetooth: " + (ad?.enabled ? "on" : "off")
  onClicked: Quickshell.execDetached(["qs", "-c", "armoji-shell", "ipc", "call", "spotlight", "page", "bluetooth"])
}
