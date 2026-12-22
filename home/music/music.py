# Now-playing widget for kew: cover art, track info, progress and synced lyrics.
#
# Talks to kew over MPRIS (playerctl). Lyrics come from the .lrc file next to the
# song in ~/Music; if there is none, they are looked up once on lrclib.net and
# cached in ~/.cache/music-widget/lyrics. Covers are drawn with kitty's graphics
# protocol, so this must run inside kitty.
#
# Keys:  space play/pause   n next   p previous   ← → seek 5s   + - volume
#        l lyrics only      ? hints  o open kew  q hide
# Mouse: click the progress bar to seek, click the cover to play/pause,
#        scroll for volume.
import base64
import hashlib
import json
import os
import re
import select
import shutil
import signal
import subprocess
import sys
import termios
import textwrap
import threading
import time
import tty
import unicodedata
import urllib.parse
import urllib.request
from pathlib import Path

# Nix prepends PALETTE / PLAYERCTL / KEW; fallbacks for running it by hand.
PALETTE = globals().get("PALETTE") or {
    "base": "#1d1428", "surface": "#2e2140", "overlay": "#4a3863",
    "text": "#ecdff5", "subtext": "#c9b4df", "muted": "#9a85b3",
    "pink": "#ff8fc6", "purple": "#c3a6ee", "pinkF": "#ff7eb6",
}
PLAYERCTL = globals().get("PLAYERCTL") or "playerctl"
KEW = globals().get("KEW") or "kew"

MUSIC = Path(os.environ.get("MUSIC_DIR", Path.home() / "Music"))
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "music-widget"
STATE = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "music-widget"
AUDIO = {".flac", ".mp3", ".m4a", ".opus", ".ogg", ".wav", ".aac", ".wv", ".webm"}
CLASS = "music-widget"


# ───────────────────────── colours / text ─────────────────────────

def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def fg(c):
    return "\033[38;2;%d;%d;%dm" % c


P = {k: rgb(v) for k, v in PALETTE.items() if isinstance(v, str) and v.startswith("#")}
RESET, BOLD, ITAL = "\033[0m", "\033[1m", "\033[3m"


def cw(ch):
    if unicodedata.combining(ch):
        return 0
    return 2 if unicodedata.east_asian_width(ch) in "WF" else 1


def width(s):
    return sum(cw(c) for c in s)


def fit(s, w):
    """Truncate to w cells with an ellipsis."""
    if width(s) <= w:
        return s
    out, n = [], 0
    for c in s:
        if n + cw(c) > w - 1:
            break
        out.append(c)
        n += cw(c)
    return "".join(out) + "…"


def marquee(s, w, t):
    """Winamp-style scrolling title when it doesn't fit."""
    if width(s) <= w:
        return s
    loop = s + "   ·   "
    i = int(t * 4) % len(loop)
    out, n = [], 0
    for c in (loop[i:] + loop) * 2:
        if n + cw(c) > w:
            break
        out.append(c)
        n += cw(c)
    return "".join(out)


def wrap(s, w):
    if width(s) <= w:
        return [s]
    lines = textwrap.wrap(s, w) or [s]
    return [fit(x, w) for x in lines]


def mmss(sec):
    sec = max(0, int(sec or 0))
    return f"{sec // 60}:{sec % 60:02d}"


def norm(s):
    s = re.sub(r"[\[(](explicit|clean|remaster(ed)?[^\])]*)[\])]", "", s, flags=re.I)
    return re.sub(r"[^0-9a-z]+", "", s.lower())


# ───────────────────────── player ─────────────────────────

FIELDS = ["status", "position", "mpris:length", "xesam:title", "xesam:artist",
          "xesam:album", "xesam:contentCreated", "mpris:artUrl", "volume", "xesam:url"]
FMT = "\x1f".join("{{%s}}" % f for f in FIELDS)


