#!/usr/bin/env python3
# Terminal greeting (fastfetch), set up in Spotlight › Customize › Fetch.
#   fetch.py info             state + preview as JSON (builds what's missing)
#   fetch.py set '<json>'     change settings, rebuild, print the same JSON
#   fetch.py add              pick an image with a file dialog, use it
#   fetch.py build [#accent]  rebuild after a theme change (theme.sh)
# Settings: ~/.local/state/armojidots/fetch.json. Images: ~/Themes/Fetch.
# Output: ~/.config/armoji-shell/fetch/ (read by conf.d/armoji_greeting.fish).
# Animations are PNGs kitty loops by itself; "ASCII" is drawn into the picture
# too, so it can move without a process repainting over the prompt. Terminals
# without images get real text (fallback.jsonc).
import fcntl, hashlib, json, os, re, shutil, subprocess, sys

H = os.path.expanduser("~")
STATE = H + "/.local/state/armojidots/fetch.json"
OUT = H + "/.config/armoji-shell/fetch"
DIR = H + "/Themes/Fetch"
FF = H + "/.config/fastfetch"
EXT = (".png", ".apng", ".gif", ".webp", ".jpg", ".jpeg", ".bmp")

# id: (icon, label in the fetch, name in the list)
MODULES = {
    "title": ("󰀄", "user", "User @ host"), "os": ("󰣇", "distro", "Distro"), "host": ("󰌢", "host", "Computer"),
    "kernel": ("󰌽", "kernel", "Kernel"), "uptime": ("󰅐", "uptime", "Uptime"), "packages": ("󰏖", "pkgs", "Packages"),
    "shell": ("󰈺", "shell", "Shell"), "terminal": ("󰆍", "term", "Terminal"), "wm": ("󱂬", "wm", "Window manager"),
    "cpu": ("󰻠", "cpu", "CPU"), "gpu": ("󰢮", "gpu", "GPU"), "memory": ("󰍛", "mem", "Memory"),
    "swap": ("󰓡", "swap", "Swap"), "disk": ("󰋊", "disk", "Disk"), "battery": ("󰁹", "battery", "Battery"),
    "display": ("󰍹", "display", "Display"), "localip": ("󰩟", "ip", "Local IP"), "wifi": ("󰖩", "wifi", "Wi-Fi"),
    "media": ("󰎆", "song", "Now playing"), "theme": ("󰏘", "theme", "GTK theme"), "icons": ("󰀻", "icons", "Icon theme"),
    "cursor": ("󰇀", "cursor", "Cursor"), "font": ("󰛖", "font", "Font"), "locale": ("󰗊", "locale", "Locale"),
    "datetime": ("󰃰", "date", "Date and time"), "processes": ("󰒋", "procs", "Processes"),
    "colors": ("󰸌", "colors", "Color dots"), "break": ("󰉸", "", "Blank line"),
}
DEFAULT = {
    "logo": "name",                 # os | name | image | animated | none
    "image": "", "anim": "",        # files for the last two
    "ascii": False, "chars": "letters",   # letters | blocks | dots
    "color": "theme", "size": "m",  # original | theme; s | m | l
    "look": "plain",                # plain | aligned | tree | box
    "labels": "both",               # both | icons | names
    "sep": "gap",                   # gap | colon | arrow | line
    "items": ["break", "os", "kernel", "uptime", "packages", "memory", "shell", "break", "colors"],
}
CHOICES = {"logo": ("os", "name", "image", "animated", "none"), "chars": ("letters", "blocks", "dots"),
           "color": ("original", "theme"), "size": ("s", "m", "l"), "look": ("plain", "aligned", "tree", "box"),
           "labels": ("both", "icons", "names"), "sep": ("gap", "colon", "arrow", "line")}
ROWS = {"s": 8, "m": 11, "l": 16}
CELL = 2.05                         # a terminal cell is about twice as tall as wide


def write(path, data):
    tmp = "%s.%d" % (path, os.getpid())
    with open(tmp, "wb" if isinstance(data, bytes) else "w") as f: f.write(data)
    os.replace(tmp, path)

