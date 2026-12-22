USAGE = """tasks — ~/notes/tasks.md -> Google Calendar + terminal views.

  tasks              print today's tasks
  tasks widget       live today view (what the pinned kitty widget runs)
  tasks week [+N]    time-block week view (h/l or arrows: prev/next, t: today,
                     e: edit tasks.md, r: refresh, q: quit). +1 = next week
  tasks auth         one-time Google sign-in
  tasks sync [-n]    push tasks.md to Google Calendar (-n: dry run)
"""
import json
import os
import re
import sys
import time
import select
import hashlib
import threading
import subprocess
from dataclasses import dataclass
from datetime import date, datetime, timedelta, timezone, time as dtime
from pathlib import Path

HOME = Path.home()
TASKS = Path(os.environ.get("TASKS_FILE", HOME / "notes/tasks.md"))
CONF = Path(os.environ.get("XDG_CONFIG_HOME", HOME / ".config")) / "tasks-sync"
STATE = Path(os.environ.get("XDG_STATE_HOME", HOME / ".local/state")) / "tasks-sync"
CLIENT_SECRET = CONF / "client_secret.json"
TOKEN = STATE / "token.json"
ANCHORS = STATE / "anchors.json"  # first week each recurring line was seen
SCOPES = ["https://www.googleapis.com/auth/calendar.events"]
MARKER = "[tasks.md]"  # every event this tool owns has this description

# Nix prepends PALETTE (home/palette.nix); these are the same values as a fallback.
PALETTE = globals().get("PALETTE") or {
    "base": "#1d1428", "mantle": "#170f20", "surface": "#2e2140", "overlay": "#4a3863",
    "text": "#ecdff5", "subtext": "#c9b4df", "muted": "#9a85b3", "onFill": "#1d1428",
    "pink": "#ff8fc6", "red": "#f58aa8", "green": "#8fdcc0", "cyan": "#9adfe6",
    "pinkF": "#ff7eb6", "purpleF": "#a779e0", "lavenderF": "#c3a6ee", "blueF": "#8fb4f0",
    "mintF": "#8fdcc0", "peachF": "#ffb89a", "yellowF": "#f5d58a", "redF": "#f58aa8",
    "magentaF": "#d65bc0",
}

DATE_RE = re.compile(r"\d{4}-\d{2}-\d{2}")
ITEM_RE = re.compile(r"^\s*[-*+]\s+(?:\[(?P<chk>[ xX])\]\s+)?(?P<text>.+?)\s*$")
TIME_RE = re.compile(r"^(?P<s>\d{1,2}:\d{2})(?:\s*-\s*(?P<e>\d{1,2}:\d{2}))?\s+(?P<rest>.+)$")
RECUR_HEAD_RE = re.compile(r"recurring|repeat|routine|every", re.I)
DAYNAMES = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]
_D = r"(?:mon|tue|wed|thu|fri|sat|sun)[a-z]*"
DAYSPEC_RE = re.compile(
    rf"^(?:every\s+)?(?P<spec>daily|every\s*day|weekdays|weekends|{_D}(?:\s*[-,/]\s*{_D})*)\s+(?P<rest>.+)$",
    re.I)
BOUND_RE = re.compile(r"\(?\s*\b(from|until)\s+(\d{4}-\d{2}-\d{2})\s*\)?", re.I)


@dataclass(frozen=True)
class Task:
    start: date
    end: date  # inclusive last day
    text: str
    done: bool = False
    t_start: str | None = None  # "HH:MM" for timed tasks
    t_end: str | None = None
    line: int = 0
    checkbox: bool = True  # False: a plain "- thing" event, not something to tick off

    @property
    def summary(self):
        return ("✓ " if self.done else "") + self.text


@dataclass(frozen=True)
class Recur:
    days: tuple  # weekday numbers, Mon=0
    text: str
    t_start: str | None = None
    t_end: str | None = None
    start: date | None = None  # "from"
    until: date | None = None
    line: int = 0

    @property
    def key(self):  # identity for the anchor store (ignores from/until edits)
        return f"{','.join(map(str, self.days))}|{self.t_start}|{self.t_end}|{self.text}"

    def anchor(self, anchors):
        if self.start:
            return self.start
        a = anchors.get(self.key)
        return date.fromisoformat(a) if a else monday(date.today())

    def occurs(self, day, anchors):
        return (self.anchor(anchors) <= day and (self.until is None or day <= self.until)
                and day.weekday() in self.days)


def monday(d):
    return d - timedelta(days=d.weekday())


def parse_days(spec):
    spec = spec.lower().replace(" ", "")
    if spec in ("daily", "everyday"):
        return tuple(range(7))
    if spec == "weekdays":
        return tuple(range(5))
    if spec == "weekends":
        return (5, 6)
    days = set()
    for part in re.split(r"[,/]", spec):
        ends = [DAYNAMES.index(p[:3]) for p in part.split("-")]
        a, b = ends[0], ends[-1]
        days.update(range(a, b + 1) if a <= b else [*range(a, 7), *range(0, b + 1)])
    return tuple(sorted(days))


