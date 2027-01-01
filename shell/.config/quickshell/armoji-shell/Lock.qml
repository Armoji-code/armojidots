// ── armojidots · idle / lock screen ─────────────────────────────────
// One screen, just pipes: after Idle.saverMin idle, on Super+L and before
// sleep. Idle.password decides what it is:
//   on   ext-session-lock (the compositor keeps everything hidden until
//        unlock, even if this process dies) + PAM: LockSurface.qml.
//        Password or fingerprint, whichever comes first
//   off  a plain overlay any input closes: Screensaver.qml
//   lock:   ~/.config/sway/scripts/lock.sh  (IPC, swaylock if the shell is down)
//   stuck (shell crashed while locked)? Ctrl+Alt+F2, log in, then
//           SWAYSOCK=$(ls /run/user/$UID/sway-ipc.*.sock) swaymsg exec swaylock
//           and unlock that (sway lets a new locker take over a dead one).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam

Scope {
  id: lk
  property string buffer: ""
  property string state: ""          // "" | checking | wrong
  property int fails: 0              // bumps → shake
  property string why: ""            // what was wrong
  property bool open: false          // passwordless overlay

  function show() {
    if (sl.locked) return
    if (Idle.password) lockNow()
    else open = true
  }
  function lockNow() { buffer = ""; state = ""; sl.locked = true; open = false; finger.listen(); mark(true) }
  function close() { open = false }
  function type(t) { buffer = t; state = ""; forgetT.restart() }
  function submit() {
    if (state === "checking" || buffer === "") return
    state = "checking"
    pam.start()
  }
  function fail(what) { why = what ?? "Wrong password"; buffer = ""; state = "wrong"; fails++; forgetT.restart() }
  function unlock() { buffer = ""; state = ""; sl.locked = false; finger.stop(); mark(false) }
  function mark(on) { Quickshell.execDetached(on ? ["touch", flag] : ["rm", "-f", flag]) }

  // left half-typed: drop it, back to just pipes
  Timer { id: forgetT; interval: lk.state === "wrong" ? 2000 : 8000; onTriggered: if (lk.state !== "checking") { lk.buffer = ""; lk.state = "" } }

  Variants {     // a new monitor per delay: a running one ignores a changed timeout
    model: Idle.saverOn ? [Idle.saverMin] : []
    IdleMonitor {
      required property real modelData
      timeout: modelData * 60
      onIsIdleChanged: isIdle ? lk.show() : lk.close()
    }
  }

  // Quickshell restarts itself after a crash, but unlocked: sway then shows a
  // red screen forever. The flag survives the crash (not a logout/reboot), so
  // the new instance locks again and takes over from the dead one. Retries
  // until sway confirms: it refuses while the dead one is still dumping core.
  readonly property string flag: Quickshell.env("XDG_RUNTIME_DIR") + "/armoji-shell.locked"
  Process {
    running: true
    command: ["test", "-e", lk.flag]
    onExited: code => { if (code === 0) relockT.start() }
  }
  Timer { id: relockT; interval: 500; repeat: true; triggeredOnStart: true; onTriggered: { if (sl.secure) stop(); else if (!sl.locked) lk.lockNow() } }

  PamContext {
    id: pam
    config: "swaylock"                // /etc/pam.d/swaylock, from the fallback locker
    onResponseRequiredChanged: if (responseRequired) respond(lk.buffer)
    onCompleted: result => {
      if (result === PamResult.Success) lk.unlock()
      else lk.fail()
    }
    onError: lk.fail()
  }

  // the reader listens next to the password, as its own PAM conversation, one
  // touch at a time. Five wrong ones: password only until the next lock
  PamContext {
    id: finger
    property int misses: 0
    property int dry: 0               // tries that never got to the reader
    configDirectory: "pam"
    config: "fingerprint"
    function listen() { misses = 0; dry = 0; start() }
    function stop() { fingerT.stop(); abort() }
    onPamMessage: dry = 0
    onCompleted: result => {
      if (!sl.locked) return
      if (result === PamResult.Success) { pam.abort(); Wm.screensPower(true); lk.unlock(); return }
      if (result === PamResult.MaxTries) {
        misses++; dry = 0
        if (lk.buffer === "" && lk.state !== "checking") lk.fail("Wrong finger")
      }
      // no reader, or it's still waking up after sleep: a few more goes
      if (misses < 5 && ++dry < 6) { fingerT.interval = dry > 1 ? 2000 : 600; fingerT.restart() }
    }
  }
  Timer { id: fingerT; onTriggered: if (sl.locked) finger.start() }

  WlSessionLock {
    id: sl
    LockSurface { lock: lk }
  }
  Screensaver { lock: lk }

  IpcHandler {
    target: "lock"
    function lock(): void { lk.show() }
    function isLocked(): bool { return sl.locked }
  }
}
