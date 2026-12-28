# Writes the racing soundtrack: six original songs, made here from oscillators (no
# samples, nothing borrowed), in the game's warm, soft, lo-fi sound (Kegan, 2026-12-14) with more
# drive than the town's: drums from the first bar, moving basslines, a tune you can hum.
#
#   python3 -I tools/audio/racemusic.py <recordings folder> [song]    (needs numpy, scipy, ffmpeg)
#
# writes <folder>/race/<song>.mp3; then `node tools/audio/build.mjs <folder> --race` puts them in
# audio/race for the game. The same code makes the same songs.
#
# A song is bars of 16 steps. Each part (drums, bass, keys, lead...) is drawn on its own bus, every
# bus is set to its own loudness, the pitched ones duck a little under the kick, and the mix is
# warmed (highs rolled off) and set level with the town songs. It is all clean notes: the drums and
# cymbals too are built from their own ringing tones, not white noise, and nothing is driven into
# distortion, because Kegan heard the first version's noise as static (2026-12-28).
import os, subprocess, sys
import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt, sosfiltfilt

SR = 44100
TAU = 2 * np.pi
NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def note(s):
    """'F#4' or 'Bb3' to a midi number."""
    n = NAMES[s[0]]
    s = s[1:]
    while s[0] in "#b":
        n += 1 if s[0] == "#" else -1
        s = s[1:]
    return n + 12 * (int(s) + 1)


def notes(s):
    return [note(x) for x in s.split()]


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def band(x, lo=None, hi=None, order=2):
    if lo and hi:
        sos = butter(order, [lo, hi], "bandpass", fs=SR, output="sos")
    elif lo:
        sos = butter(order, lo, "highpass", fs=SR, output="sos")
    else:
        sos = butter(order, hi, "lowpass", fs=SR, output="sos")
    return sosfilt(sos, x)


def ramp(n, up, down):
    """Fades in over `up` seconds and out over the last `down`: no note starts or stops with a click."""
    e = np.ones(n)
    a, b = min(n, max(2, int(up * SR))), min(n, max(2, int(down * SR)))
    e[:a] *= 0.5 - 0.5 * np.cos(np.pi * np.arange(a) / a)
    e[-b:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(b) / b)
    return e


# ── Voices (mono, about 1 at their loudest) ────────────────────────────────────────────────────
def saws(m, sec, bright, dull, decay, up=0.004, down=0.05, detune=(0.0,), odd=False, slope=1.0, vib=0.0):
    """A band-limited saw (or square, odd) through a low-pass that closes from `bright` to `dull` Hz."""
    n = int(sec * SR)
    t = np.arange(n) / SR
    fc = dull + (bright - dull) * np.exp(-t / decay)
    out = np.zeros(n)
    f0 = hz(m)
    wob = vib * np.sin(TAU * 5.1 * t) * np.clip((t - 0.18) / 0.25, 0, 1) * f0 * 0.0058 / 5.1 if vib else 0
    for i, cents in enumerate(detune):
        f = f0 * 2 ** (cents / 1200)
        ph = TAU * f * t + wob + i * 2.1
        k = 1
        while k * f < min(11000, bright * 3.2) and k < 70:
            out += np.sin(k * ph) / k**slope / (1 + (k * f / fc) ** 4)
            k += 2 if odd else 1
    return out / len(detune) * 0.6 * ramp(n, up, down)


def rhodes(m, sec, vel=0.8):
    n = int((sec + 0.25) * SR)
    t = np.arange(n) / SR
    f = hz(m)
    body = np.sin(TAU * f * t + (0.9 * vel) * np.exp(-t / 0.5) * np.sin(TAU * f * t))
    tine = np.sin(TAU * f * t + 0.35 * vel * np.exp(-t / 0.05) * np.sin(TAU * 7 * f * t)) if f * 8 < 9000 else body
    x = (0.72 * body + 0.28 * tine) * np.exp(-t / (1.5 if m < 60 else 1.0))
    return x * vel * ramp(n, 0.004, 0.22)


def bell(m, sec, vel=0.8):
    n = int((sec + 0.6) * SR)
    t = np.arange(n) / SR
    f = hz(m)
    x = np.sin(TAU * f * t + 0.8 * np.exp(-t / 0.18) * np.sin(TAU * 3.0 * f * t)) + 0.3 * np.sin(TAU * 2 * f * t) * np.exp(-t / 0.3)
    return x * 0.7 * vel * np.exp(-t / 0.45) * ramp(n, 0.004, 0.3)


def lead(m, sec, vel=0.8, bright=2600, prev=None):
    """A soft, round synth lead: a few saw partials and vibrato on long notes, sliding up from `prev`."""
    n = int((sec + 0.08) * SR)
    t = np.arange(n) / SR
    f = np.full(n, hz(m))
    if prev is not None and prev != m:
        f *= 2 ** ((prev - m) / 12 * np.exp(-t / 0.022))
    f *= 1 + 0.0042 * np.sin(TAU * 5.0 * t) * np.clip((t - 0.2) / 0.3, 0, 1)
    ph = TAU * np.cumsum(f) / SR
    fc = 900 + (bright - 900) * np.exp(-t / 0.5)
    x = np.zeros(n)
    k = 1
    while k * hz(m) < 8000 and k < 24:
        x += (np.sin(k * ph) + 0.6 * np.sin(k * ph * 1.004 + 1)) / k**1.25 / (1 + (k * f / fc) ** 3)
        k += 1
    return x * 0.5 * vel * ramp(n, 0.012, 0.07)


def cowbell(m, sec, vel=0.8):
    n = int(0.5 * SR)
    t = np.arange(n) / SR
    f = hz(m)
    x = sum(np.sin(TAU * f * r * t) * a for r, a in ((1, 1), (1.504, 0.62), (2.0, 0.22), (3.01, 0.18), (4.5, 0.06)))
    return x * 0.5 * vel * (0.7 * np.exp(-t / 0.05) + 0.3 * np.exp(-t / 0.16)) * ramp(n, 0.003, 0.1)


def mute_guitar(m, sec, vel=0.8):
    n = int(min(0.4, sec + 0.15) * SR)
    t = np.arange(n) / SR
    f = hz(m)
    x = np.zeros(n)
    for k in range(1, 16):
        if k * f > 6500:
            break
        x += np.sin(TAU * k * f * (1 + 0.0003 * k * k) * t + k) * np.sin(np.pi * k * 0.21) / k**0.9 * np.exp(-t * (6 + 4.5 * k) / max(0.6, sec * 6))
    return x * vel * ramp(n, 0.003, 0.08)