def gallery():
    """[{path, name, animated}]: ~/Themes/Fetch plus the bundled Tux."""
    from PIL import Image
    files = [FF + "/tux.png"] + sorted((os.path.join(DIR, f) for f in os.listdir(DIR)), key=str.lower)
    out = []
    for p in files:
        if not p.lower().endswith(EXT) or not os.path.isfile(p): continue
        try:
            with Image.open(p) as im: anim = getattr(im, "is_animated", False)
        except Exception: continue
        out.append({"path": p, "name": os.path.splitext(os.path.basename(p))[0], "animated": bool(anim)})
    return out

def clean(s):
    """Settings with everything unknown or broken replaced by the default."""
    c = dict(DEFAULT)
    for k, v in s.items():
        if k in CHOICES and v not in CHOICES[k]: continue
        if k == "items": v = [i for i in v if i in MODULES] if isinstance(v, list) else DEFAULT[k]
        elif k in ("image", "anim") and not isinstance(v, str): continue
        elif k == "ascii": v = bool(v)
        if k in DEFAULT: c[k] = v
    return c

def load():
    try:
        with open(STATE) as f: return clean(json.load(f))
    except (OSError, ValueError, AttributeError): pass
    s = dict(DEFAULT)
    if os.path.isfile(FF + "/tux.png"): s.update(logo="animated", anim=FF + "/tux.png")
    return s

def palette(accent=None):
    """Terminal colors 0-15 + fg/bg/font, for the preview; and the accent."""
    c = {"foreground": "#D4D4D4", "background": "#121212"}
    font = "JetBrainsMono Nerd Font"
    for name in ("theme-colors.conf", "style.conf"):
        try:
            for l in open(H + "/.config/kitty/" + name):
                m = re.match(r"(\w+)\s+(.+)", l)
                if m and m[2].startswith("#"): c[m[1]] = m[2].strip()
                elif m and m[1] == "font_family": font = re.sub(r'^family=|"', "", m[2].strip())
        except OSError: pass
    if not accent:
        try: accent = json.load(open(H + "/.config/armoji-shell/colors.json"))["accent"]
        except Exception: accent = c.get("color2", "#608abf")
    return c, font, accent


# ── pictures ─────────────────────────────────────────────────────────

