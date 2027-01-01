import QtQuick
import Quickshell
import Quickshell.Networking

Chip {
  readonly property var devs: Networking.devices.values
  readonly property var wifi: devs.find(d => d.type === DeviceType.Wifi && d.connected) ?? null
  readonly property var net: wifi?.networks.values.find(n => n.connected) ?? null
  readonly property bool wired: devs.some(d => d.type === DeviceType.Wired && d.connected)
  text: net ? "󰤨 " + net.name : wired ? "󰈀" : "󰤭 offline"
  tip: !net && wired ? "Ethernet: on" : "Wi-Fi: " + (net ? "on" : "off")
  fg: net ? Theme.col("wifi", "accent") : Theme.fg
  onClicked: Quickshell.execDetached(["qs", "-c", "armoji-shell", "ipc", "call", "spotlight", "page", "wifi"])
}