def parse(path=None):
    """Return (tasks, recurring, warnings)."""
    path = path or TASKS
    tasks, recurs, warnings = [], [], []
    if not path.exists():
        return tasks, recurs, [f"{path} does not exist"]
    text = path.read_text()
    text = re.sub(r"<!--.*?-->", lambda m: "\n" * m.group().count("\n"), text, flags=re.S)
    span, recur_mode = None, False
    for n, raw in enumerate(text.splitlines(), 1):
        if raw.lstrip().startswith("#"):
            found = DATE_RE.findall(raw)
            span, recur_mode = None, False
            if found:
                try:
                    d = [date.fromisoformat(x) for x in found[:2]]
                except ValueError as e:
                    warnings.append(f"line {n}: bad date ({e})")
                    continue
                span = (d[0], d[-1])
                if span[1] < span[0]:
                    warnings.append(f"line {n}: range ends before it starts")
                    span = None
            elif RECUR_HEAD_RE.search(raw):
                recur_mode = True
            continue
        m = ITEM_RE.match(raw)
        if not m:
            continue
        body = m["text"]
        if recur_mode:
            r = parse_recur(body, n)
            if isinstance(r, str):
                warnings.append(r)
            else:
                recurs.append(r)
            continue
        if span is None:
            warnings.append(f"line {n}: task outside a dated heading, skipped")
            continue
        t_s = t_e = None
        tm = TIME_RE.match(body)
        if tm:
            t_s, t_e, body = tm["s"], tm["e"], tm["rest"]
        tasks.append(Task(span[0], span[1], body, (m["chk"] or " ") in "xX", t_s, t_e, n,
                          m["chk"] is not None))
    return tasks, recurs, warnings


def parse_recur(body, n):
    bounds = {k.lower(): date.fromisoformat(v) for k, v in BOUND_RE.findall(body)}
    body = BOUND_RE.sub("", body).strip()
    m = DAYSPEC_RE.match(body)
    if not m:
        return (f"line {n}: recurring line should start with days, "
                f"e.g. 'mon,wed 09:00-10:00 Gym' or 'daily 22:30 Journal'")
    try:
        days = parse_days(m["spec"])
    except ValueError:
        return f"line {n}: unknown day in '{m['spec']}'"
    rest, t_s, t_e = m["rest"], None, None
    tm = TIME_RE.match(rest)
    if tm:
        t_s, t_e, rest = tm["s"], tm["e"], tm["rest"]
    return Recur(days, rest.strip(), t_s, t_e, bounds.get("from"), bounds.get("until"), n)


def load_anchors():
    try:
        return json.loads(ANCHORS.read_text())
    except Exception:
        return {}


def hm(s):
    h, m = s.split(":")
    return int(h) * 60 + int(m)


# ───────────────────────── occurrences (shared by both views) ─────────────────────────

@dataclass
class Item:
    title: str
    kind: str  # task | event | recur | gcal
    d0: date  # first day shown
    d1: date  # last day shown (inclusive)
    s: int | None = None  # minutes after midnight; None = all-day
    e: int | None = None
    done: bool = False
    o0: date | None = None  # original span, for "day 3/9"
    o1: date | None = None


def timed(t_s, t_e):
    s = hm(t_s)
    e = hm(t_e) if t_e else s + 60
    return s, (e if e > s else 24 * 60)


def items_between(d0, d1, tasks, recurs, anchors):
    out = []
    for t in tasks:
        if t.t_start:
            if d0 <= t.start <= d1:
                s, e = timed(t.t_start, t.t_end)
                out.append(Item(t.text, "task" if t.checkbox else "event", t.start, t.start,
                                s, e, t.done))
        elif t.start <= d1 and t.end >= d0:
            out.append(Item(t.text, "task" if t.checkbox else "event", max(t.start, d0),
                            min(t.end, d1), done=t.done, o0=t.start, o1=t.end))
    day = d0
    while day <= d1:
        for r in recurs:
            if r.occurs(day, anchors):
                s, e = timed(r.t_start, r.t_end) if r.t_start else (None, None)
                out.append(Item(r.text, "recur", day, day, s, e))
        day += timedelta(days=1)
    return out


# ───────────────────────── today view / widget ─────────────────────────

C = {k: f"\033[{v}m" for k, v in dict(
    r="0", b="1", dim="2", strike="9", red="31", green="32", yellow="33",
    blue="34", magenta="35", cyan="36").items()}