def sub(m, sec, vel=0.9, grit=0.25, slide=None):
    n = int((sec + 0.03) * SR)
    t = np.arange(n) / SR
    f = np.full(n, hz(m))
    if slide is not None:
        f *= 2 ** ((slide - m) / 12 * np.exp(-t / 0.045))
    ph = TAU * np.cumsum(f) / SR
    x = np.sin(ph) + grit * np.sin(2 * ph) + grit * 0.6 * np.sin(3 * ph) * np.exp(-t / 0.2) + grit * 0.3 * np.sin(5 * ph) * np.exp(-t / 0.1)
    return x * vel * ramp(n, 0.006, 0.04)


def kick(vel=1.0, low=48, long=0.16):
    n = int(0.42 * SR)
    t = np.arange(n) / SR
    ph = TAU * (low * t + 95 * 0.028 * (1 - np.exp(-t / 0.028)) + 160 * 0.005 * (1 - np.exp(-t / 0.005)))
    x = np.sin(ph) * np.exp(-t / long)
    return np.tanh(1.5 * x) * vel * ramp(n, 0.0015, 0.1)


def snare(rng, vel=1.0, tone=185, tail=0.085, dull=2400):
    """A round, wooden drum: its skin's notes, with only a breath of wires (Kegan, 2026-12-28, of a
    noisier one: "staticy")."""
    n = int(0.3 * SR)
    t = np.arange(n) / SR
    bend = 26 * 0.018 * (1 - np.exp(-t / 0.018))
    body = sum(a * np.sin(TAU * (tone * r * t + bend) + r) * np.exp(-t / d) for r, a, d in ((1, 1, 0.075), (1.59, 0.55, 0.05), (2.14, 0.3, 0.032), (2.65, 0.2, 0.024), (3.6, 0.12, 0.016)))
    wires = band(rng.standard_normal(n), 700, dull) * np.exp(-t / min(0.045, tail * 0.5))
    return (0.6 * body + 0.09 * wires) * vel * ramp(n, 0.002, 0.1)


def clap(rng, vel=1.0):
    """A soft finger snap: a few quick, high wooden notes, no noise."""
    n = int(0.14 * SR)
    t = np.arange(n) / SR
    x = sum(a * np.sin(TAU * f * t + f) * np.exp(-t / d) for f, a, d in ((930, 0.7, 0.016), (1370, 1, 0.012), (1910, 0.5, 0.009), (2480, 0.25, 0.006)))
    return x * 0.3 * vel * ramp(n, 0.0025, 0.05)


def rim(vel=1.0):
    n = int(0.09 * SR)
    t = np.arange(n) / SR
    return (np.sin(TAU * 820 * t) + 0.7 * np.sin(TAU * 1240 * t + 1)) * np.exp(-t / 0.014) * 0.6 * vel * ramp(n, 0.0012, 0.03)


def hat(rng, vel=1.0, tail=0.03):
    """A small metal tick (an open one rings on): a cymbal's own notes rather than hiss."""
    n = int(min(0.5, tail * 6 + 0.02) * SR)
    t = np.arange(n) / SR
    x = sum(a * np.sin(TAU * f * t + f) * np.exp(-t / (tail * d)) for f, a, d in ((3150, 0.5, 1.0), (4270, 0.8, 0.9), (5340, 1.0, 0.8), (6210, 0.7, 0.7), (7390, 0.4, 0.55)))
    return x * 0.4 * vel * ramp(n, 0.0025, tail)


def shaker(rng, vel=1.0):
    """A wood block's tick, very soft."""
    n = int(0.06 * SR)
    t = np.arange(n) / SR
    return (np.sin(TAU * 1720 * t) + 0.4 * np.sin(TAU * 2590 * t + 1)) * np.exp(-t / 0.009) * 0.4 * vel * ramp(n, 0.002, 0.02)


def conga(m, vel=1.0):
    n = int(0.28 * SR)
    t = np.arange(n) / SR
    f = hz(m)
    return np.sin(TAU * (f * t + f * 0.12 * 0.02 * (1 - np.exp(-t / 0.02)))) * np.exp(-t / 0.075) * vel * ramp(n, 0.002, 0.08)


def crash(rng, vel=1.0):
    """A ride cymbal's shimmer, struck softly: two dozen of its notes, each dying in its own time."""
    n = int(2.2 * SR)
    t = np.arange(n) / SR
    x = sum(np.sin(TAU * f * t + p) * np.exp(-t / (1.1 * 1500 / f)) / (f / 1500) for f, p in zip(np.geomspace(1450, 6200, 24) * rng.uniform(0.98, 1.02, 24), rng.uniform(0, TAU, 24)))
    return x * 0.12 * vel * ramp(n, 0.02, 0.6)


