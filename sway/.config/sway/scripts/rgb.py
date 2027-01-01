#!/usr/bin/env python3
"""Case lights: a gradient of the theme's colours that flows along the LEDs.

  rgb.py   started at login by theme.sh rgb-watch, runs until logout

Talks to OpenRGB's SDK server and waits for one if there is none. Follows the
accents in armoji-shell's colors.json and the settings Spotlight's RGB page
saves. Graphics cards get a still gradient: their I2C bus is shared with
the driver, so no constant writes. Keyboards and mice are left alone,
except a LEOBOG Hi75C Pro when that's on: it runs its own effects in the accent,
or a stored still gradient (only that one has all the colours), and is written to only when something changes. (OpenRGB re-sends to it nonstop, which drops
keystrokes: keep its "Sinowealth Keyboard" detector off.)
"""
import colorsys
import fcntl
import glob
import json
import math
import os
import socket
import struct
import time

PROTO = 3
SKIP = {5, 6, 7, 8}   # keyboard, mouse, mousemat, headset
# motherboard ARGB headers can't tell how many LEDs hang on them and start at
# 0 (= dark); more than there are is harmless
HEADER = 24


FPS = 20
STEPS = 160           # shades in one wave
SPREAD = 4            # LEDs from one colour to the next
SECONDS = {"slow": 8, "normal": 4, "fast": 2}     # per 8 LEDs
COLORS = os.path.expanduser("~/.config/armoji-shell/colors.json")
SETTINGS = os.path.expanduser("~/.local/state/armojidots/rgb")
# same keys and defaults as PageRgb.qml
DEFAULTS = {"on": "on", "effect": "flow", "speed": "normal", "bright": "100", "color": "theme",
            "custom": "#ff0000", "color2": "auto", "custom2": "#0000ff", "night": "on", "night_from": "21", "night_to": "5", "keyboard": "off",
            "kb_effect": "flow", "kb_speed": "normal"}