def fmt_item(it, day):
    if it.kind == "recur":
        box = f"{C['cyan']}↻{C['r']}"
    elif it.kind == "event":
        box = f"{C['blue']}•{C['r']}"
    else:
        box = f"{C['green']}✔{C['r']}" if it.done else f"{C['magenta']}○{C['r']}"
    text = f"{C['dim']}{C['strike']}{it.title}{C['r']}" if it.done else it.title
    when = ""
    if it.s is not None:
        end = f"–{it.e // 60:02d}:{it.e % 60:02d}" if it.e - it.s != 60 else ""
        when = f"{C['cyan']}{it.s // 60:02d}:{it.s % 60:02d}{end}{C['r']} "
    extra = ""
    if it.o0 and it.o0 != it.o1:
        extra = f" {C['dim']}(day {(day - it.o0).days + 1}/{(it.o1 - it.o0).days + 1}){C['r']}"
    return f" {box} {when}{text}{extra}"


def render(width=60, lookahead=4):
    tasks, recurs, warnings = parse()
    anchors = load_anchors()
    today = date.today()
    out = [f"{C['b']}{C['magenta']}{today:%A}{C['r']} {C['dim']}{today:%d %b}{C['r']}",
           f"{C['dim']}{'─' * max(10, width - 2)}{C['r']}"]
    todays = sorted(items_between(today, today, tasks, recurs, anchors),
                    key=lambda i: (i.s is not None, i.s or 0))
    if todays:
        out += [fmt_item(i, today) for i in todays]
        mine = [i for i in todays if i.kind == "task"]
        if mine:
            out.append(f"{C['dim']} {sum(not i.done for i in mine)} left of {len(mine)}{C['r']}")
    else:
        out.append(f" {C['dim']}nothing planned today{C['r']}")

    upcoming = []
    for n in range(1, 30):
        d = today + timedelta(days=n)
        # tomorrow shows everything on it; later days only show what starts then
        items = [t for t in tasks if t.start <= d <= t.end and (t.start == d or n == 1)]
        if items:
            upcoming.append((d, items))
        if len(upcoming) >= lookahead:
            break
    if upcoming:
        out += ["", f"{C['b']}{C['blue']}Next up{C['r']}"]
        for d, items in upcoming:
            label = "Tomorrow" if d == today + timedelta(days=1) else f"{d:%a %d}"
            for k, t in enumerate(items):  # one task per line so nothing gets cut off
                when = f"{C['cyan']}{t.t_start}{C['r']} " if t.t_start else ""
                out.append(f" {C['yellow']}{(label if k == 0 else ''):<8}{C['r']} {when}{t.summary}")
    for w in warnings:
        out.append(f"{C['red']} ⚠ {w}{C['r']}")
    return out


ANSI_RE = re.compile(r"\033\[[0-9;]*m")


def clip(line, width):
    """Truncate a line with ANSI codes to `width` visible chars."""
    vis, res, i = 0, [], 0
    while i < len(line):
        if line[i] == "\033":
            j = line.index("m", i) + 1
            res.append(line[i:j])
            i = j
            continue
        if vis >= width - 1 and len(ANSI_RE.sub("", line[i:])) > 1:
            res.append("…")
            break
        res.append(line[i])
        vis += 1
        i += 1
    return "".join(res) + C["r"]


def widget():
    sys.stdout.write("\033[?25l")  # hide cursor
    last = None
    try:
        while True:
            try:
                mtime = TASKS.stat().st_mtime
            except FileNotFoundError:
                mtime = None
            key = (mtime, datetime.now().strftime("%Y-%m-%d %H"), os.get_terminal_size())
            if key != last:
                last = key
                cols, rows = key[2]
                lines = [clip(ln, cols) for ln in render(cols)][:rows]
                sys.stdout.write("\033[H\033[2J" + "\n".join(lines))
                sys.stdout.flush()
            time.sleep(1)
    except KeyboardInterrupt:
        pass
    finally:
        sys.stdout.write("\033[?25h")


# ───────────────────────── week view ─────────────────────────

def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    """Blend colour a toward b by t (0..1)."""
    ra, rb = rgb(a), rgb(b)
    return "#" + "".join(f"{round(x + (y - x) * t):02x}" for x, y in zip(ra, rb))


P = PALETTE
# subject colours; mint (repeating) and blue (Google) are kept out so the legend holds
FILLS = [P["pinkF"], P["lavenderF"], P["peachF"], P["yellowF"], P["redF"], P["purpleF"],
         P["magentaF"]]


def colour_for(it):
    if it.kind == "gcal":
        return P["blueF"]
    if it.kind == "recur":
        return P["mintF"]
    # same subject (first word) -> same colour all week, e.g. every "OS ..." block
    subject = (it.title.split() or ["?"])[0].lower()
    return FILLS[int(hashlib.md5(subject.encode()).hexdigest(), 16) % len(FILLS)]


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.cells = [[(" ", None, None, "")] * w for _ in range(h)]

    def put(self, x, y, text, fg=None, bg=None, style=""):
        if not 0 <= y < self.h:
            return
        for i, ch in enumerate(text):
            if 0 <= x + i < self.w:
                cur = self.cells[y][x + i]
                self.cells[y][x + i] = (ch, fg, bg if bg is not None else cur[2], style)

    def fill(self, x, y, w, h, bg):
        for yy in range(y, y + h):
            self.put(x, yy, " " * w, None, bg)

    def get_bg(self, x, y):
        return self.cells[y][x][2] if 0 <= y < self.h and 0 <= x < self.w else None

    def render(self):
        lines = []
        for row in self.cells:
            out, prev = [], None
            for ch, fg, bg, st in row:
                sig = (fg, bg, st)
                if sig != prev:
                    codes = ["0"]
                    if st:
                        codes.append(st)
                    if fg:
                        codes.append("38;2;%d;%d;%d" % rgb(fg))
                    if bg:
                        codes.append("48;2;%d;%d;%d" % rgb(bg))
                    out.append(f"\033[{';'.join(codes)}m")
                    prev = sig
                out.append(ch)
            lines.append("".join(out) + "\033[0m")
        return "\n".join(lines)