# ── The song ───────────────────────────────────────────────────────────────────────────────────
class Song:
    def __init__(self, bpm, bars, seed, swing=0.0):
        self.step = 60 / bpm / 4
        self.bars, self.swing = bars, swing
        self.rng = np.random.default_rng(seed)
        self.n = int((bars * 16 * self.step + 3.2) * SR)
        self.bus = {}
        self.kicks = []
        self.cache = {}

    def time(self, bar, st):
        # Swing: every other 16th a little late.
        whole = int(np.floor(st))
        late = self.swing * self.step if whole % 2 == 1 else 0
        return (bar * 16 + st) * self.step + late

    def put(self, bus, x, bar, st, g=1.0, pan=0.0, loose=0.0):
        """Adds x at a step; loose: up to that many seconds late, as a player would be."""
        at = self.time(bar, st) + (self.rng.uniform(0, loose) if loose else 0)
        b = self.bus.setdefault(bus, np.zeros((2, self.n)))
        i = int(at * SR)
        if i >= self.n:
            return
        x = x[: self.n - i]
        a = (pan + 1) * np.pi / 4
        b[0, i : i + len(x)] += x * g * np.cos(a) * 1.414
        b[1, i : i + len(x)] += x * g * np.sin(a) * 1.414

    def voice(self, fn, *a, **k):
        key = (fn.__name__, a, tuple(sorted(k.items())))
        if key not in self.cache:
            self.cache[key] = fn(*a, **k)
        return self.cache[key]

    def kick(self, bar, st, vel=1.0, **k):
        self.kicks.append(self.time(bar, st))
        self.put("kick", self.voice(kick, vel, **k), bar, st)

    def hats(self, bar, pattern, g=1.0, bus="hats"):
        """'x' a hit, 'o' an open one, '-' a quiet one, '.' nothing."""
        for st, c in enumerate(pattern):
            if c == ".":
                continue
            v = {"x": 0.9, "o": 0.75, "-": 0.42}[c] * self.rng.uniform(0.85, 1.0) * g
            self.put(bus, hat(self.rng, v, 0.13 if c == "o" else 0.028), bar, st, pan=0.18, loose=0.003)

    def tune(self, bus, fn, bar, line, g=1.0, pan=0.0, shift=0, **k):
        """'0 E5 3, 4 D5 2': step, note, length in steps."""
        prev = None
        for bit in filter(None, (b.strip() for b in line.split(","))):
            st, nm, ln = bit.split()
            m = note(nm) + shift
            extra = dict(k)
            if fn is lead:
                extra["prev"] = prev
            self.put(bus, self.voice(fn, m, float(ln) * self.step, **extra), bar, float(st), g * self.rng.uniform(0.9, 1.0), pan, loose=0.004)
            prev = m

    def chord(self, bus, fn, bar, st, ln, voicing, g=1.0, spread=0.35, strum=0.0, **k):
        for i, m in enumerate(voicing):
            x = self.voice(fn, m, ln * self.step, **k)
            self.put(bus, x, bar, st + strum * i, g * self.rng.uniform(0.88, 1.0), spread * (2 * i / max(1, len(voicing) - 1) - 1), loose=0.005)

    def turn(self, bar):
        """Into a new part: a soft cymbal."""
        self.put("air", crash(self.rng, 0.9), bar, 0, pan=-0.2)

    # ── The mix ──
    def mix(self, levels, duck=0.35, room=1.4, echo=3, send=None, top=8200):
        send = send or {}
        t = np.arange(self.n) / SR
        env = np.zeros(self.n)
        for k in self.kicks:
            # Dips from just before the kick and comes back over a quarter second, no corners.
            i0 = max(0, int((k - 0.012) * SR))
            m = min(self.n - i0, int(0.4 * SR))
            u = t[:m]
            e = np.clip(u / 0.012, 0, 1) ** 2 * np.exp(-np.maximum(u - 0.02, 0) / 0.085)
            env[i0 : i0 + m] = np.maximum(env[i0 : i0 + m], e)
        dry = np.zeros((2, self.n))
        wet, ech = np.zeros((2, self.n)), np.zeros((2, self.n))
        for name, x in self.bus.items():
            if name not in levels:
                raise SystemExit(f"no level for the {name} bus")
            # (The low end is weighed as it is, the rest as the ear hears it.)
            y = x if name in ("bass", "kick") else band(band(x, 200, None, 1), None, 9000, 1)
            p = np.mean(y**2, axis=0)
            w = int(0.4 * SR)
            c = np.cumsum(np.r_[0, p])
            block = (c[w::w] - c[:-w:w][: len(c[w::w])]) / w
            loud = block[block > block.max() * 0.03]
            x = x * 10 ** (levels[name] / 20) / np.sqrt(loud.mean() + 1e-12)
            if name not in ("kick", "snare", "hats", "perc", "air"):
                x = x * (1 - (duck if name != "bass" else min(0.85, duck * 1.5)) * env)
                if name != "bass":
                    x = band(x, 110, None, 2)
            if name == "bass":
                mid = x.mean(axis=0)
                x = np.stack([mid, mid])
            dry += x
            r, e = send.get(name, {"snare": (0.05, 0), "perc": (0.08, 0), "keys": (0.18, 0), "lead": (0.24, 0.2), "arp": (0.2, 0.25), "pad": (0.3, 0), "air": (0, 0)}.get(name, (0, 0)))
            wet += x * r
            ech += x * e
        # Echo: a dotted beat, side to side, each repeat duller.
        gap = int(echo * self.step * SR)
        line = np.zeros((2, self.n))
        src = band(ech, 300, 4200, 1)
        for i in range(1, 6):
            if gap * i >= self.n:
                break
            tap = np.zeros((2, self.n))
            s = src if i % 2 else src[::-1]
            tap[:, gap * i :] = s[:, : self.n - gap * i] * 0.52 ** (i - 1)
            line += tap * np.array([[1.0 if i % 2 else 0.45], [0.45 if i % 2 else 1.0]])
        wet += line * 0.3
        # The room.
        m = int(room * SR)
        rt = np.arange(m) / SR
        rng = np.random.default_rng(5)
        imp = np.stack([band(rng.standard_normal(m), 250, 3000, 1) * np.exp(-rt * 6.2 / room) * np.clip(rt / 0.012, 0, 1) for _ in range(2)])
        imp /= np.sqrt((imp**2).sum(axis=1, keepdims=True))
        hall = np.stack([fftconvolve(wet[c], imp[c])[: self.n] for c in range(2)])
        out = dry + line * 0.8 + hall * 1.6
        # Warm: the top rolled off. (No tape drift, hiss or saturation: they read as static.)
        out = band(out, 36, None, 2)
        out = band(out, None, top, 2)
        return master(out)


def master(x):
    x = x / np.sqrt(np.mean(x**2)) * 0.16
    # A gentle glue: 2:1 over a slow level.
    lv = np.sqrt(sosfiltfilt(butter(1, 5, fs=SR, output="sos"), np.mean(x**2, axis=0)).clip(1e-9))
    x = x * np.minimum(1, (0.16 / lv.clip(0.16)) ** 0.5)
    for _ in range(3):
        x = x * 10 ** ((-14.0 - loudness(x)) / 20)
        x = limit(x, 10 ** (-2.2 / 20))
    end = int(1.6 * SR)
    x[:, -end:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(end) / end)
    x[:, :90] *= np.linspace(0, 1, 90)
    return x


def limit(x, top):
    """Turns down smoothly ahead of any peak over `top`."""
    from scipy.ndimage import minimum_filter1d, uniform_filter1d

    g = np.minimum(1, top / np.abs(x).max(axis=0).clip(1e-9))
    w = int(0.03 * SR)
    return x * uniform_filter1d(minimum_filter1d(g, 2 * w + 1), 2 * w + 1)