def pctl(*args, capture=False):
    try:
        r = subprocess.run([PLAYERCTL, "-p", "kew", *args], capture_output=True,
                           text=True, timeout=3)
        return r.stdout if capture and r.returncode == 0 else None
    except (OSError, subprocess.TimeoutExpired):
        return None


def poll():
    out = pctl("metadata", "--format", FMT, capture=True)
    if not out:
        return None
    v = dict(zip(FIELDS, out.rstrip("\n").split("\x1f")))

    def num(k):
        try:
            return float(v.get(k) or 0)
        except ValueError:
            return 0.0

    return {
        "status": v.get("status", ""),
        "pos": num("position") / 1e6,
        "len": num("mpris:length") / 1e6,
        "title": v.get("xesam:title", "") or "Unknown title",
        "artist": v.get("xesam:artist", ""),
        "album": v.get("xesam:album", ""),
        "year": (v.get("xesam:contentCreated", "") or "")[:4],
        "art": v.get("mpris:artUrl", ""),
        "url": v.get("xesam:url", ""),
        "volume": num("volume") if v.get("volume") else None,
    }


# ───────────────────────── library lookup ─────────────────────────

_index = None


def index():
    global _index
    if _index is None:
        _index = {}
        for root, _, files in os.walk(MUSIC):
            for f in files:
                p = Path(root, f)
                if p.suffix.lower() in AUDIO:
                    stem = re.sub(r"^\d+[\s.\-_]*", "", p.stem)
                    _index.setdefault(norm(stem), []).append(p)
    return _index


def find_track(t):
    if t["url"].startswith("file://"):
        p = Path(urllib.parse.unquote(t["url"][7:]))
        if p.exists():
            return p
    cands = index().get(norm(t["title"]), [])
    if not cands:
        return None
    al, ar = norm(t["album"]), norm(t["artist"])

    def score(p):
        where = norm(str(p.relative_to(MUSIC).parent))
        return (al and al in where) * 2 + (ar and ar in where)

    return max(cands, key=score)


# ───────────────────────── lyrics ─────────────────────────

TS = re.compile(r"\[(\d+):(\d+(?:[.:]\d+)?)\]")


def parse_lrc(text):
    """-> (synced, [(seconds|None, line)])"""
    offset = 0.0
    m = re.search(r"\[offset:\s*([+-]?\d+)\]", text, re.I)
    if m:
        offset = int(m.group(1)) / 1000
    timed, plain = [], []
    for raw in text.splitlines():
        stamps = TS.findall(raw)
        body = TS.sub("", raw).strip()
        if stamps:
            for mm, ss in stamps:
                timed.append((int(mm) * 60 + float(ss.replace(":", ".")) - offset, body))
        elif not re.match(r"^\[[a-z]+:.*\]$", raw.strip(), re.I) and raw.strip():
            plain.append((None, raw.strip()))
    if timed:
        timed.sort(key=lambda x: x[0])
        return True, timed
    return False, plain


def lrclib(t):
    """Fetch from lrclib.net once per song; cache hits and misses."""
    CACHE.joinpath("lyrics").mkdir(parents=True, exist_ok=True)
    key = hashlib.sha1(f"{norm(t['artist'])}|{norm(t['title'])}".encode()).hexdigest()[:16]
    hit, miss = CACHE / "lyrics" / f"{key}.lrc", CACHE / "lyrics" / f"{key}.none"
    if hit.exists():
        return hit.read_text(errors="replace")
    if miss.exists() and time.time() - miss.stat().st_mtime < 7 * 86400:
        return None
    clean = lambda s: re.sub(r"\s*[\[(](explicit|clean)[\])]", "", s, flags=re.I).strip()
    q = {"artist_name": t["artist"], "track_name": clean(t["title"])}
    tries = [dict(q, album_name=clean(t["album"]), duration=round(t["len"]))]
    tries.append(q)
    for params in tries:
        url = ("https://lrclib.net/api/get?" if "duration" in params
               else "https://lrclib.net/api/search?") + urllib.parse.urlencode(params)
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "music-widget/1.0"})
            with urllib.request.urlopen(req, timeout=8) as r:
                data = json.load(r)
        except Exception:
            continue
        if isinstance(data, list):
            data = next((d for d in data if d.get("syncedLyrics")), data[0] if data else None)
        if data:
            text = data.get("syncedLyrics") or data.get("plainLyrics")
            if data.get("instrumental"):
                text = "[00:00.00]♪ instrumental ♪"
            if text:
                hit.write_text(text)
                return text
    miss.touch()
    return None