def fit(text, w):
    return text if len(text) <= w else (text[:max(0, w - 1)] + "…" if w > 0 else "")


def gcal_items(d0, d1):
    """Other events on Google Calendar this week (not the ones tasks.md owns)."""
    svc = service()
    lo = datetime.combine(d0, dtime()).astimezone().isoformat()
    hi = datetime.combine(d1 + timedelta(days=1), dtime()).astimezone().isoformat()
    out, token = [], None
    while True:
        resp = svc.events().list(calendarId="primary", singleEvents=True, timeMin=lo, timeMax=hi,
                                 maxResults=250, pageToken=token).execute()
        for ev in resp.get("items", []):
            if is_ours(ev) or ev.get("status") == "cancelled":
                continue
            title = ev.get("summary", "(busy)")
            st, en = ev.get("start", {}), ev.get("end", {})
            if "date" in st:
                a = date.fromisoformat(st["date"])
                b = date.fromisoformat(en["date"]) - timedelta(days=1)
                out.append(Item(title, "gcal", max(a, d0), min(b, d1), o0=a, o1=b))
            else:
                s = datetime.fromisoformat(st["dateTime"].replace("Z", "+00:00")).astimezone()
                e = datetime.fromisoformat(en["dateTime"].replace("Z", "+00:00")).astimezone()
                em = e.hour * 60 + e.minute if e.date() == s.date() else 24 * 60
                out.append(Item(title, "gcal", s.date(), s.date(), s.hour * 60 + s.minute,
                                max(em, s.hour * 60 + s.minute + 15)))
        token = resp.get("nextPageToken")
        if not token:
            return out