def frames_of(path, most=120):
    from PIL import Image, ImageOps, ImageSequence
    fr, ms = [], []
    with Image.open(path) as im:
        n = getattr(im, "n_frames", 1)
        step = -(-n // most)
        for i, f in enumerate(ImageSequence.Iterator(im)):
            d = f.info.get("duration", 50) or 100
            if i % step: ms[-1] += d; continue
            f = ImageOps.exif_transpose(f).convert("RGBA") if n == 1 else f.convert("RGBA")
            f.thumbnail((480, 480))             # never shown larger
            fr.append(f); ms.append(d)
    return fr, ms

def themed(rgb, acc):
    """Colored parts become the accent, greys take a light tint of it."""
    import numpy as np
    hi, lo = rgb.max(-1, keepdims=True), rgb.min(-1, keepdims=True)
    m = np.clip(((hi - lo) / np.maximum(hi, 1e-3) - 0.3) / 0.12, 0, 1)
    grey = rgb.mean(-1, keepdims=True) * (0.65 + 0.35 * acc / max(acc.max(), 1e-3))
    return np.clip(grey * (1 - m) + (acc * hi * 1.05 + 0.3 * lo) * m, 0, 1)

RAMP = {"letters": " .:-=+*#%@", "blocks": " ░▒▓█"}

def to_ascii(fr, cols, rows, chars):
    """Per frame: (characters [rows][cols], colors rows×cols×3)."""
    import numpy as np
    from PIL import Image
    sx, sy = (2, 4) if chars == "dots" else (1, 1)
    small = []
    for f in fr:
        p = np.asarray(f, np.float32) / 255
        p = np.concatenate([p[..., :3] * p[..., 3:], p[..., 3:]], -1)        # no bleeding from clear pixels
        p = np.stack([np.asarray(Image.fromarray(p[..., i]).resize((cols * sx, rows * sy), Image.BOX)) for i in range(4)], -1)
        small.append(p)
    lum = [p[..., :3] @ np.array([.3, .59, .11], np.float32) for p in small]
    seen = np.concatenate([l[p[..., 3] > .4] for l, p in zip(lum, small)] or [np.zeros(1)])
    lo, hi = np.percentile(seen, [3, 97]) if seen.size else (0, 1)
    out = []
    for p, l in zip(small, lum):
        a = p[..., 3]
        # dark parts still get a light character, or black shapes vanish
        v = np.where(a > .35, .16 + .84 * np.clip((l - lo) / max(hi - lo, .05), 0, 1), 0)
        rgb = p[..., :3] / np.maximum(a[..., None], 1e-3)
        if chars == "dots":
            bayer = np.array([[.1, .6], [.85, .35], [.22, .72], [.97, .47]])
            on = v > np.tile(bayer, (rows, cols))
            bits = np.array([[1, 8], [2, 16], [4, 32], [64, 128]])
            block = lambda x: x.reshape(rows, 4, cols, 2)
            code = (block(on) * bits[None, :, None, :]).sum((1, 3))
            text = [[chr(0x2800 + c) if c else " " for c in r] for r in code.tolist()]
            w = block(a)[..., None] + 1e-4
            rgb = (rgb.reshape(rows, 4, cols, 2, 3) * w).sum((1, 3)) / w.sum((1, 3))
        else:
            ramp = RAMP[chars]
            idx = np.where(v > 0, 1 + np.minimum((v * (len(ramp) - 1)).astype(int), len(ramp) - 2), 0)
            text = [[ramp[i] for i in r] for r in idx.tolist()]
        # the character carries the shade; keep its color readable on dark
        peak = np.maximum(rgb.max(-1, keepdims=True), 1e-3)
        out.append((text, np.clip(rgb / peak * np.maximum(peak, .5), 0, 1)))
    return out

def draw_ascii(arts, cw=8, ch=16):
    import numpy as np
    from PIL import Image, ImageDraw, ImageFont
    path = subprocess.run(["fc-match", "-f", "%{file}", "JetBrainsMono Nerd Font Mono:bold"], capture_output=True, text=True).stdout
    font = ImageFont.truetype(path, 13)
    masks = {}
    def mask(c):
        if c not in masks:
            m = Image.new("L", (cw, ch)); d = ImageDraw.Draw(m)
            if 0x2800 <= ord(c) < 0x2900:       # braille: drawn, fonts differ
                for bit, (x, y) in enumerate([(0, 0), (0, 1), (0, 2), (1, 0), (1, 1), (1, 2), (0, 3), (1, 3)]):
                    if ord(c) - 0x2800 >> bit & 1: d.ellipse((1 + x * 4, 1 + y * 4, 3 + x * 4, 3 + y * 4), 255)
            elif c in "░▒▓█": d.rectangle((0, 0, cw, ch), " ░▒▓█".index(c) * 63)
            else: d.text((cw / 2, ch - 4), c, 255, font, "ms")
            masks[c] = np.asarray(m, np.float32) / 255
        return masks[c]
    res = []
    for text, rgb in arts:
        alpha = np.concatenate([np.concatenate([mask(c) for c in r], 1) for r in text], 0)
        col = rgb.repeat(ch, 0).repeat(cw, 1)
        res.append(Image.fromarray((np.concatenate([col, alpha[..., None]], -1) * 255 + .5).astype(np.uint8), "RGBA"))
    return res

def ansi(art):
    text, rgb = art
    lines = []
    for r, cs in zip(text, (rgb * 255).astype(int).tolist()):
        line, last = "", None
        for c, k in zip(r, cs):
            if c != " " and k != last: line += "\x1b[38;2;%d;%d;%dm" % tuple(k); last = k
            line += c
        lines.append(line + "\x1b[0m")
    return "\n".join(lines) + "\n"

def make_picture(s, src, accent):
    """logo.png (+ preview, text version); skipped if nothing changed."""
    st = os.stat(src)
    theme = s["color"] == "theme"
    want = [src, st.st_mtime_ns, s["logo"], s["size"], s["ascii"], s["ascii"] and s["chars"], theme and accent, 3]
    try:
        with open(OUT + "/picture.json") as f: old = json.load(f)
        if old["key"] == want and all(os.path.isfile(OUT + "/" + n) for n in ("logo.png", "logo.txt", old["preview"])): return old
    except (OSError, ValueError, KeyError): pass
    import numpy as np
    from PIL import Image
    fr, ms = frames_of(src)
    if s["logo"] == "image": fr, ms = fr[:1], ms[:1]
    w, h = fr[0].size
    rows = ROWS[s["size"]]; cols = round(rows * CELL * w / h)
    if cols > 44: cols = 44; rows = max(1, round(44 / CELL * h / w))
    cols = max(2, cols)
    px = rows * 20                                       # drawn size, crisp enough for large fonts
    if not s["ascii"]: fr = [f.resize((max(1, round(px * w / h)), px), Image.LANCZOS) if f.height != px else f for f in fr]
    if theme:
        acc = np.array([int(accent.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255
        def tint(f):
            p = np.asarray(f, np.float32) / 255
            return Image.fromarray((np.concatenate([themed(p[..., :3], acc), p[..., 3:]], -1) * 255 + .5).astype(np.uint8), "RGBA")
        fr = [tint(f) for f in fr]
    # text for plain terminals: one character per cell; the picture has finer ones
    write(OUT + "/logo.txt", ansi(to_ascii(fr[:1], cols, rows, s["chars"])[0]))
    if s["ascii"]: fr = draw_ascii(to_ascii(fr, round(cols * 1.6), round(rows * 1.6), s["chars"]))
    tmp = OUT + "/logo.png.%d" % os.getpid()
    more = dict(save_all=True, append_images=fr[1:], duration=ms, loop=0, disposal=1, blend=0) if len(fr) > 1 else {}
    fr[0].save(tmp, "PNG", compress_level=3, **more)
    os.replace(tmp, OUT + "/logo.png")
    # Qt can't play animated PNGs: a WebP copy for the page. New name per
    # build, or the page would keep showing its cached one.
    prev = "preview-%s.webp" % hashlib.sha1(json.dumps(want).encode()).hexdigest()[:10]
    more = dict(save_all=True, append_images=fr[1:], duration=ms, loop=0) if len(fr) > 1 else {}
    fr[0].save(OUT + "/" + prev, "WEBP", quality=70, method=0, **more)
    for f in os.listdir(OUT):
        if f.startswith("preview-") and f != prev: os.remove(OUT + "/" + f)
    got = {"key": want, "preview": prev, "rows": rows, "cols": cols, "animated": len(fr) > 1}
    write(OUT + "/picture.json", json.dumps(got))
    return got


# ── the info next to it ──────────────────────────────────────────────

def modules(s):
    """fastfetch modules in the chosen look; blank lines split groups."""
    def label(i):
        icon, name, _ = MODULES[i]
        return icon if s["labels"] == "icons" else name if s["labels"] == "names" else icon + " " + name
    groups, out = [[]], []
    for i in s["items"]:
        if i == "break": groups.append([])
        else: groups[-1].append(i)
    wide = max([len(label(i)) for i in s["items"] if i not in ("break", "colors")] or [0])
    for n, g in enumerate(groups):
        if n: out.append("break")
        if not g: continue
        box, tree = s["look"] == "box", s["look"] == "tree"
        if box: out.append({"type": "custom", "format": "{#keys}╭" + "─" * 30})
        for k, i in enumerate(g):
            pre = "│ " if box else "" if not tree else "── " if len(g) == 1 else "╭─ " if k == 0 else "╰─ " if k == len(g) - 1 else "├─ "
            if i == "colors":
                m = {"type": "colors", "symbol": "circle"}
                if pre: m.update(key=pre.rstrip() if tree else "│")
                else: m["paddingLeft"] = 1
            else:
                t = label(i)
                m = {"type": i, "key": pre + (t.ljust(wide) if s["look"] != "plain" else t)}
                if i == "disk": m["folders"] = "/"
                if i == "localip": m["showIpv6"] = False
            out.append(m)
        if box: out.append({"type": "custom", "format": "{#keys}╰" + "─" * 30})
    return out

def run(cfg, *args):
    try:
        # through the login shell, or "shell" would say python
        sh = os.environ.get("SHELL") or "/bin/sh"
        return subprocess.run([sh, "-c", "fastfetch -c '%s' --pipe false %s; true" % (cfg, " ".join(args))], capture_output=True, text=True, timeout=8,
                              stdin=subprocess.DEVNULL).stdout
    except (OSError, subprocess.TimeoutExpired): return ""

def html(text, pal):
    """ANSI → the little HTML Qt's StyledText knows."""
    out, color, bold = [], None, False
    def xterm(n):
        if n < 16: return pal.get("color%d" % n, "#888888")
        if n > 231: return "#" + "%02x" % (8 + (n - 232) * 10) * 3
        n -= 16; return "#" + "".join("%02x" % (v and 55 + v * 40) for v in (n // 36, n // 6 % 6, n % 6))
    text = re.sub(r"\x1b\[\d*G|\x1b\[\?\d+[hl]|\x1b\][^\x07\x1b]*(\x07|\x1b\\)|\r", "", text)
    for part in re.split(r"(\x1b\[[\d;]*[A-Za-z])", text):
        m = re.match(r"\x1b\[([\d;]*)([A-Za-z])", part)
        if m:
            if m[2] == "C": out.append("&nbsp;" * int(m[1] or 1))
            if m[2] != "m": continue
            c = [int(x or 0) for x in m[1].split(";")]
            while c:
                x = c.pop(0)
                if x == 0: color, bold = None, False
                elif x == 1: bold = True
                elif x == 22: bold = False
                elif x == 39: color = None
                elif 30 <= x < 38: color = xterm(x - 30)
                elif 90 <= x < 98: color = xterm(x - 82)
                elif x in (38, 48) and c:
                    k = c.pop(0); v = [c.pop(0) for _ in range(min(len(c), 1 if k == 5 else 3))]
                    if x == 38 and v: color = xterm(v[0]) if k == 5 else "#%02x%02x%02x" % tuple(v)
            continue
        if not part: continue
        t = part.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace(" ", "&nbsp;").replace("\n", "<br>")
        if bold: t = "<b>%s</b>" % t
        out.append('<font color="%s">%s</font>' % (color, t) if color else t)
    return re.sub(r"(<br>)+$", "", "".join(out))


def build(s, accent=None):
    pal, font, accent = palette(accent)
    sep = {"gap": "  ", "colon": ": ", "arrow": " → ", "line": " │ "}[s["sep"]]
    base = {"$schema": "https://github.com/fastfetch-cli/fastfetch/raw/dev/doc/json_schema.json",
            "display": {"separator": sep, "color": {"keys": "green"}}, "modules": modules(s)}
    pad = {"top": 1, "right": 4}
    accent_all = {"color": {str(i): "green" for i in range(1, 10)}} if s["color"] == "theme" else {}
    name = {"type": "file", "source": FF + "/logo.txt", "color": {"1": "green"}, "padding": pad}
    osl = {"type": "auto", "padding": pad, **accent_all}
    if s["size"] == "s": osl["type"] = "small"
    src = s["anim"] if s["logo"] == "animated" else s["image"]
    pic = None
    if s["logo"] in ("image", "animated") and src and os.path.isfile(src):
        try: pic = make_picture(s, src, accent)
        except Exception as e: print("fetch.py: %s: %s" % (src, e), file=sys.stderr)
    if pic:
        logo = {"type": "kitty-icat", "source": OUT + "/logo.png", "width": pic["cols"], "height": pic["rows"],
                "padding": {"top": 0, "right": 4}}
        text = {"type": "file-raw", "source": OUT + "/logo.txt", "width": pic["cols"], "height": pic["rows"], "padding": {"right": 4}}
    else:
        logo = text = {"os": osl, "none": {"type": "none"}}.get(s["logo"], name if os.path.isfile(FF + "/logo.txt") else osl)
    write(OUT + "/config.jsonc", "// generated by fetch.py — change it in Spotlight › Customize › Fetch\n" + json.dumps({**base, "logo": logo}, indent=2, ensure_ascii=False) + "\n")
    write(OUT + "/fallback.jsonc", "// generated by fetch.py — for terminals without images\n" + json.dumps({**base, "logo": text}, indent=2, ensure_ascii=False) + "\n")
    # the preview doesn't run in a terminal, so that line names kitty itself
    mods = [dict(m, type="command", text="kitty --version | cut -d' ' -f1,2") if isinstance(m, dict) and m["type"] == "terminal" else m for m in base["modules"]]
    write(OUT + "/preview.jsonc", json.dumps({**base, "modules": mods}))
    info = run(OUT + "/preview.jsonc", "--logo", "none")
    lines = info.count("\n")
    write(OUT + "/kind", "%s %d %d\n" % ("image" if pic else "text", pic["rows"] if pic else 0, lines))
    res = {"settings": s, "font": font, "fg": pal["foreground"], "bg": pal["background"], "info": html(info, pal), "logoHtml": "", "picture": None}
    if pic: res["picture"] = {"path": OUT + "/" + pic["preview"], "rows": pic["rows"], "cols": pic["cols"], "animated": pic["animated"]}
    elif s["logo"] != "none": res["logoHtml"] = html(run(OUT + "/fallback.jsonc", "-s", "break"), pal)
    return res


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "info"
    os.makedirs(OUT, exist_ok=True); os.makedirs(DIR, exist_ok=True); os.makedirs(os.path.dirname(STATE), exist_ok=True)
    picked = None
    if cmd == "add":
        pats = " ".join("*%s *%s" % (e, e.upper()) for e in EXT)
        r = subprocess.run(["zenity", "--file-selection", "--title=Image for the fetch", "--file-filter=Images | " + pats], capture_output=True, text=True)
        src = r.stdout.strip()
        if r.returncode or not src: return
        if os.path.dirname(os.path.realpath(src)) != os.path.realpath(DIR):
            stem, ext = os.path.splitext(os.path.basename(src)); picked = os.path.join(DIR, stem + ext); n = 2
            while os.path.exists(picked): picked = os.path.join(DIR, "%s-%d%s" % (stem, n, ext)); n += 1
            shutil.copyfile(src, picked)
        else: picked = src
    with open(OUT + "/.lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)        # one build at a time
        s, pics = load(), gallery()
        if cmd == "set": s = clean({**s, **json.loads(sys.argv[2])})
        if picked:
            a = next((g["animated"] for g in pics if g["path"] == picked), None)
            if a is None:
                if picked != src: os.remove(picked)     # only our copy
                sys.exit("not an image I can read: " + picked)
            s.update(logo="animated", anim=picked) if a else s.update(logo="image", image=picked)
        # a kind without a (still existing) file takes the first one there is
        for key, anim in (("image", False), ("anim", True)):
            have = [g["path"] for g in pics if g["animated"] == anim]
            if s[key] not in have: s[key] = have[0] if have else ""
        if cmd in ("set", "add"): write(STATE, json.dumps(s, indent=2) + "\n")
        res = build(s, sys.argv[2] if cmd == "build" and len(sys.argv) > 2 else None)
    if cmd != "build":
        res["gallery"] = pics
        res["modules"] = {k: {"icon": v[0], "name": v[2]} for k, v in MODULES.items()}
        print(json.dumps(res, ensure_ascii=False))

main()