def loudness(x):
    """LUFS (ITU-R BS.1770 weighting, gated)."""
    y = sosfilt(np.array([[1.53512485958697, -2.69169618940638, 1.19839281085285, 1, -1.69065929318241, 0.73248077421585]]), x)
    y = sosfilt(np.array([[1.0, -2.0, 1.0, 1, -1.99004745483398, 0.99007225036621]]), y)
    p = (y**2).sum(axis=0)
    w = int(0.4 * SR)
    c = np.cumsum(np.r_[0, p])
    b = (c[w::w] - c[:-w:w][: len(c[w::w])]) / w
    b = b[b > 10 ** ((-70 + 0.691) / 10)]
    b = b[b > b.mean() / 10]
    return -0.691 + 10 * np.log10(b.mean())


def plan(parts):
    """[("A", 8), ...] to each bar's (part, bar in it, its length, whether it opens the part)."""
    out = []
    for name, n in parts:
        out += [(name, i, n) for i in range(n)]
    return out


# ── 1. Sunset Redline: a coast road at dusk. 118, driving octave bass, warm arpeggio. ──────────
def sunset_redline():
    form = plan([("a", 8), ("A", 8), ("B", 8), ("A", 8), ("brk", 8), ("B", 8), ("A", 8), ("end", 4)])
    s = Song(118, len(form), 11)
    A = [("F2", "A3 C4 E4 G4"), ("G2", "B3 D4 E4 G4"), ("A2", "G3 C4 E4 A4"), ("E2", "G3 B3 D4 E4")]
    B = [("D2", "F3 A3 C4 D4"), ("E2", "G3 B3 D4 E4"), ("F2", "A3 C4 E4 G4"), ("G2", "A3 B3 D4 E4")]
    tuneA = ["0 E5 3, 3 G5 3, 6 E5 2, 8 D5 3, 11 C5 5", "0 D5 3, 3 E5 3, 6 D5 2, 8 B4 6", "0 C5 3, 3 E5 3, 6 C5 2, 8 B4 3, 11 A4 5", "0 B4 6, 8 D5 3, 11 E5 5"]
    tuneB = ["0 A5 6, 6 G5 2, 8 F5 3, 11 E5 5", "0 G5 6, 6 E5 2, 8 D5 3, 11 B4 5", "0 C5 3, 3 E5 3, 6 G5 2, 8 A5 8", "0 B5 6, 6 A5 2, 8 G5 3, 11 D5 5"]
    for bar, (p, i, n) in enumerate(form):
        prog = B if p == "B" else A
        root, v = prog[i % 4]
        r, v = note(root), notes(v)
        full = p in ("A", "B", "end")
        if i == 0 and bar:
            s.turn(bar)
        if p != "brk" or i >= 4:
            for st in (0, 4, 8, 12):
                s.kick(bar, st)
            s.hats(bar, "..x-..x-..x-..o-" if full else "..x...x...x...x.")
        if p != "brk":
            for st in (4, 12):
                s.put("snare", snare(s.rng, 1.0, 175, 0.1), bar, st)
                s.put("snare", clap(s.rng, 0.55), bar, st)
        if i == n - 1 and p != "end":
            for st, vel in ((13, 0.35), (14, 0.5), (15, 0.7)):
                s.put("snare", snare(s.rng, vel, 175 + st * 3), bar, st)
        # The bass drives in 8ths, up an octave on the off ones.
        if p != "brk":
            for st in range(0, 16, 2):
                m = r + (12 if st % 4 == 2 else 0) + (7 if st == 14 and i % 2 else 0)
                s.put("bass", s.voice(saws, m, 1.7 * s.step, 900, 260, 0.07, slope=1.2), bar, st, 1.0 if st % 4 == 0 else 0.8)
                s.put("bass", s.voice(sub, m if m < 45 else m - 12, 1.6 * s.step, 0.7, 0.1), bar, st, 0.9)
        else:
            s.put("bass", sub(r, 15 * s.step, 0.7, 0.2), bar, 0)
        # The arpeggio, up and over the chord.
        order = [0, 1, 2, 3, 2, 1, 3, 2, 0, 2, 1, 3, 2, 3, 1, 2]
        for st in range(16):
            open_ = 1500 + 700 * np.sin(TAU * (bar % 8) / 8) + (500 if full else 0)
            s.put("arp", s.voice(saws, v[order[st]] + 12, 1.1 * s.step, round(open_ / 100) * 100, 500, 0.05), bar, st, 0.95 if st % 4 == 0 else 0.7, 0.45 * (-1) ** st)
        s.chord("pad", saws, bar, 0, 16.4, v, bright=1100, dull=800, decay=1.0, up=0.12, down=0.2, detune=(-9, 8), slope=1.1)
        if p == "brk":
            s.chord("keys", rhodes, bar, 0, 12, v, vel=0.8, strum=0.12)
            s.tune("lead", bell, bar, tuneA[i % 4], shift=0)
        if p in ("A", "end") and p != "a":
            s.tune("lead", lead, bar, tuneA[i % 4] if not (p == "end" and i == 3) else "0 E5 14")
        if p == "B":
            s.tune("lead", lead, bar, tuneB[i % 4])
        if p == "a":
            s.chord("keys", rhodes, bar, 0, 5, v, vel=0.7)
            s.chord("keys", rhodes, bar, 6, 5, v, vel=0.5)
    return s.mix(dict(kick=-14.5, snare=-22.5, hats=-40.5, bass=-16.5, arp=-25, pad=-27, keys=-23, lead=-21, air=-36), duck=0.4)