def draw_week(cols, rows, d0, extra=None, status=""):
    tasks, recurs, warnings = parse()
    anchors = load_anchors()
    d1 = d0 + timedelta(days=6)
    items = items_between(d0, d1, tasks, recurs, anchors) + list(extra or [])
    now = datetime.now()
    today = now.date()
    cv = Canvas(cols, rows)
    G = 7  # time gutter
    W = max(8, (cols - G) // 7)
    xs = [G + i * W for i in range(7)]
    today_bg = mix(P["base"], P["surface"], 0.55)

    # header
    wk = f" ◆ Week {d0.isocalendar()[1]} "
    cv.put(1, 0, wk, P["onFill"], P["pinkF"], "1")
    rng = f"{d0:%d %b} – {d1:%d %b %Y}" if d0.month != d1.month else f"{d0.day} – {d1:%d %b %Y}"
    cv.put(2 + len(wk), 0, rng, P["text"], None, "1")
    if status:
        cv.put(cols - len(status) - 1, 0, status,
               P["green"] if status.startswith("●") else P["muted"])

    # day headers
    for i in range(7):
        d = d0 + timedelta(days=i)
        lab = fit(f"{d:%a %d}", W - 2)
        x = xs[i] + 1 + max(0, (W - 1 - len(lab) - 2) // 2)
        if d == today:
            cv.put(x, 2, f" {lab} ", P["onFill"], P["pinkF"], "1")
        else:
            cv.put(x + 1, 2, lab, P["muted"] if d < today else
                   (P["subtext"] if i >= 5 else P["text"]), None, "" if d < today else "1")
    cv.put(0, 3, "─" * cols, P["overlay"])

    # all-day lanes: multi-day items become one bar across columns
    allday = sorted([it for it in items if it.s is None],
                    key=lambda it: ((it.d0 - d0).days, -(it.d1 - it.d0).days))
    lanes, placed, hidden = [], [], [0] * 7
    for it in allday:
        c0, c1 = (it.d0 - d0).days, (it.d1 - d0).days
        for li, last in enumerate(lanes):
            if last < c0:
                lanes[li] = c1
                break
        else:
            li = len(lanes)
            if li >= 4:
                for c in range(c0, c1 + 1):
                    hidden[c] += 1
                continue
            lanes.append(c1)
        placed.append((li, c0, c1, it))
    A = max(1, len(lanes))
    ay = 4
    if not allday:
        cv.put(G, ay, "no all-day items", P["overlay"], None, "3")
    for li, c0, c1, it in placed:
        x, w = xs[c0] + 1, (c1 - c0) * W + W - 2
        col = colour_for(it)
        if it.done:
            fg, bg, st = P["muted"], P["surface"], "9"
        else:
            fg, bg, st = P["onFill"], col if (it.d1 >= today) else mix(col, P["base"], 0.45), "1"
        glyph = {"task": "✓ " if it.done else "○ ", "recur": "↻ "}.get(it.kind, "")
        label = glyph + it.title
        if it.o0 and it.o0 != it.o1:
            label += f"  {it.o0:%d %b} → {it.o1:%d %b}"
        cv.fill(x, ay + li, w, 1, bg)
        cv.put(x + 1, ay + li, fit(label, w - 2), fg, bg, st)
    for c, n in enumerate(hidden):
        if n:
            cv.put(xs[c] + W - 6, ay + A - 1, f"+{n}", P["pink"], None, "1")
    gy0 = ay + A
    cv.put(0, gy0, "┈" * cols, P["overlay"])

    # time grid: fit the hours to the window, widening for early/late items
    timed_items = [it for it in items if it.s is not None]
    h0 = min([7] + [it.s // 60 for it in timed_items])
    h1 = max([23] + [-(-it.e // 60) for it in timed_items])
    gy = gy0 + 1
    grid_rows = max(1, rows - gy - 1)
    if h1 - h0 > grid_rows:  # tiny window: keep the part of the day that matters
        h0 = max(0, min(h0, (now.hour - 2) if d0 <= today <= d1 else h0))
        h1 = min(24, h0 + grid_rows)
    per_row = (h1 - h0) * 60 / grid_rows  # minutes per row: the hours stretch to fill the window

    def row_of(minute):
        return round((minute - h0 * 60) / per_row)

    hour_rows = {row_of(h * 60): h for h in range(h0, h1)}
    for r in range(grid_rows):
        y = gy + r
        if r in hour_rows:
            cv.put(1, y, f"{hour_rows[r]:02d}:00", P["muted"])
        for i in range(7):
            d = d0 + timedelta(days=i)
            cv.put(xs[i], y, "│", P["surface"])
            if d == today:
                cv.fill(xs[i] + 1, y, W - 1, 1, today_bg)
            if r in hour_rows and per_row < 60:
                cv.put(xs[i] + 1, y, "╌" * (W - 1), mix(P["surface"], P["overlay"], 0.4))

    # blocks
    for i in range(7):
        d = d0 + timedelta(days=i)
        day_items = sorted((it for it in timed_items if it.d0 == d), key=lambda it: (it.s, -it.e))
        # split the column only within groups of blocks that actually overlap
        placed_blocks, cluster, cluster_end = [], [], -1

        def flush():
            lane_end = []
            for it in cluster:
                for li, end in enumerate(lane_end):
                    if end <= it.s:
                        lane_end[li] = it.e
                        break
                else:
                    li = len(lane_end)
                    lane_end.append(it.e)
                placed_blocks.append((it, li, len(lane_end)))
            n = len(lane_end)
            placed_blocks[-len(cluster):] = [(it, li, n) for it, li, _ in placed_blocks[-len(cluster):]]

        for it in day_items:
            if cluster and it.s >= cluster_end:
                flush()
                cluster = []
            cluster.append(it)
            cluster_end = max(cluster_end, it.e) if len(cluster) > 1 else it.e
        if cluster:
            flush()
        for it, li, nl in placed_blocks:
            lw = (W - 1) // nl
            r0, r1 = row_of(it.s), row_of(it.e) - 1
            r0, r1 = max(0, r0), min(grid_rows - 1, max(r1, r0))
            if r0 >= grid_rows or r1 < 0:
                continue
            x = xs[i] + 1 + li * lw
            w = max(2, lw - 1 if nl > 1 else W - 2)
            col = colour_for(it)
            past = datetime.combine(d, dtime()) + timedelta(minutes=it.e) < now
            if it.done:
                bg, fg, st = P["surface"], P["muted"], "9"
            else:
                bg = mix(col, P["base"], 0.45) if past else col
                fg, st = P["onFill"], "1"
            cv.fill(x, gy + r0, w, r1 - r0 + 1, bg)
            for y in range(gy + r0, gy + r1 + 1):
                cv.put(x, y, "▎", mix(col, P["base"], 0.6) if not it.done else P["overlay"], bg)
            span = f"{it.s // 60:02d}:{it.s % 60:02d}–{it.e // 60:02d}:{it.e % 60:02d}"
            icon = {"recur": "↻ ", "task": ("✓ " if it.done else "")}.get(it.kind, "")
            if r1 == r0:
                cv.put(x + 1, gy + r0, fit(f"{span[:5]} {icon}{it.title}", w - 1), fg, bg, st)
            else:
                cv.put(x + 1, gy + r0, fit(icon + it.title, w - 1), fg, bg, st)
                cv.put(x + 1, gy + r0 + 1, fit(span, w - 1), mix(fg, bg, 0.35), bg)

    # now line
    if d0 <= today <= d1:
        nm = now.hour * 60 + now.minute
        if h0 * 60 <= nm < h1 * 60:
            y = gy + min(grid_rows - 1, int((nm - h0 * 60) / per_row))
            i = (today - d0).days
            cv.put(0, y, f" {now:%H:%M}", P["red"], None, "1")
            cv.put(xs[i], y, "●", P["red"], None, "1")
            for x in range(xs[i] + 1, xs[i] + W):
                if cv.get_bg(x, y) in (None, today_bg):
                    cv.put(x, y, "━", P["red"], None)

    # footer
    fy = rows - 1
    x = 1
    for k, label in (("h ←", "prev"), ("l →", "next"), ("t", "today"), ("e", "edit"),
                     ("r", "refresh"), ("q", "quit")):
        cv.put(x, fy, f" {k} ", P["text"], P["surface"], "1")
        cv.put(x + len(k) + 3, fy, label, P["muted"])
        x += len(k) + len(label) + 6
    legend = [("task", P["pinkF"]), ("↻ repeating", P["mintF"]), ("google", P["blueF"])]
    lx = cols - sum(len(n) + 4 for n, _ in legend) - 1
    for n, c in legend:
        cv.put(lx, fy, "■", c)
        cv.put(lx + 2, fy, n, P["muted"])
        lx += len(n) + 4
    if warnings:
        cv.put(x + 2, fy, fit(f"⚠ {warnings[0]}", lx - x - 4), P["red"])
    return cv.render()


def week(offset=0):
    base = monday(date.today())
    if not sys.stdout.isatty():
        d0 = base + timedelta(weeks=offset)
        try:
            extra, st = gcal_items(d0, d0 + timedelta(days=6)), "● google"
        except BaseException:
            extra, st = [], "○ local only"
        cols = int(os.environ.get("COLUMNS", 160))
        rows = int(os.environ.get("LINES", 45))
        print(draw_week(cols, rows, d0, extra, st))
        return

    import termios
    import tty
    fd = sys.stdin.fileno()
    old = termios.tcgetattr(fd)
    cache, lock, dirty = {}, threading.Lock(), threading.Event()

    def fetch(d0):
        with lock:
            cache[d0] = (time.time(), None, "◌ syncing…")
        try:
            res = (time.time(), gcal_items(d0, d0 + timedelta(days=6)), "● google")
        except BaseException:
            res = (time.time(), [], "○ offline: local only")
        with lock:
            cache[d0] = res
        dirty.set()

    def enter():
        sys.stdout.write("\033[?1049h\033[?25l")
        tty.setcbreak(fd)

    def leave():
        termios.tcsetattr(fd, termios.TCSADRAIN, old)
        sys.stdout.write("\033[?25h\033[?1049l")
        sys.stdout.flush()

    enter()
    last = None
    try:
        while True:
            base = monday(date.today())
            d0 = base + timedelta(weeks=offset)
            with lock:
                entry = cache.get(d0)
            if entry is None or (entry[1] is not None and time.time() - entry[0] > 300):
                threading.Thread(target=fetch, args=(d0,), daemon=True).start()
                time.sleep(0.02)
                with lock:
                    entry = cache.get(d0)
            try:
                mtime = TASKS.stat().st_mtime
            except FileNotFoundError:
                mtime = None
            size = os.get_terminal_size()
            sig = (d0, mtime, size, datetime.now().strftime("%H:%M"), entry[0], entry[2])
            if sig != last or dirty.is_set():
                dirty.clear()
                last = sig
                frame = draw_week(size.columns, size.lines, d0, entry[1] or [], entry[2])
                sys.stdout.write("\033[H" + frame)
                sys.stdout.flush()
            r, _, _ = select.select([fd], [], [], 0.5)
            if not r:
                continue
            k = os.read(fd, 16).decode(errors="ignore")
            if k in ("q", "Q", "\033"):
                break
            elif k in ("h", "\033[D", "k", "\033[A"):
                offset -= 1
            elif k in ("l", "\033[C", "j", "\033[B", " "):
                offset += 1
            elif k == "t":
                offset = 0
            elif k == "r":
                with lock:
                    cache.pop(d0, None)
            elif k == "e":
                leave()
                subprocess.run([os.environ.get("EDITOR", "nvim"), str(TASKS)])
                enter()
                last = None
    except KeyboardInterrupt:
        pass
    finally:
        leave()


# ───────────────────────── Google Calendar ─────────────────────────

def notify(title, body="", urgent=False):
    """Show one notification bubble, replacing the previous one.

    Failures are sticky (critical); the next successful sync replaces them,
    so a stale "sync failed" never outlives the problem.
    """
    nid_file, failed = STATE / "nid", STATE / "failed"
    try:
        STATE.mkdir(parents=True, exist_ok=True)
        nid = nid_file.read_text().strip() if nid_file.exists() else "0"
        r = subprocess.run(["notify-send", "-a", "tasks", "-p", "-r", nid or "0",
                            "-u", "critical" if urgent else "normal", title, body],
                           timeout=5, check=False, capture_output=True, text=True)
        if r.stdout.strip():
            nid_file.write_text(r.stdout.strip())
        failed.touch() if urgent else failed.unlink(missing_ok=True)
    except Exception:
        pass


def service():
    from google.oauth2.credentials import Credentials
    from google.auth.transport.requests import Request
    from googleapiclient.discovery import build

    if not TOKEN.exists():
        raise SystemExit("not signed in: run `tasks auth`")
    creds = Credentials.from_authorized_user_file(str(TOKEN), SCOPES)
    if not creds.valid:
        creds.refresh(Request())
        TOKEN.write_text(creds.to_json())
    return build("calendar", "v3", credentials=creds, cache_discovery=False)


def auth():
    from google_auth_oauthlib.flow import InstalledAppFlow

    if not CLIENT_SECRET.exists():
        raise SystemExit(f"put your OAuth client JSON at {CLIENT_SECRET} first")
    flow = InstalledAppFlow.from_client_secrets_file(str(CLIENT_SECRET), SCOPES)
    creds = flow.run_local_server(port=0, open_browser=True)
    STATE.mkdir(parents=True, exist_ok=True)
    TOKEN.write_text(creds.to_json())
    TOKEN.chmod(0o600)
    print(f"signed in; token saved to {TOKEN}")


def local_tz():
    tz = os.environ.get("TZ", "").lstrip(":")
    if tz:
        return tz
    p = os.path.realpath("/etc/localtime")
    i = p.find("zoneinfo/")
    return p[i + 9:] if i >= 0 else "UTC"


def is_ours(ev):
    return ((ev.get("description") or "").strip().startswith(MARKER)
            or ev.get("extendedProperties", {}).get("private", {}).get("tasksmd") == "1")


def base_event(summary):
    return {"summary": summary, "description": MARKER,
            "extendedProperties": {"private": {"tasksmd": "1"}}}


def to_event(t):
    ev = base_event(t.summary)
    if t.t_start:
        s = datetime.combine(t.start, datetime.strptime(t.t_start, "%H:%M").time()).astimezone()
        e = (datetime.combine(t.start, datetime.strptime(t.t_end, "%H:%M").time()).astimezone()
             if t.t_end else s + timedelta(hours=1))
        if e <= s:
            e = datetime.combine(t.start + timedelta(days=1), dtime()).astimezone()
        ev["start"], ev["end"] = {"dateTime": s.isoformat()}, {"dateTime": e.isoformat()}
    else:
        ev["start"] = {"date": t.start.isoformat()}
        ev["end"] = {"date": (t.end + timedelta(days=1)).isoformat()}
    return ev


def recur_event(r, anchor):
    first = next(anchor + timedelta(days=i) for i in range(7)
                 if (anchor + timedelta(days=i)).weekday() in r.days)
    if r.until and first > r.until:
        return None
    byday = ",".join(["MO", "TU", "WE", "TH", "FR", "SA", "SU"][d] for d in r.days)
    rule = "RRULE:FREQ=DAILY" if len(r.days) == 7 else f"RRULE:FREQ=WEEKLY;BYDAY={byday}"
    ev = base_event(r.text)
    if r.t_start:
        s, e = timed(r.t_start, r.t_end)
        tz = local_tz()
        sd = datetime.combine(first, dtime()) + timedelta(minutes=s)
        ed = datetime.combine(first, dtime()) + timedelta(minutes=e)
        ev["start"] = {"dateTime": sd.isoformat(), "timeZone": tz}
        ev["end"] = {"dateTime": ed.isoformat(), "timeZone": tz}
        if r.until:
            u = datetime.combine(r.until, dtime(23, 59, 59)).astimezone(timezone.utc)
            rule += f";UNTIL={u:%Y%m%dT%H%M%SZ}"
    else:
        ev["start"] = {"date": first.isoformat()}
        ev["end"] = {"date": (first + timedelta(days=1)).isoformat()}
        if r.until:
            rule += f";UNTIL={r.until:%Y%m%d}"
    ev["recurrence"] = [rule]
    return ev


def norm_rules(rules):
    out = []
    for rule in rules or []:
        if not rule.startswith("RRULE:"):
            out.append(rule)
            continue
        parts = dict(p.split("=", 1) for p in rule[6:].split(";") if "=" in p)
        if "UNTIL" in parts:
            parts["UNTIL"] = parts["UNTIL"][:8]
        if "BYDAY" in parts:
            parts["BYDAY"] = ",".join(sorted(parts["BYDAY"].split(",")))
        out.append(";".join(f"{k}={parts[k]}" for k in sorted(parts)))
    return tuple(sorted(out))


def key(ev):
    def norm(x):
        if "date" in x:
            return x["date"]
        return int(datetime.fromisoformat(x["dateTime"].replace("Z", "+00:00")).astimezone()
                   .timestamp())
    return (norm(ev["start"]), norm(ev["end"]), ev.get("summary", "").strip(),
            norm_rules(ev.get("recurrence")))


def fetch_ours(svc, lo, hi):
    """Every event this tool manages: tagged ones anywhere, plus legacy ones in range."""
    def pages(**kw):
        token = None
        while True:
            resp = svc.events().list(calendarId="primary", maxResults=2500, pageToken=token,
                                     **kw).execute()
            yield from resp.get("items", [])
            token = resp.get("nextPageToken")
            if not token:
                return
    found = {}
    for ev in [*pages(privateExtendedProperty="tasksmd=1"),
               *pages(timeMin=f"{lo.isoformat()}T00:00:00Z", timeMax=f"{hi.isoformat()}T00:00:00Z")]:
        # recurringEventId = a single moved/edited instance: leave those to Google
        if (ev["id"] in found or ev.get("status") == "cancelled" or ev.get("recurringEventId")
                or not is_ours(ev)):
            continue
        found[ev["id"]] = ev
    return list(found.values())


def sync(dry=False, announce=False):
    """announce: confirm even when nothing changed (used for on-save runs)."""
    import fcntl
    STATE.mkdir(parents=True, exist_ok=True)
    lock = open(STATE / "lock", "w")
    fcntl.flock(lock, fcntl.LOCK_EX)  # a save and the timer must not race (duplicates)
    tasks, recurs, warnings = parse()
    if warnings:
        notify("tasks.md has problems", "\n".join(warnings[:5]), urgent=True)
        for w in warnings:
            print("warning:", w, file=sys.stderr)

    # pin each new recurring line to the week it first appeared, so it stays put
    anchors = load_anchors()
    new = {r.key: monday(date.today()).isoformat() for r in recurs
           if not r.start and r.key not in anchors}
    if new and not dry:
        anchors.update(new)
        ANCHORS.write_text(json.dumps(anchors, indent=1))

    want = {}
    for t in tasks:
        ev = to_event(t)
        want.setdefault(key(ev), ev)
    for r in recurs:
        ev = recur_event(r, r.start or date.fromisoformat(anchors.get(r.key, new.get(r.key))))
        if ev:
            want.setdefault(key(ev), ev)

    svc = service()
    lo = min([t.start for t in tasks] + [date.today()]) - timedelta(days=1)
    hi = max([t.end for t in tasks] + [date.today()]) + timedelta(days=400)
    have = {}
    for ev in fetch_ours(svc, lo, hi):
        k = key(ev)
        if k in have:  # duplicate on the calendar: drop the extra copy
            have[("dup", ev["id"])] = ev
        else:
            have[k] = ev

    add = [want[k] for k in want if k not in have]
    rm = [have[k] for k in have if k not in want]
    if not TASKS.exists() or (not want and have and "--force" not in sys.argv):
        # an editor mid-save (or a deleted file) must not wipe the calendar
        raise SystemExit(f"{TASKS} is missing or has no tasks; refusing to delete "
                         f"{len(have)} events (use `tasks sync --force` if you mean it)")
    for ev in add:
        print("+", ev["start"], ev["summary"], *ev.get("recurrence", []))
        if not dry:
            svc.events().insert(calendarId="primary", body=ev).execute()
    for ev in rm:
        print("-", ev["start"], ev.get("summary"), *ev.get("recurrence", []))
        if not dry:
            svc.events().delete(calendarId="primary", eventId=ev["id"]).execute()
    print(f"{'(dry run) ' if dry else ''}{len(add)} added, {len(rm)} removed, "
          f"{len(want) - len(add)} unchanged")
    if dry:
        return
    if add or rm:
        notify("Calendar synced", f"+{len(add)}  −{len(rm)}")
    elif (STATE / "failed").exists() and not warnings:
        notify("Calendar sync working again")
    elif announce and not warnings:
        notify("Calendar up to date", f"{len(want)} items, no changes")


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "today"
    if cmd == "today":
        print("\n".join(render(os.get_terminal_size().columns if sys.stdout.isatty() else 60)))
    elif cmd == "widget":
        widget()
    elif cmd == "week":
        arg = next((a for a in sys.argv[2:] if re.fullmatch(r"[+-]?\d+", a)), "0")
        week(int(arg))
    elif cmd == "auth":
        auth()
    elif cmd == "sync":
        try:
            sync(dry="-n" in sys.argv or "--dry-run" in sys.argv,
                 announce="--announce" in sys.argv)
        except SystemExit as e:
            notify("Calendar sync failed", str(e), urgent=True)
            raise
        except Exception as e:
            # network blips are retried by the timer; only shout about auth problems
            if "invalid_grant" in str(e) or "401" in str(e):
                notify("Calendar sync: sign in again", "run: tasks auth", urgent=True)
            raise
    else:
        print(USAGE)
        sys.exit(1)


if __name__ == "__main__":
    main()