def shades(colours, bright=1):
    """STEPS colours from the first through the others and back to it."""
    stops = []
    for colour in colours:
        # screens are gamma-encoded, LEDs are linear: sent as is, a colour
        # comes out pale and shifted, so decode it first
        rgb = [(int(colour.lstrip("#")[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)]
        top = max(rgb) or 1       # use the LEDs' full range
        stops.append([255 * bright ** 2.2 * x / top for x in rgb])
    out = []
    for i in range(STEPS):
        n, t = divmod(i * len(stops) / STEPS, 1)
        t = 0.5 - 0.5 * math.cos(math.pi * t)
        ends = stops[int(n)], stops[(int(n) + 1) % len(stops)]
        out.append(bytes(round(a + (b - a) * t) for a, b in zip(*ends)) + b"\0")
    return out


def neighbour(colour):
    """A second colour when there is none to go by: a bit along the wheel."""
    r, g, b = (int(colour.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4))
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    return "#%02x%02x%02x" % tuple(round(255 * x) for x in colorsys.hsv_to_rgb((h + 0.15) % 1, s, v))


def hi75c_path():
    """The Hi75C's control interface, when it's plugged in over USB."""
    for h in glob.glob("/sys/class/hidraw/hidraw*"):
        try:
            with open(h + "/device/uevent") as f:
                if "0000258A:0000010C" not in f.read():
                    continue
            with open(h + "/device/report_descriptor", "rb") as f:
                if b"\x85\x06" in f.read():
                    return "/dev/" + os.path.basename(h)
        except OSError:
            pass
    return None


HI75C_EFFECTS = {"flow": 11, "breathe": 2}     # the keyboard's own, by number


def hi75c_save(path, colours, bright, effect, seconds):
    """Set the keyboard's own effect, or store the gradient in it, left to
    right. Skips what it already has: every message keeps it busy for
    0.13 s, and then it can miss keys."""
    table = shades(colours, bright)
    fd = os.open(path, os.O_RDWR)

    def put(cmd, size, data=b"", sub=0):
        report = struct.pack("<BBBBBBH", 6, cmd, sub, 0, 1, 0, size) + data
        fcntl.ioctl(fd, 0xC2084806, bytearray(report.ljust(520, b"\0")))   # HIDIOCSFEATURE

    def get(cmd, size, sub=0):
        put(cmd, size, sub=sub)
        report = bytearray(520)
        report[0] = 6
        fcntl.ioctl(fd, 0xC2084807, report)                                # HIDIOCGFEATURE
        if report[1] != cmd:
            raise OSError("unexpected answer from the keyboard")
        return bytes(report[8:8 + size])

    try:
        # other keyboards share this USB id: 0xA3 is the Hi75C Pro
        if get(0x82, 6, sub=1)[5] != 0xA3:
            return
        old = get(0x84, 128)
        if old[126:] != b"\x5a\xa5":
            raise OSError("unexpected settings from the keyboard")
        config = bytearray(old)
        number = HI75C_EFFECTS.get(effect)
        if number:
            # 7 colours per effect: ours goes first. An effect shows one of
            # them, or random ones that ignore the list
            colours, at = bytearray(get(0x8A, 512)), 21 * number
            if colours[at:at + 3] != table[0][:3]:
                colours[at:at + 3] = table[0][:3]
                put(0x0A, 512, bytes(colours))
                time.sleep(0.2)
            config[9:11] = 0, number
            # brightness, then speed and which of the 7
            config[56 + 2 * number:58 + 2 * number] = 4, {8: 1, 4: 2, 2: 4}[seconds] << 4
            if config != old:
                put(0x04, 128, bytes(config))
            return
        # 6 keys a column, 15 columns: from the first colour to the last
        last = STEPS * (len(colours) - 1) // len(colours)
        keys = [table[key // 6 * last // 14] for key in range(90)]
        planes = b"".join(bytes(k[c] for k in keys).ljust(126, b"\0") for c in range(3))
        if get(0x86, 378) != planes:
            put(0x06, 378, planes)
            time.sleep(0.1)
        config[9:11] = 1, 18               # the stored colours
        if config != old:
            put(0x04, 128, bytes(config))
            time.sleep(0.5)
            put(0x06, 378, planes)         # it draws them on this write
    finally:
        os.close(fd)


class Server:
    def __init__(self):
        self.s = socket.create_connection(("127.0.0.1", 6742), 3)
        self.s.settimeout(5)
        self.send(0, 40, struct.pack("<I", PROTO))
        self.recv(40)
        self.send(0, 50, b"armojidots\0")

    def send(self, dev, packet, data=b""):
        self.s.sendall(b"ORGB" + struct.pack("<III", dev, packet, len(data)) + data)

    def read(self, n):
        buf = b""
        while len(buf) < n:
            part = self.s.recv(n - len(buf))
            if not part:
                raise OSError("server closed the connection")
            buf += part
        return buf

    def recv(self, want):
        while True:
            _, packet, size = struct.unpack("<III", self.read(16)[4:])
            data = self.read(size)
            if packet == want:
                return data

    def count(self):
        self.send(0, 0)
        return struct.unpack_from("<I", self.recv(0))[0]

    def device(self, i):
        """(type, name, active mode, [LEDs per zone], [colours])"""
        self.send(i, 1, struct.pack("<I", PROTO))
        d, o = self.recv(1), 8

        def text():
            nonlocal o
            size = struct.unpack_from("<H", d, o)[0]
            value = d[o + 2:o + 2 + size].rstrip(b"\0").decode(errors="replace")
            o += 2 + size
            return value

        kind = struct.unpack_from("<i", d, 4)[0]
        name = [text() for _ in range(6)][0]
        modes, active = struct.unpack_from("<Hi", d, o)
        o += 6
        names = []
        for _ in range(modes):
            names.append(text())
            o += 48
            o += 2 + 4 * struct.unpack_from("<H", d, o)[0]
        zones = []
        count = struct.unpack_from("<H", d, o)[0]
        o += 2
        for _ in range(count):
            text()
            zones.append(struct.unpack_from("<I", d, o + 12)[0])
            o += 18 + struct.unpack_from("<H", d, o + 16)[0]
        count = struct.unpack_from("<H", d, o)[0]
        o += 2
        for _ in range(count):
            text()
            o += 4
        count = struct.unpack_from("<H", d, o)[0]
        colours = [tuple(d[o + 2 + 4 * i:o + 5 + 4 * i]) for i in range(count)]
        return kind, name, names[active] if 0 <= active < modes else "", zones, colours


class Lights:
    def __init__(self):
        self.server = Server()
        self.count = self.server.count()
        self.devices = []                 # (index, type, LEDs)
        for i in range(self.count):
            kind, _, _, zones, _ = self.server.device(i)
            if kind in SKIP:
                continue
            if kind == 0 and 0 in zones:  # a motherboard
                for z, leds in enumerate(zones):
                    if not leds:
                        self.server.send(i, 1000, struct.pack("<ii", z, HEADER))
                time.sleep(0.5)
                zones = self.server.device(i)[3]
            if sum(zones):
                self.server.send(i, 1100)  # the device's per-LED mode
                self.devices.append((i, kind, sum(zones)))

    def draw(self, table, wave, effect, phase, kinds):
        for i, kind, leds in self.devices:
            if kind not in kinds:
                continue
            span = min(wave, max(2, leds))
            at = [n / span for n in range(leds)]
            level = 1
            if kind != 2 and effect == "flow":
                at = [x - phase for x in at]
            elif kind != 2 and effect == "breathe":
                level = (0.55 + 0.45 * math.cos(2 * math.pi * phase)) ** 2.2
            colours = [table[int(x * STEPS) % STEPS] for x in at]
            if level < 1:
                colours = [bytes(round(x * level) for x in c) for c in colours]
            body = struct.pack("<H", leds) + b"".join(colours)
            self.server.send(i, 1050, struct.pack("<I", len(body) + 4) + body)


DARK = ("#000000", "#000000"), 1, "still", 4


def settings():
    """What the PC and the keyboard show now, each (colours, brightness,
    effect, seconds per 8 LEDs); None for a keyboard that isn't ours to set."""
    conf = dict(DEFAULTS)
    try:
        with open(SETTINGS) as f:
            saved = dict(line.strip().split("=", 1) for line in f if "=" in line)
        if not saved:
            raise ValueError("being rewritten right now")
        conf.update(saved)
    except FileNotFoundError:
        pass
    colours = [conf["custom"]]
    if conf["color"] == "theme":
        with open(COLORS) as f:
            theme = json.load(f)
        colours = theme.get("accents") or [theme["accent"]]
    if conf["color2"] == "custom":
        colours = [colours[0], conf["custom2"]]
    elif len(colours) < 2:
        colours = [colours[0], neighbour(colours[0])]
    shades(colours)           # raises when one isn't a colour
    bright = int(conf["bright"]) / 100
    pc = colours, bright, conf["effect"], SECONDS[conf["speed"]]
    keyboard = colours, bright, conf["kb_effect"], SECONDS[conf["kb_speed"]]

    hour, start, end = time.localtime().tm_hour, int(conf["night_from"]), int(conf["night_to"])
    night = start <= hour < end if start <= end else hour >= start or hour < end
    dark = conf["night"] == "on" and night
    return (DARK if dark or conf["on"] != "on" else pc,
            None if conf["keyboard"] != "on" else DARK if dark else keyboard)


def run():
    lights, frame, phase, now, saved = Lights(), 0, 0, None, None
    everything = {kind for _, kind, _ in lights.devices}
    while True:
        start = time.monotonic()
        if frame % (FPS // 4) == 0:
            try:
                new, keyboard = settings()
            except (OSError, ValueError, KeyError):
                new, keyboard = now or DARK, saved and saved[1]
            if new != now:
                now, (colours, bright, effect, seconds) = new, new
                table, wave = shades(colours, bright), SPREAD * len(colours)
                lights.draw(table, wave, effect, phase, everything)
            if saved and saved[1] and not keyboard:
                keyboard = DARK       # just switched off; left alone from then on
            # also after the keyboard is plugged in
            path = hi75c_path() if keyboard else None
            if saved != (path, keyboard):
                try:
                    if path:
                        hi75c_save(path, *keyboard)
                    saved = path, keyboard
                except OSError:
                    pass              # unplugged or busy: again in a moment
        # devices turn up one by one while the server starts
        if frame % (5 * FPS) == 0 and lights.server.count() != lights.count:
            return
        if effect != "still":
            # RAM sits on the slow SMBus: half the frames do
            lights.draw(table, wave, effect, phase, everything - {2} if frame % 2 == 0 else {0})
            # a longer wave takes longer, so it moves as fast; breathing has no length
            phase = (phase + 1 / FPS / seconds * (8 / wave if effect == "flow" else 1)) % 1
        frame += 1
        time.sleep(max(0, 1 / FPS - (time.monotonic() - start)))


def main():
    lock = open(os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "armoji-rgb.lock"), "w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        return                # already running
    while True:
        try:
            run()
        except OSError:
            time.sleep(5)     # no server (yet)


if __name__ == "__main__":
    main()