# ───────────────────────── cover art ─────────────────────────

def cover_png(t, track):
    """Rounded PNG of the cover in the cache + an accent colour taken from it."""
    src = None
    if t["art"].startswith("file://"):
        p = Path(urllib.parse.unquote(t["art"][7:]))
        if p.exists():
            src = p
    if src is None and track:
        for d in (track.parent, track.parent.parent):
            for n in ("cover", "folder", "front", "album", "Cover", "Folder", "Front"):
                for ext in (".jpg", ".jpeg", ".png", ".webp"):
                    if (d / (n + ext)).exists():
                        src = d / (n + ext)
                        break
                if src:
                    break
            if src:
                break
    if src is None:
        return None, None
    try:
        from PIL import Image, ImageDraw
        out = CACHE / "covers"
        out.mkdir(parents=True, exist_ok=True)
        dst = out / (hashlib.sha1(Path(src).read_bytes()).hexdigest()[:16] + ".png")
        img = Image.open(src).convert("RGB")
        small = img.resize((24, 24))
        if not dst.exists():
            s = 480
            w, h = img.size
            m = min(w, h)
            img = img.crop(((w - m) // 2, (h - m) // 2, (w + m) // 2, (h + m) // 2)).resize((s, s))
            mask = Image.new("L", (s, s), 0)
            ImageDraw.Draw(mask).rounded_rectangle((0, 0, s - 1, s - 1), radius=s // 14, fill=255)
            img.putalpha(mask)
            img.save(dst)
        return dst, accent_from(small)
    except Exception:
        return None, None


def accent_from(img):
    import colorsys
    best, bs = None, 0
    for r, g, b in img.getdata():
        h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
        score = s * (1 - abs(l - 0.55))
        if score > bs:
            best, bs = (h, s), score
    if not best or bs < 0.15:
        return None
    r, g, b = colorsys.hls_to_rgb(best[0], 0.78, min(1, max(0.55, best[1])))
    return (round(r * 255), round(g * 255), round(b * 255))


def kitty_image(path, col, row, cols, rows):
    data = base64.standard_b64encode(str(path).encode()).decode()
    return (f"\033[{row + 1};{col + 1}H"
            f"\033_Ga=T,f=100,t=f,i=7,p=1,c={cols},r={rows},C=1,q=2;{data}\033\\")


CLEAR_IMG = "\033_Ga=d,d=I,i=7,q=2\033\\"


# ───────────────────────── window geometry ─────────────────────────

def save_geometry():
    try:
        out = subprocess.run(["hyprctl", "clients", "-j"], capture_output=True, text=True,
                             timeout=2).stdout
        w = next(c for c in json.loads(out) if c.get("class") == CLASS)
        STATE.mkdir(parents=True, exist_ok=True)
        (STATE / "geometry").write_text("%d %d %d %d\n" % (*w["at"], *w["size"]))
    except Exception:
        pass


# ───────────────────────── widget ─────────────────────────

class Widget:
    def __init__(self):
        self.t = None          # latest poll
        self.synced_at = 0.0   # monotonic time of that poll
        self.key = None        # current track identity
        self.track = None
        self.cover = None
        self.accent = None
        self.lyrics = (False, [])
        self.lyr_state = "none"   # none | loading | ok | missing
        self.lyrics_only = False
        self.hints = False
        self.size = None
        self.prev_rows = {}
        self.need_full = True
        self.geom = {}
        self.lock = threading.Lock()

    # position interpolated between polls
    def pos(self):
        t = self.t
        if not t:
            return 0
        p = t["pos"]
        if t["status"] == "Playing":
            p += time.monotonic() - self.synced_at
        return min(p, t["len"] or p)

    def refresh(self):
        t = poll()
        self.synced_at = time.monotonic()
        key = t and (t["title"], t["artist"], t["album"])
        if key != self.key:
            self.key = key
            self.need_full = True
            self.cover = self.accent = None
            self.lyrics, self.lyr_state = (False, []), "none"
            if t:
                self.track = find_track(t)
                self.cover, self.accent = cover_png(t, self.track)
                self.load_lyrics(t, key)
        self.t = t

    def load_lyrics(self, t, key):
        lrc = self.track and self.track.with_suffix(".lrc")
        if lrc and lrc.exists():
            self.lyrics = parse_lrc(lrc.read_text(errors="replace"))
            self.lyr_state = "ok" if self.lyrics[1] else "missing"
            return
        self.lyr_state = "loading"

        def bg():
            text = lrclib(t)
            with self.lock:
                if self.key != key:
                    return
                self.lyrics = parse_lrc(text) if text else (False, [])
                self.lyr_state = "ok" if self.lyrics[1] else "missing"

        threading.Thread(target=bg, daemon=True).start()

    # ── drawing ──
    def frame(self, cols, rows):
        """-> {row: (col, text)} plus cover placement."""
        out = {}
        acc = self.accent or P.get("pink")
        put = lambda r, c, s: out.__setitem__(r, (c, s)) if 0 <= r < rows else None
        t, now = self.t, time.monotonic()

        if not t:
            mid = rows // 2 - 1
            for i, (s, col) in enumerate([
                ("󰝛  nothing playing", P["subtext"]),
                ("press o to open kew", P["muted"]),
            ]):
                put(mid + i, max(0, (cols - width(s)) // 2), fg(col) + s + RESET)
            self.geom = {}
            return out, None

        cover_cols = 0
        top = 0
        if not self.lyrics_only and cols >= 30 and rows >= 10:
            cover_cols = max(10, min(cols // 3, 18))
            cover_rows = max(4, round(cover_cols * self.cell_ratio()))
            cover_rows = min(cover_rows, rows // 2)
            x = cover_cols + 2
            w = cols - x - 1
            glyph = {"Playing": "󰐊", "Paused": "󰏤", "Stopped": "󰓛"}.get(t["status"], "󰓛")
            info = [
                BOLD + fg(acc) + marquee(t["title"], w, now) + RESET,
                fg(P["text"]) + fit(t["artist"], w) + RESET,
                fg(P["muted"]) + ITAL + fit(" · ".join(x for x in (t["album"], t["year"]) if x), w) + RESET,
                "",
                fg(acc) + glyph + "  " + fg(P["text"]) + mmss(self.pos())
                + fg(P["muted"]) + " / " + mmss(t["len"]) + RESET,
            ]
            if t["volume"] is not None:
                info.append(fg(P["muted"]) + f"󰕾  {round(t['volume'] * 100)}%" + RESET)
            pad = max(0, (cover_rows - len(info)) // 2)
            for i, s in enumerate(info):
                put(pad + i, x, s)
            self.geom["cover"] = (0, 0, cover_cols, cover_rows)
            top = cover_rows + 1
        else:
            # compact header: one line
            s = fit(f"{t['title']} — {t['artist']}", cols - 2)
            put(0, 1, BOLD + fg(acc) + s + RESET)
            top = 1
            self.geom.pop("cover", None)

        # progress bar
        bw = cols - 2
        frac = (self.pos() / t["len"]) if t["len"] else 0
        done = min(bw, int(frac * bw))
        bar = fg(acc) + "━" * done + fg(P["pinkF"] if not self.accent else acc) + "●" \
            + fg(P["overlay"]) + "━" * max(0, bw - done - 1) + RESET
        put(top, 1, bar)
        self.geom["bar"] = (top, 1, bw)

        # lyrics
        ly_top = top + 2
        ly_bot = rows - (2 if self.hints else 1)
        self.draw_lyrics(put, cols, ly_top, ly_bot, acc)

        if self.hints:
            h = "␣ play  n/p skip  ←→ seek  +- vol  l lyrics  o kew  q hide"
            put(rows - 1, 1, fg(P["muted"]) + fit(h, cols - 2) + RESET)

        cover = None
        if cover_cols:
            cover = (self.cover, 0, 0, cover_cols, cover_rows)
        return out, cover

    def draw_lyrics(self, put, cols, top, bot, acc):
        h = bot - top
        if h <= 0:
            return
        w = cols - 4
        centre = lambda r, s, style: put(r, max(0, (cols - width(s)) // 2), style + s + RESET)
        with self.lock:
            synced, lines = self.lyrics
            state = self.lyr_state
        if state == "loading":
            centre(top + h // 2, "looking for lyrics…", fg(P["muted"]) + ITAL)
            return
        if not lines:
            centre(top + h // 2, "no lyrics", fg(P["muted"]) + ITAL)
            return

        pos = self.pos()
        if synced:
            cur = -1
            for i, (ts, _) in enumerate(lines):
                if ts <= pos + 0.25:
                    cur = i
                else:
                    break
        else:
            cur = None

        # wrap every line, remember where the current one sits
        rendered, cur_row = [], 0
        for i, (_, text) in enumerate(lines):
            text = text or "♪"
            if i == cur:
                cur_row = len(rendered)
            for part in wrap(text, w):
                rendered.append((i, part))

        if synced:
            start = cur_row - h // 3 if cur >= 0 else 0
        else:
            frac = pos / self.t["len"] if self.t["len"] else 0
            start = int(frac * max(0, len(rendered) - h // 2))
        start = max(0, min(start, max(0, len(rendered) - h)))

        for r in range(h):
            j = start + r
            if j >= len(rendered):
                break
            i, part = rendered[j]
            if not synced:
                style = fg(P["subtext"])
            elif i == cur:
                style = BOLD + fg(acc)
            elif i < cur:
                style = fg(P["overlay"])
            else:
                dist = i - max(cur, 0)
                style = fg(mix(P["text"], P["overlay"], min(1, (dist - 1) / 6)))
            centre(top + r, part, style)

    def cell_ratio(self):
        """cell width / cell height, so the cover is square."""
        try:
            import fcntl
            import struct
            r, c, xp, yp = struct.unpack("HHHH", fcntl.ioctl(1, termios.TIOCGWINSZ, b"\0" * 8))
            if xp and yp:
                return (xp / c) / (yp / r)
        except Exception:
            pass
        return 0.48

    def draw(self):
        cols, rows = shutil.get_terminal_size()
        if (cols, rows) != self.size:
            self.size = (cols, rows)
            self.need_full = True
        out, cover = self.frame(cols, rows)
        buf = []
        if self.need_full:
            buf.append(CLEAR_IMG + "\033[H\033[2J")
            self.prev_rows = {}
            if cover:
                path, c, r, cc, rr = cover
                if path:
                    buf.append(kitty_image(path, c, r, cc, rr))
                else:
                    box = fg(P["overlay"])
                    for i in range(rr):
                        ch = "♪" if i == rr // 2 else " "
                        line = " " * (cc // 2 - 1) + ch
                        buf.append(f"\033[{r + i + 1};{c + 1}H\033[48;2;%d;%d;%dm" % P["surface"]
                                   + box + line.ljust(cc) + RESET)
            self.need_full = False
        cover_w = (cover[3] + 1) if cover else 0
        cover_h = cover[4] if cover else 0
        for r in range(rows):
            line = out.get(r)
            if self.prev_rows.get(r) == line:
                continue
            self.prev_rows[r] = line
            c0 = cover_w if r < cover_h else 0
            buf.append(f"\033[{r + 1};{c0 + 1}H\033[K")
            if line:
                c, s = line
                buf.append(f"\033[{r + 1};{max(c, c0) + 1}H{s}")
        if buf:
            sys.stdout.write("".join(buf))
            sys.stdout.flush()

    # ── input ──
    def seek(self, delta):
        if self.t:
            pctl("position", f"{abs(delta)}{'+' if delta > 0 else '-'}")
            self.refresh()

    def seek_to(self, sec):
        pctl("position", str(max(0, sec)))
        self.refresh()

    def volume(self, d):
        pctl("volume", f"{abs(d)}{'+' if d > 0 else '-'}")
        self.refresh()

    def act(self, k):
        if k in ("q", "Q", "\033"):
            raise SystemExit
        if k == " ":
            pctl("play-pause")
        elif k in ("n", "N", ">"):
            pctl("next")
        elif k in ("p", "P", "b", "<"):
            pctl("previous")
        elif k in ("\033[C", "L"):
            self.seek(5)
        elif k in ("\033[D", "H"):
            self.seek(-5)
        elif k in ("+", "=", "\033[A"):
            self.volume(0.05)
        elif k in ("-", "_", "\033[B"):
            self.volume(-0.05)
        elif k == "l":
            self.lyrics_only = not self.lyrics_only
            self.need_full = True
        elif k == "?":
            self.hints = not self.hints
            self.need_full = True
        elif k == "o":
            subprocess.Popen(["kitty", "--class", "kew", "--title", "kew", KEW],
                             start_new_session=True, stdout=subprocess.DEVNULL,
                             stderr=subprocess.DEVNULL)
        elif k.startswith("\033[<"):
            self.mouse(k)
        self.refresh()

    def mouse(self, k):
        m = re.match(r"\033\[<(\d+);(\d+);(\d+)([Mm])", k)
        if not m or m.group(4) != "M":
            return
        b, x, y = int(m.group(1)), int(m.group(2)) - 1, int(m.group(3)) - 1
        if b == 64:
            return self.volume(0.05)
        if b == 65:
            return self.volume(-0.05)
        if b != 0:
            return
        bar = self.geom.get("bar")
        if bar and self.t and self.t["len"] and abs(y - bar[0]) <= 0 and bar[1] <= x < bar[1] + bar[2]:
            self.seek_to((x - bar[1]) / bar[2] * self.t["len"])
            return
        cov = self.geom.get("cover")
        if cov and y < cov[3] and x < cov[2]:
            pctl("play-pause")

    def run(self):
        fd = sys.stdin.fileno()
        old = termios.tcgetattr(fd)
        tty.setcbreak(fd)
        sys.stdout.write("\033]2;music\007\033[?25l\033[?1000h\033[?1006h")
        signal.signal(signal.SIGWINCH, lambda *_: setattr(self, "need_full", True))
        last_poll = 0
        try:
            while True:
                if time.monotonic() - last_poll > 1:
                    self.refresh()
                    last_poll = time.monotonic()
                self.draw()
                try:
                    ready, _, _ = select.select([fd], [], [], 0.2)
                except InterruptedError:
                    continue
                if ready:
                    data = os.read(fd, 64).decode(errors="ignore")
                    for k in re.findall(r"\033\[<[\d;]+[Mm]|\033\[[A-D]|\033|.", data, re.S):
                        self.act(k)
                    last_poll = time.monotonic()
        except (KeyboardInterrupt, SystemExit):
            pass
        finally:
            termios.tcsetattr(fd, termios.TCSADRAIN, old)
            sys.stdout.write(CLEAR_IMG + "\033[?1000l\033[?1006l\033[?25h\033[0m\033[2J\033[H")
            sys.stdout.flush()
            save_geometry()


def main():
    if len(sys.argv) > 1 and sys.argv[1] in ("-h", "--help"):
        print(__doc__ or open(__file__).read().split("\nimport")[0])
        return
    Widget().run()


if __name__ == "__main__":
    main()