# ── 2. Night Apex: an empty ring road after midnight. 172, rolling drums, round sub, soft keys. ─
def night_apex():
    form = plan([("a", 8), ("A", 16), ("B", 16), ("brk", 8), ("A", 16), ("B", 16), ("end", 8)])
    s = Song(172, len(form), 22, swing=0.06)
    A = [("F1", "Ab3 C4 Eb4 G4"), ("Db2", "Ab3 C4 Eb4 F4"), ("Ab1", "G3 C4 Eb4 Bb4"), ("Eb2", "G3 Bb3 Eb4 F4")]
    B = [("Db2", "F3 Ab3 C4 Eb4"), ("Eb2", "G3 Bb3 Eb4 F4"), ("C2", "G3 Bb3 Eb4 G4"), ("F1", "Ab3 C4 Eb4 F4")]
    # (Two bars to each chord.)
    tuneA = ["0 C5 6, 6 Eb5 4, 10 G5 6", "0 F5 4, 4 Eb5 8", "0 C5 6, 6 Eb5 4, 10 F5 6", "0 Eb5 4, 4 C5 8", "0 Bb4 6, 6 C5 4, 10 Eb5 6", "0 G5 6, 8 F5 6", "0 F5 6, 6 Eb5 4, 10 D5 6", "0 Bb4 12"]
    tuneB = ["0 F5 4, 4 Ab5 4, 8 G5 4, 12 F5 4", "0 Eb5 10", "0 D5 4, 4 F5 4, 8 G5 4, 12 F5 4", "0 Bb5 10", "0 G5 4, 4 Bb5 4, 8 G5 4, 12 F5 4", "0 Eb5 10", "0 Ab5 4, 4 G5 4, 8 F5 4, 12 Eb5 4", "0 C5 12"]
    for bar, (p, i, n) in enumerate(form):
        prog = B if p in ("B", "brk") else A
        root, v = prog[(i // 2) % 4]
        r, v = note(root), notes(v)
        first = i % 2 == 0
        if i == 0 and bar:
            s.turn(bar)
        drums = p != "brk" or i >= 6
        if drums:
            s.kick(bar, 0, long=0.11, low=52)
            s.kick(bar, 10, 0.9, long=0.11, low=52)
            if not first:
                s.kick(bar, 7, 0.55, long=0.1, low=52)
            s.put("snare", snare(s.rng, 1.0, 205, 0.07), bar, 4)
            s.put("snare", snare(s.rng, 1.0, 205, 0.07), bar, 12)
            for st, vel in ((3, 0.12), (7, 0.2), (9, 0.24), (15, 0.16)):
                s.put("snare", snare(s.rng, vel, 215, 0.04), bar, st, loose=0.004)
            s.hats(bar, "x-x-x-x-x-x-x-o-" if p in ("A", "B") else "x.-.x.-.x.-.x.-.")
        if i == n - 1 and p != "end":
            for st, vel in ((10, 0.4), (11, 0.35), (13, 0.5), (14, 0.65), (15, 0.8)):
                s.put("snare", snare(s.rng, vel, 200 + st * 2, 0.05), bar, st)
        if p != "brk":
            if first:
                s.put("bass", s.voice(sub, r, 9 * s.step, 0.95, 0.3), bar, 0)
                s.put("bass", s.voice(sub, r + 12, 2.5 * s.step, 0.7, 0.3), bar, 10)
                s.put("bass", s.voice(sub, r + 7, 2.5 * s.step, 0.75, 0.3), bar, 13)
            else:
                s.put("bass", s.voice(sub, r, 5.5 * s.step, 0.95, 0.3, slide=r + 7), bar, 0)
                s.put("bass", s.voice(sub, r, 3 * s.step, 0.8, 0.3), bar, 7)
                s.put("bass", s.voice(sub, r + 10 if prog[(i // 2) % 4][0] in ("F1", "C2") else r + 7, 4.5 * s.step, 0.75, 0.3), bar, 11)
        else:
            if first:
                s.put("bass", s.voice(sub, r, 30 * s.step, 0.7, 0.15), bar, 0)
        for st, ln, vel in ((0, 5, 0.8), (6, 3, 0.55), (11, 4, 0.65)) if first else ((3, 4, 0.6), (8, 5, 0.65)):
            s.chord("keys", rhodes, bar, st, ln, v, vel=vel)
        if first:
            s.chord("pad", saws, bar, 0, 32.8, v, bright=1300, dull=1000, decay=2.0, up=0.25, down=0.3, detune=(-8, 9), slope=1.15)
        if p in ("A", "end") and not (p == "A" and i < 8 and bar < 12):
            s.tune("lead", bell if p == "end" else lead, bar, tuneA[i % 8], bright=2200) if p != "end" else s.tune("lead", bell, bar, tuneA[i % 8])
        if p == "B":
            s.tune("lead", lead, bar, tuneB[i % 8], bright=2400)
        if p == "brk":
            s.tune("lead", bell, bar, tuneB[i % 8])
        if p in ("A", "B") and i % 4 >= 2:
            for k, st in enumerate((2, 5, 8, 11, 14)):
                s.put("arp", s.voice(bell, v[(k * 2 + i) % 4] + 12, 2 * s.step, 0.6), bar, st, 0.8, 0.5 * (-1) ** k)
    return s.mix(dict(kick=-15.5, snare=-21.5, hats=-40.5, bass=-15.5, keys=-22, pad=-27.5, lead=-22, arp=-29, air=-37), duck=0.25, room=1.8, echo=6)


# ── 3. Wet Tarmac: city streets after rain. 132, two-step swing, bouncing organ bass. ──────────
def wet_tarmac():
    form = plan([("a", 8), ("A", 8), ("B", 8), ("A", 8), ("brk", 8), ("B", 8), ("A", 8), ("B", 8), ("end", 4)])
    s = Song(132, len(form), 33, swing=0.24)
    A = [("G1", "Bb3 D4 F4 A4"), ("Eb2", "Bb3 D4 F4 G4"), ("C2", "Bb3 C4 Eb4 G4"), ("D2", "A3 C4 F4 G4")]
    B = [("Eb2", "G3 Bb3 D4 F4"), ("F2", "A3 C4 D4 G4"), ("G1", "Bb3 D4 F4 A4"), ("Bb1", "A3 C4 D4 F4")]
    tuneA = ["2 D5 2, 5 F5 2, 8 G5 3, 12 F5 3", "0 D5 5, 7 C5 2, 10 Bb4 4", "2 C5 2, 5 D5 2, 8 Eb5 3, 12 D5 3", "0 C5 5, 7 A4 2, 10 G4 5"]
    tuneB = ["0 Bb5 3, 3 A5 2, 6 G5 4, 11 F5 4", "0 A5 3, 3 G5 2, 6 F5 4, 11 C5 4", "0 D5 3, 3 F5 2, 6 G5 4, 11 A5 4", "0 F5 6, 8 D5 6"]
    bassA = ((0, 0, 2.4), (3, 0, 1.6), (6, 12, 1.4), (7, 0, 2), (10, 7, 1.6), (13, 10, 1.4), (14, 12, 1.4))
    bassB = ((0, 0, 2.4), (3, 12, 1.2), (6, 0, 1.8), (10, 0, 1.6), (11, 7, 1.4), (14, 12, 1.4))
    for bar, (p, i, n) in enumerate(form):
        prog = B if p == "B" else A
        root, v = prog[i % 4]
        r, v = note(root), notes(v)
        if i == 0 and bar:
            s.turn(bar)
        if p != "brk" or i >= 6:
            s.kick(bar, 0, low=50, long=0.14)
            s.kick(bar, 10, 0.9, low=50, long=0.14)
            if i % 2:
                s.kick(bar, 7, 0.5, low=50, long=0.12)
            for st in (4, 12):
                s.put("snare", snare(s.rng, 0.85, 215, 0.06), bar, st)
                s.put("snare", clap(s.rng, 0.6), bar, st)
            for st, vel in ((7, 0.3), (9, 0.4), (15, 0.45)):
                s.put("perc", s.voice(rim, vel), bar, st, pan=-0.3)
            s.hats(bar, "x-o-x-x.x-o-x-x-" if p in ("A", "B") else "..x...x...x...x.")
        for st in range(0, 16):
            if p != "a" and p != "brk":
                s.put("perc", shaker(s.rng, 0.5 if st % 4 == 2 else 0.28), bar, st, pan=0.35)
        if i == n - 1 and p != "end":
            for st, vel in ((11, 0.35), (13, 0.45), (14, 0.6), (15, 0.7)):
                s.put("snare", snare(s.rng, vel, 215, 0.05), bar, st)
        # An organ-like bass that hops about the root and its octave.
        if p != "brk":
            for st, up, ln in bassB if p == "B" else bassA:
                # (Seventh on minor chords, sixth on the others.)
                if up == 10 and root not in ("G1", "C2", "D2"):
                    up = 9
                s.put("bass", s.voice(sub, r + 12 + up if r < 36 and up == 0 and st != 0 else r + up, ln * s.step, 0.9, 0.5), bar, st, loose=0.003)
        else:
            s.put("bass", s.voice(sub, r, 14 * s.step, 0.7, 0.2), bar, 0)
        # Chord stabs on the off beats.
        for st, ln, g in ((0, 2, 0.9), (3, 1.4, 0.7), (6, 1.8, 0.85), (11, 1.4, 0.7), (14, 1.4, 0.6)):
            s.chord("keys", saws, bar, st, ln, v, g, bright=2300, dull=500, decay=0.09, down=0.06, detune=(-6, 6), slope=1.05)
            s.chord("keys", rhodes, bar, st, ln, v, g * 0.8, vel=0.7)
        s.chord("pad", saws, bar, 0, 16.4, v, bright=900, dull=700, decay=1.0, up=0.1, down=0.2, detune=(-10, 9), slope=1.1)
        if p in ("A", "end"):
            s.tune("lead", lead, bar, tuneA[i % 4], bright=2000)
        if p == "B":
            s.tune("lead", lead, bar, tuneB[i % 4], bright=2600)
        if p == "brk":
            s.tune("lead", bell, bar, tuneA[i % 4])
    return s.mix(dict(kick=-15, snare=-22.5, hats=-40.5, perc=-38, bass=-16, keys=-22.5, pad=-29, lead=-22, air=-37), duck=0.3, echo=3)


# ── 4. Chrome Canyon: sliding through switchbacks. 140 in half time, soft bells, gliding bass. ──
def chrome_canyon():
    form = plan([("a", 8), ("A", 8), ("B", 8), ("A", 8), ("brk", 8), ("A", 8), ("B", 8), ("A", 8), ("end", 4)])
    s = Song(140, len(form), 44, swing=0.05)
    A = [("E2", "G3 B3 D4 F#4"), ("C2", "G3 B3 D4 E4"), ("A1", "G3 C4 E4 B4"), ("B1", "F#3 A3 D4 E4")]
    B = [("C2", "G3 B3 D4 E4"), ("D2", "F#3 A3 D4 E4"), ("E2", "G3 B3 D4 E4"), ("G1", "F#3 B3 D4 G4")]
    bells = ["0 E5 2, 3 E5 2, 6 G5 2, 8 F#5 2, 11 D5 2, 14 E5 2", "0 B4 2, 3 B4 2, 6 D5 2, 8 E5 4, 14 D5 2", "0 C5 2, 3 C5 2, 6 E5 2, 8 G5 2, 11 E5 2, 14 C5 2", "0 B4 2, 3 D5 2, 6 F#5 2, 8 E5 4, 14 D5 2"]
    tuneB = ["0 G5 6, 6 E5 2, 8 D5 4, 12 E5 4", "0 F#5 6, 6 E5 2, 8 D5 4, 12 A4 4", "0 B4 6, 6 D5 2, 8 G5 4, 12 F#5 4", "0 D5 12"]
    for bar, (p, i, n) in enumerate(form):
        prog = B if p in ("B", "brk") else A
        root, v = prog[i % 4]
        r, v = note(root), notes(v)
        if i == 0 and bar:
            s.turn(bar)
        if p != "brk" or i >= 6:
            for st, vel in ((0, 1.0), (3, 0.7), (6, 0.85), (11, 0.8), (14, 0.6)) if i % 2 else ((0, 1.0), (6, 0.85), (10, 0.75)):
                s.kick(bar, st, vel, low=46, long=0.19)
            s.put("snare", snare(s.rng, 1.0, 165, 0.11), bar, 8)
            s.put("snare", clap(s.rng, 0.7), bar, 8)
            s.put("snare", snare(s.rng, 0.16, 190, 0.04), bar, 5)
            s.put("snare", snare(s.rng, 0.2, 190, 0.04), bar, 13)
            s.hats(bar, "x-x-x-x-x-x-x-x-" if p != "a" else "x.x.x.x.x.x.x.x.")
            if i % 4 == 3:
                for k in range(4):
                    s.put("hats", hat(s.rng, 0.35 + 0.12 * k, 0.02), bar, 12 + k * 0.5, pan=-0.2)
        if i == n - 1 and p != "end":
            for st, vel in ((12, 0.45), (14, 0.6), (15, 0.7)):
                s.put("snare", snare(s.rng, vel, 170 + st * 2, 0.06), bar, st)
        # The bass slides between notes.
        up = r + 12 if r < 36 else r
        if p != "brk":
            nxt = note(prog[(i + 1) % 4][0])
            s.put("bass", s.voice(sub, r, 5.2 * s.step, 0.95, 0.45, slide=r + 5), bar, 0)
            s.put("bass", s.voice(sub, r, 3.2 * s.step, 0.85, 0.45), bar, 6)
            s.put("bass", s.voice(sub, up, 2.8 * s.step, 0.75, 0.45, slide=r), bar, 10)
            s.put("bass", s.voice(sub, r + 7 if abs(nxt - r) > 3 else r, 2.6 * s.step, 0.75, 0.45), bar, 13)
        else:
            s.put("bass", s.voice(sub, r, 15 * s.step, 0.7, 0.2), bar, 0)
        if p in ("a", "A", "end"):
            s.tune("lead", cowbell, bar, bells[i % 4], shift=0)
            if p == "A":
                s.tune("arp", bell, bar, bells[i % 4], 0.5, shift=0)
        if p == "B":
            s.tune("lead", lead, bar, tuneB[i % 4], bright=2000)
        if p == "brk":
            s.tune("lead", bell, bar, tuneB[i % 4] if i % 4 != 3 else "0 D5 6, 8 B4 6")
        s.chord("keys", rhodes, bar, 0, 7, v, vel=0.75, strum=0.08)
        s.chord("keys", rhodes, bar, 10, 5, v, vel=0.5)
        s.chord("pad", saws, bar, 0, 16.4, v, bright=1000, dull=800, decay=1.0, up=0.12, down=0.2, detune=(-11, 10), slope=1.1)
    return s.mix(dict(kick=-15, snare=-21.5, hats=-41, bass=-15.5, keys=-23.5, pad=-27, lead=-22, arp=-28, air=-37), duck=0.35, room=1.9, echo=3)


# ── 5. Pit Lane Funk: the crew's on form. 120, busy bass, muted guitar, electric piano. ────────
def pit_lane_funk():
    form = plan([("a", 8), ("A", 8), ("B", 8), ("A", 8), ("brk", 4), ("B", 8), ("A", 8), ("B", 8), ("end", 4)])
    s = Song(120, len(form), 55, swing=0.14)
    A = [("D2", "F3 A3 C4 D4"), ("G1", "F3 A3 B3 E4"), ("D2", "F3 A3 C4 D4"), ("G1", "F3 B3 D4 E4")]
    B = [("Bb1", "F3 A3 C4 D4"), ("C2", "G3 Bb3 D4 E4"), ("A1", "G3 C4 D4 E4"), ("D2", "F3 A3 C4 D4")]
    tuneA = ["0 A4 1, 2 C5 1, 3 D5 3, 8 F5 1, 10 E5 1, 11 D5 3", "2 B4 1, 3 D5 2, 6 E5 3, 11 D5 4", "0 A4 1, 2 C5 1, 3 D5 3, 8 A5 1, 10 G5 1, 11 F5 3", "2 E5 1, 3 F5 2, 6 E5 2, 8 D5 6"]
    tuneB = ["0 F5 5, 6 D5 2, 8 C5 3, 11 D5 5", "0 E5 5, 6 D5 2, 8 C5 3, 11 G4 5", "0 C5 5, 6 D5 2, 8 E5 3, 11 G5 5", "0 F5 3, 3 E5 3, 6 D5 8"]
    riffA = ((0, 0, 1.6), (2, 0, 0.8), (3, 12, 0.8), (6, 10, 1.4), (7, 12, 1.2), (10, 0, 1.4), (11, 3, 0.8), (12, 5, 1.4), (14, 7, 1.2), (15, 10, 0.8))
    riffG = ((0, 0, 1.6), (2, 0, 0.8), (3, 12, 0.8), (6, 10, 1.4), (7, 12, 1.2), (10, 0, 1.4), (11, 4, 0.8), (12, 5, 1.4), (14, 7, 1.2), (15, 5, 0.8))
    riffB = ((0, 0, 2.4), (3, 0, 0.8), (4, 12, 1.4), (7, 0, 1.2), (8, 7, 1.6), (10, 12, 1.4), (12, 7, 1.4), (14, 0, 1.4))
    for bar, (p, i, n) in enumerate(form):
        prog = B if p == "B" else A
        root, v = prog[i % 4]
        r, v = note(root), notes(v)
        if i == 0 and bar:
            s.turn(bar)
        for st in (0, 4, 8, 12):
            s.kick(bar, st, 1.0 if p != "brk" else 0.7, low=50, long=0.13)
        if p != "brk":
            for st in (4, 12):
                s.put("snare", snare(s.rng, 0.95, 195, 0.075), bar, st)
            for st, vel in ((7, 0.16), (9, 0.2), (15, 0.18)):
                s.put("snare", snare(s.rng, vel, 200, 0.035), bar, st, loose=0.004)
        s.hats(bar, "x-o-x-o-x-o-x-o-" if p in ("A", "B") else "x.x.x.x.x.x.x.x.")
        for st, m, vel in ((3, 64, 0.5), (6, 64, 0.7), (7, 59, 0.6), (10, 64, 0.4), (13, 64, 0.6), (14, 59, 0.7)):
            s.put("perc", s.voice(conga, m, vel), bar, st, pan=-0.4, loose=0.004)
        if i == n - 1 and p != "end":
            for st, vel in ((10, 0.4), (12, 0.55), (13, 0.45), (14, 0.65), (15, 0.75)):
                s.put("snare", snare(s.rng, vel, 195 + st * 2, 0.05), bar, st)
        for st, up, ln in riffB if p == "B" else (riffG if root == "G1" else riffA):
            m = r + up
            s.put("bass", s.voice(saws, m, ln * s.step, 1500, 320, 0.05, slope=1.25, down=0.03), bar, st, 1.0 if st % 4 == 0 else 0.82, loose=0.003)
            s.put("bass", s.voice(sub, m, ln * s.step, 0.8, 0.15), bar, st, 0.8)
        # Muted guitar, ticking on the 16ths.
        for st, c in enumerate("x.xx.xx.x.xx.xxx"):
            if c == "x" and p != "brk":
                for k, m in enumerate(v[1:]):
                    s.put("arp", s.voice(mute_guitar, m + 12, (1.4 if st in (0, 6, 11) else 0.6) * s.step, 0.8), bar, st + 0.04 * k, 0.9 if st in (0, 6, 11) else 0.5, 0.5, loose=0.003)
        for st, ln, vel in ((0, 3, 0.8), (6, 1.5, 0.6), (11, 4, 0.75)):
            s.chord("keys", rhodes, bar, st, ln, v, vel=vel, spread=0.3)
        if p in ("A", "end"):
            s.tune("lead", lead, bar, tuneA[i % 4] if not (p == "end" and i == 3) else "0 D5 12", bright=2800)
        if p == "B":
            s.tune("lead", lead, bar, tuneB[i % 4], bright=2600)
            s.chord("pad", saws, bar, 0, 16.4, v, bright=1300, dull=1000, decay=1.0, up=0.08, down=0.2, detune=(-9, 9), slope=1.1)
    return s.mix(dict(kick=-15, snare=-22, hats=-41, perc=-28, bass=-16, keys=-22.5, pad=-27.5, arp=-28, lead=-21.5, air=-37), duck=0.28, room=1.1, echo=3, send={"arp": (0.12, 0.05)})


# ── 6. Last Lap Sunrise: everything on the line. 156, breakbeat, bright bells, a big tune. ─────
def last_lap_sunrise():
    form = plan([("a", 8), ("A", 16), ("B", 16), ("brk", 8), ("A", 8), ("B", 16), ("end", 8)])
    s = Song(156, len(form), 66, swing=0.08)
    A = [("G1", "B3 D4 F#4 A4"), ("A1", "A3 C#4 E4 B4"), ("F#1", "A3 C#4 E4 F#4"), ("B1", "A3 D4 F#4 A4")]
    B = [("G1", "B3 D4 F#4 A4"), ("D2", "A3 D4 F#4 A4"), ("A1", "A3 C#4 E4 B4"), ("B1", "A3 D4 F#4 A4")]
    tuneA = ["0 D5 3, 3 F#5 3, 6 A5 4, 12 F#5 4", "0 E5 6, 6 C#5 2, 8 E5 6", "0 C#5 3, 3 E5 3, 6 F#5 4, 12 E5 4", "0 D5 6, 6 B4 2, 8 A4 6"]
    tuneB = ["0 B5 6, 6 A5 2, 8 F#5 4, 12 D5 4", "0 F#5 6, 6 E5 2, 8 D5 4, 12 A5 4", "0 E5 6, 6 F#5 2, 8 E5 4, 12 C#5 4", "0 D5 10, 12 F#5 4"]
    for bar, (p, i, n) in enumerate(form):
        prog = B if p == "B" else A
        root, v = prog[i % 4]
        r, v = note(root), notes(v)
        if i == 0 and bar:
            s.turn(bar)
        if p != "brk" or i >= 6:
            for st, vel in ((0, 1.0), (2, 0.6), (10, 0.9)) if i % 2 == 0 else ((0, 1.0), (7, 0.55), (10, 0.9), (11, 0.5)):
                s.kick(bar, st, vel, low=50, long=0.12)
            for st, vel in ((4, 1.0), (12, 1.0), (7, 0.2), (9, 0.24), (14, 0.14)):
                s.put("snare", snare(s.rng, vel, 200, 0.075 if vel > 0.5 else 0.04), bar, st, loose=0.003)
            s.hats(bar, "x-x-x-o-x-x-x-o-" if p in ("A", "B") else "x.x.x.x.x.x.x.x.")
        if i == n - 1 and p != "end":
            for st, vel in ((8, 0.35), (10, 0.45), (12, 0.5), (13, 0.55), (14, 0.65), (15, 0.75)):
                s.put("snare", snare(s.rng, vel, 195 + st * 2, 0.05), bar, st)
        low = r if r >= 31 else r + 12
        if p != "brk":
            for st, m, ln in ((0, low, 2.6), (3, low, 2.4), (6, low + 12, 1.6), (8, low, 1.8), (10, low, 2.4), (13, low + 7, 2.4)):
                s.put("bass", s.voice(saws, m, ln * s.step, 800, 300, 0.09, slope=1.25), bar, st, 0.8)
                s.put("bass", s.voice(sub, m, ln * s.step, 0.85, 0.15), bar, st)
        else:
            s.put("bass", s.voice(sub, low, 15 * s.step, 0.7, 0.2), bar, 0)
        # Bright bells rippling over the chord.
        order = [0, 2, 1, 3, 2, 3, 1, 2]
        for k in range(8):
            s.put("arp", s.voice(bell, v[order[(k + i) % 8]] + 12, 1.5 * s.step, 0.7), bar, k * 2, 0.9 if k % 2 == 0 else 0.65, 0.5 * (-1) ** k)
        s.chord("pad", saws, bar, 0, 16.4, v, bright=1700 if p == "B" else 1200, dull=1000, decay=1.0, up=0.08, down=0.2, detune=(-10, 0, 11), slope=1.1)
        for st, ln, vel in ((0, 5, 0.8), (6, 3, 0.55), (10, 5, 0.7)):
            s.chord("keys", rhodes, bar, st, ln, v, vel=vel)
        if p == "A" and not (n == 16 and i < 4):
            s.tune("lead", lead, bar, tuneA[i % 4], bright=2600)
        if p == "B":
            s.tune("lead", lead, bar, tuneB[i % 4], bright=3000)
        if p in ("brk", "end"):
            s.tune("lead", bell if p == "brk" else lead, bar, tuneA[i % 4] if not (p == "end" and i == 7) else "0 D5 12")
    return s.mix(dict(kick=-15, snare=-21.5, hats=-41, bass=-16, keys=-23.5, pad=-25.5, arp=-27, lead=-21, air=-36), duck=0.35, room=1.6, echo=3)


SONGS = {
    "sunset-redline": sunset_redline,
    "night-apex": night_apex,
    "wet-tarmac": wet_tarmac,
    "chrome-canyon": chrome_canyon,
    "pit-lane-funk": pit_lane_funk,
    "last-lap-sunrise": last_lap_sunrise,
}


def save(x, file):
    os.makedirs(os.path.dirname(file), exist_ok=True)
    pcm = np.ascontiguousarray(x.T.astype("<f4")).tobytes()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", "2", "-ar", str(SR), "-i", "-", "-map_metadata", "-1", "-c:a", "libmp3lame", "-b:a", "256k", file], input=pcm, check=True)


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit("usage: python3 -I tools/audio/racemusic.py <recordings folder> [song]")
    for name in sys.argv[2:] or SONGS:
        x = SONGS[name]()
        file = os.path.join(sys.argv[1], "race", f"{name}.mp3")
        save(x, file)
        print(f"{name}: {x.shape[1] / SR:.1f} s, {loudness(x):.1f} LUFS, peak {20 * np.log10(np.abs(x).max()):.1f} dBFS")
