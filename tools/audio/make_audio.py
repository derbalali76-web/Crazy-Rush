"""موسيقى Crazy Rush ومؤثراتها: مؤلفة ومولّدة بالكامل هنا (بلا عينات خارجية، بلا حقوق).
التشغيل: python3 tools/audio/make_audio.py [اسم...]   (numpy scipy ffmpeg)"""
import numpy as np, subprocess, sys, os, functools
from scipy.signal import butter, sosfilt, fftconvolve
SR = 44100; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/audio"); R = np.random.default_rng(7)
N = {"C":0,"D":2,"E":4,"F":5,"G":7,"A":9,"B":11}
def m(s):
    k = N[s[0]]; i = 1
    while s[i] in "#b": k += 1 if s[i] == "#" else -1; i += 1
    return 12 * (int(s[i:]) + 1) + k
hz = lambda n: 440 * 2 ** ((n - 69) / 12)
def filt(x, f, kind="low", o=2): return sosfilt(butter(o, f, kind, fs=SR, output="sos"), x)
def env(n, a, d, s, r):
    t = np.arange(n) / SR; L = n / SR; e = np.where(t < a, t / a, s + (1 - s) * np.exp(-(t - a) / d)); return e * np.clip((L - t) / r, 0, 1)
@functools.lru_cache(None)
def tone(kind, note, dur):
    n = int(dur * SR); t = np.arange(n) / SR; f = hz(note); x = np.zeros(n)
    if kind == "lead":       # نافخ لامع باهتزاز خفيف
        vib = 1 + .005 * np.sin(2*np.pi*5.6*t) * np.clip((t - .12) * 6, 0, 1); ph = 2*np.pi*np.cumsum(f * vib) / SR
        for h in range(1, min(14, int(15000 / f))): x += np.sin(h*ph + h*.3) / h ** 1.15 * np.exp(-t * h * .9) 
        x += .25 * np.sin(2*ph) ; x *= env(n, .012, .35, .62, .05)
    elif kind == "brass":
        for dt in (-.004, .004):
            for h in range(1, min(18, int(14000 / f))): x += np.sin(2*np.pi*f*(1+dt)*h*t + h*h*.7) / h * np.minimum(1, t * 90 / h) 
        x *= env(n, .015, .25, .55, .06) * .6
    elif kind == "pluck":    # ماريمبا/أوتار قصيرة
        x = np.sin(2*np.pi*f*t) * np.exp(-t*7) + .45*np.sin(2*np.pi*4*f*t) * np.exp(-t*22) + .2*np.sin(2*np.pi*2*f*t)*np.exp(-t*10); x *= env(n, .002, 1, 1, .03)
    elif kind == "bass":
        for h in range(1, 12): x += np.sin(2*np.pi*f*h*t) / h * np.exp(-t * (h - 1) * 5)
        x = np.tanh(1.5 * x) * env(n, .004, .25, .6, .03)
    elif kind == "pad":
        for dt in (-.005, 0, .006):
            for h in range(1, min(8, int(6000 / f) + 1)): x += np.sin(2*np.pi*f*(1+dt)*h*t + h + dt*900) / h ** 1.6
        x *= env(n, .18, 1, 1, .25) * .33
    elif kind == "bell":
        for r, a, d in ((1, 1, 3), (2.76, .5, 6), (5.4, .25, 10), (2, .3, 4)): x += a * np.sin(2*np.pi*f*r*t) * np.exp(-t*d)
        x *= env(n, .001, 1, 1, .05)
    return x
@functools.lru_cache(None)
def drum(k):
    r = np.random.default_rng(len(k) * 13)
    def T(d): return np.arange(int(d * SR)) / SR
    if k == "kick": t = T(.32); return np.tanh(1.8 * np.sin(2*np.pi*(48*t + 95/28*(1-np.exp(-28*t)))) * np.exp(-t*9)) + .25*r.normal(size=len(t))*np.exp(-t*220)
    if k == "snare": t = T(.26); return .9*filt(r.normal(size=len(t)), 1500, "high")*np.exp(-t*20)*.55 + .7*np.sin(2*np.pi*(190*t))*np.exp(-t*26)
    if k == "clap":
        t = T(.24); n = filt(r.normal(size=len(t)), [900, 5000], "band"); return n * sum(np.where(t > q, np.exp(-(t - q) * (60 if q < .03 else 18)), 0) for q in (0, .011, .022, .034)) * .8
    if k == "hat": t = T(.06); return filt(r.normal(size=len(t)), 7500, "high") * np.exp(-t*70) * .5
    if k == "ohat": t = T(.24); return filt(r.normal(size=len(t)), 6500, "high") * np.exp(-t*14) * .45
    if k == "crash": t = T(1.9); return filt(r.normal(size=len(t)), 3500, "high") * np.exp(-t*2.6) * .55
    if k == "shk": t = T(.07); return filt(r.normal(size=len(t)), [4000, 9000], "band") * np.sin(np.pi*np.clip(t/.07, 0, 1)) * .4
    f = {"tom1": 170, "tom2": 125, "tom3": 88, "boom": 50}[k]; t = T(.9 if k == "boom" else .4); return np.tanh(1.6*np.sin(2*np.pi*(f*t + f*.5/18*(1-np.exp(-18*t)))) * np.exp(-t*(4 if k == "boom" else 9)))
class Mix:
    def __init__(s, beats, bpm, loop=True): s.b = 60 / bpm; s.n = int(round(beats * s.b * SR)); s.loop = loop; s.pad = 0 if loop else SR * 2; s.dry = np.zeros((2, s.n + s.pad)); s.wet = np.zeros_like(s.dry)
    def put(s, x, beat, g=1, pan=0., rev=.15):
        i = int(round(beat * s.b * SR)); L, Rr = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4); T = s.dry.shape[1]; x = x[: T]
        idx = (i + np.arange(len(x))); ok = slice(None)
        if s.loop: idx %= T
        else: ok = idx < T; idx = idx[ok]; x = x[ok]
        for c, q in ((0, L), (1, Rr)): s.dry[c, idx] += x * g * q; s.wet[c, idx] += x * g * q * rev
    def note(s, kind, n, beat, dur, g=1, pan=0., rev=.2, gate=.92): s.put(tone(kind, m(n) if isinstance(n, str) else n, round(dur * s.b * gate + (.12 if kind in ("bell", "pluck") else 0), 4)), beat, g, pan, rev)
    def seq(s, kind, text, beat, g=1, pan=0., rev=.2, up=0, gate=.92):
        """'G4:1 A4:.5 -:.5' تتابع نغمات"""
        for tk in text.split():
            a, d = tk.split(":"); d = float(d)
            if a != "-": s.note(kind, m(a) + up, beat, d, g, pan, rev, gate)
            beat += d
        return beat
    def out(s, name, peak=.80, drive=.55, q=4):
        t = np.arange(int(1.3 * SR)) / SR; y = s.dry.copy()
        for c in (0, 1):
            ir = filt(np.random.default_rng(3 + c).normal(size=len(t)), 5000) * np.exp(-t * 4.2); ir /= np.sqrt((ir ** 2).sum()); w = fftconvolve(s.wet[c], ir); T = y.shape[1]
            if s.loop: tail = w[T:]; w = w[:T].copy(); w[: len(tail)] += tail; y[c] += w
            else: y[c] += w[:T]
        y = filt(y, 42, "high"); y = y + .22 * filt(y, 2200, "high"); y /= np.abs(y).max(); y = np.tanh(y * drive * 1.6); y *= peak / np.abs(y).max(); save(name, y, q)
def save(name, y, q=4):
    y = np.atleast_2d(y); ch = y.shape[0]; p = subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(ch), "-i", "-", "-c:a", "libvorbis", "-q:a", str(q), f"{OUT}/{name}.ogg"], input=y.T.astype("<f4").tobytes()); print(name, round(y.shape[1] / SR, 2), "s", os.path.getsize(f"{OUT}/{name}.ogg") // 1024, "KB")
CH = {"C": "C E G", "G": "G B D", "Am": "A C E", "F": "F A C", "Em": "E G B", "Dm": "D F A", "E": "E G# B", "Bb": "Bb D F", "D": "D F# A"}
def chord(c, o): 
    ns = CH[c].split(); r = [m(ns[0] + str(o))]
    for x in ns[1:]:
        v = m(x + str(o)); r.append(v if v > r[-1] else v + 12)
    return r

def race():
    """152 نبضة/د، دو كبير: أ أ' ب ج(هدوء) أ — 32 مازورة، حلقة متصلة"""
    M = Mix(128, 152); prog = "C C F G C Am F G".split() + "C C F G Am F G C".split() + "F G Em Am F G E Am".split() + "F G C Am Dm F G G".split()
    A = ["E5:.5 G5:.5 C6:1 B5:.5 G5:1.5", "E5:.5 G5:.5 C6:.5 D6:.5 E6:1 C6:1", "A5:.5 C6:.5 F6:1 E6:.5 C6:1.5", "D6:.5 E6:.5 D6:.5 B5:.5 G5:2"]
    A1 = A + ["E5:.5 G5:.5 C6:1 B5:.5 G5:1.5", "C6:.5 B5:.5 A5:1 E6:1 C6:1", "F6:.5 E6:.5 C6:.5 A5:.5 F6:1 E6:1", "D6:1 B5:.5 D6:.5 G6:1.5 -:.5"]
    A2 = A + ["E6:.5 D6:.5 C6:.5 A5:.5 E6:1 C6:1", "F6:.5 E6:.5 C6:1 A5:1 C6:1", "D6:.5 D6:.5 E6:.5 D6:.5 B5:1 D6:1", "C6:.5 G5:.5 E5:.5 G5:.5 C6:1.5 -:.5"]
    B = ["A5:1.5 C6:.5 F6:2", "B5:1.5 D6:.5 G6:2", "G5:1.5 B5:.5 E6:2", "C6:1.5 B5:.5 A5:2", "A5:.5 A5:.5 C6:.5 A5:.5 F6:1 C6:1", "B5:.5 B5:.5 D6:.5 B5:.5 G6:1 D6:1", "G#5:.5 B5:.5 E6:.5 G#6:.5 E6:1 B5:1", "A6:.5 G6:.5 E6:.5 C6:.5 A5:1.5 -:.5"]
    for k, l in enumerate(A1): M.seq("lead", l, k * 4, .30, .08, .28)
    for k, l in enumerate(A2): M.seq("lead", l, 32 + k * 4, .30, .08, .28); M.seq("pluck", l, 32 + k * 4, .16, -.35, .3, 12)
    for k, l in enumerate(B): M.seq("brass", l, 64 + k * 4, .26, 0, .3); M.seq("lead", l, 64 + k * 4, .13, .3, .3, 0)
    for k, c in enumerate(prog):
        b = k * 4; q = chord(c, 4); root = m(CH[c].split()[0] + "2"); calm = 24 <= k < 28; build = k >= 28
        for x in q: M.note("pad", x, b, 4, .075 if not calm else .12, (x % 3 - 1) * .5, .35, 1.0)
        for e in range(8): M.note("bass", root + (12 if e % 2 else 0) + (7 if e == 7 else 0), b + e * .5, .5, .20 if not calm else .13, 0, .02, .8)
        ar = [q[0], q[1], q[2], q[1] + 12, q[2], q[0] + 12, q[2], q[1]]
        for e in range(16): M.note("pluck", ar[e % 8] + 12, b + e * .25, .25, .10 if not calm else .17, .45 * (-1) ** e, .3)
        if not calm:
            for h in (.5, 1.5, 2.5, 3.5):
                for x in q[1:]: M.note("brass", x + 12, b + h, .25, .055, -.25, .25, .8)
            for h in range(4): M.put(drum("kick"), b + h, .62, 0, .02)
            for h in (1, 3): M.put(drum("snare"), b + h, .46, .05, .2); M.put(drum("clap"), b + h, .28, -.1, .25)
        else:
            M.put(drum("kick"), b, .5, 0, .02); M.put(drum("kick"), b + 2.5, .4, 0, .02); M.put(drum("clap"), b + 3, .3, 0, .4)
            M.note("bell", q[k % 3] + 24, b, 2, .10, .3, .5); M.note("bell", q[(k + 1) % 3] + 24, b + 2, 2, .08, -.3, .5)
        for h in range(16): M.put(drum("hat" if h % 4 != 2 else "ohat"), b + h * .25, (.30 if h % 2 == 0 else .16) * (.6 if calm else 1), .3, .05)
        if k % 8 == 0: M.put(drum("crash"), b, .34, -.2, .2)
        if k % 8 == 7:
            for i, d in enumerate(["tom1", "tom1", "tom2", "tom2", "tom3", "tom3"]): M.put(drum(d), b + 2.5 + i * .25, .42, .5 - i * .2, .15)
        if build:
            st = .5 if k < 30 else .25
            for h in range(int(4 / st)): M.put(drum("snare"), b + h * st, .10 + .05 * (k - 28) + .10 * h * st / 4, 0, .15)
            M.seq("lead", ["D5:1 F5:1 A5:1 D6:1", "F5:1 A5:1 C6:1 F6:1", "G5:.5 B5:.5 D6:.5 G6:.5 B5:.5 D6:.5 G6:.5 B6:.5", "G6:.5 G6:.5 G6:.5 G6:.5 G6:1.5 -:.5"][k - 28], b, .24, 0, .3)
    M.out("race")

def snow():
    """قمة الثلج: 160 نبضة/د، لا صغير: أجراس شتوية ولحن سريع كالتزلج — 32 مازورة، حلقة متصلة"""
    M = Mix(128, 160); prog = "Am F C G Am F G E".split() + "Am F C G Dm Am E Am".split() + "F G C Am F G E E".split() + "Am Em F C Dm F E E".split()
    A = ["A4:.5 C5:.5 E5:.5 A5:1 G5:.5 E5:1", "F5:.5 E5:.5 C5:.5 F5:1 E5:.5 C5:1", "E5:.5 G5:.5 C6:.5 G5:1 E5:.5 G5:1", "D5:.5 G5:.5 B5:.5 D6:1 B5:.5 G5:1", "A5:.5 C6:.5 E6:.5 C6:1 A5:.5 E5:1", "F5:.5 A5:.5 C6:.5 A5:1 F5:.5 C6:1", "B5:.5 A5:.5 G5:.5 B5:1 D6:.5 B5:1", "G#5:.5 B5:.5 E6:.5 B5:1 G#5:.5 E5:1"]
    A2 = A[:4] + ["F5:.5 A5:.5 D6:1 C6:.5 A5:.5 F5:1", "E5:.5 A5:.5 C6:1 B5:.5 A5:.5 E5:1", "G#5:1 B5:1 D6:.5 C6:.5 B5:1", "A5:1.5 E5:.5 A5:1.5 -:.5"]
    B = ["C6:1.5 A5:.5 F6:2", "D6:1.5 B5:.5 G6:2", "E6:1.5 D6:.5 C6:1 G5:1", "A5:1 C6:1 E6:2", "F6:1.5 E6:.5 C6:2", "G6:1.5 F6:.5 D6:2", "E6:1 D6:1 B5:1 G#5:1", "E6:.5 E6:.5 G#6:.5 E6:.5 B6:1.5 -:.5"]
    for k, l in enumerate(A): M.seq("bell", l, k * 4, .20, .15, .45, 12); M.seq("pluck", l, k * 4, .34, -.1, .3)
    for k, l in enumerate(A2): M.seq("lead", l, 32 + k * 4, .27, .05, .3); M.seq("bell", l, 32 + k * 4, .10, -.3, .4, 12)
    for k, l in enumerate(B): M.seq("brass", l, 64 + k * 4, .25, 0, .3); M.seq("lead", l, 64 + k * 4, .15, .25, .3)
    for k, c in enumerate(prog):
        b = k * 4; q = chord(c, 4); root = m(CH[c].split()[0] + "2"); calm = k < 2 or 24 <= k < 28
        for x in q: M.note("pad", x, b, 4, .08 if not calm else .13, (x % 3 - 1) * .5, .4, 1.0)
        for e in range(8): M.note("bass", root + (0, 0, 12, 0, 7, 0, 12, 7)[e], b + e * .5, .5, .20 if not calm else .12, 0, .02, .75)
        ar = [q[0] + 12, q[2], q[1] + 12, q[2], q[2] + 12, q[1] + 12, q[0] + 12, q[1]]
        for e in range(16): M.note("bell" if k >= 24 else "pluck", ar[e % 8] + 12, b + e * .25, .25, .055 if k >= 24 else .08, .5 * (-1) ** e, .4)
        for h in range(8): M.put(drum("shk"), b + h * .5, .30 if h % 2 else .16, .4, .1)        # أجراس الزلاجة
        for h in (0, .5, 1, 1.5, 2, 2.5, 3, 3.5): M.note("bell", 96 + (3 if h % 1 else 0), b + h, .25, .030, -.45, .3)
        if not calm:
            for h in (0, 1, 2, 3) if k >= 16 else (0, 1.5, 2): M.put(drum("kick"), b + h, .60, 0, .02)
            for h in (1, 3): M.put(drum("snare"), b + h, .44, .05, .2); M.put(drum("clap"), b + h, .24, -.1, .25)
            for h in range(8): M.put(drum("hat" if h % 2 == 0 else "ohat"), b + h * .5, .24, .3, .05)
        if k % 8 == 0: M.put(drum("crash"), b, .30, -.2, .3)
        if k % 8 == 7:
            for i, d in enumerate(["tom1", "tom2", "tom2", "tom3"]): M.put(drum(d), b + 3 + i * .25, .42, .4 - i * .2, .15)
    M.out("snow")

def rumble():
    """هدير الانهيار الثلجي"""
    t = np.arange(int(3.6 * SR)) / SR; r = np.random.default_rng(9); x = filt(r.normal(size=len(t)), 130) * 3.2 + filt(r.normal(size=len(t)), [250, 1400], "band") * .35 * (1 + .6 * np.sin(2*np.pi*7*t)); x *= np.minimum(t / .5, 1) * np.clip((3.6 - t) / 1.8, 0, 1); x = np.tanh(x * 1.4); save("s_rumble", x * .85 / np.abs(x).max(), 3)

def carve():
    """حفّ اللوح على الثلج (حلقة متصلة) وفرقعة ألعاب نارية"""
    n = int(2.4 * SR); k = int(.3 * SR); r = np.random.default_rng(21); x = filt(r.normal(size=n + k), [700, 5200], "band") + .5 * filt(r.normal(size=n + k), [180, 700], "band"); t = np.arange(n + k) / SR
    x *= 1 + .28 * np.sin(2*np.pi*t*5/2.4) + .16 * np.sin(2*np.pi*t*13/2.4 + 1); w = np.linspace(0, 1, k); y = x[:n].copy(); y[:k] = x[:k] * np.sqrt(w) + x[n:] * np.sqrt(1 - w); save("s_carve", y * .6 / np.abs(y).max(), 3)
    t = np.arange(int(1.1 * SR)) / SR; b = np.sin(2*np.pi*(62*t + 60/16*(1-np.exp(-16*t)))) * np.exp(-t*8) + .8*filt(r.normal(size=len(t)), 1100)*np.exp(-t*9); c = filt(r.normal(size=len(t)), 3500, "high") * (r.random(len(t)) > .985) * np.exp(-np.abs(t - .35)*6) * 2.2; y = np.tanh(1.5*(b + c)); save("s_firework", y * .8 / np.abs(y).max(), 3)

def volcano():
    """البركان: 148 نبضة/د، ري صغير: طبول قبلية ونحاس درامي — 32 مازورة، حلقة متصلة"""
    CH["Gm"] = "G Bb D"; CH["A"] = "A C# E"; M = Mix(128, 148); prog = "Dm Dm Bb C Dm Dm Gm A".split() + "Dm C Bb A Dm F Gm A".split() + "Bb C Dm Dm Gm Dm A A".split() + "Dm Bb F C Gm Dm A Dm".split()
    A_ = ["D5:.75 D5:.25 F5:.5 A5:.5 G5:.5 F5:.5 E5:1", "D5:.75 E5:.25 F5:.5 D5:.5 A4:1.5 -:.5", "Bb5:.75 A5:.25 G5:.5 F5:.5 D5:1 F5:1", "E5:.5 G5:.5 C6:.5 Bb5:.5 G5:1 E5:1", "D5:.75 D5:.25 F5:.5 A5:.5 D6:1 C6:1", "A5:.75 G5:.25 F5:.5 E5:.5 D5:1.5 -:.5", "G5:.5 Bb5:.5 D6:.5 Bb5:.5 G5:1 F5:1", "E5:.5 A5:.5 C#6:.5 E6:.5 A5:1.5 -:.5"]
    B = ["D6:1.5 C6:.5 Bb5:1 F5:1", "E6:1.5 D6:.5 C6:1 G5:1", "F6:1 E6:.5 D6:.5 A5:2", "D6:.5 E6:.5 F6:.5 D6:.5 A5:2", "G6:1 F6:.5 D6:.5 Bb5:2", "A5:.5 D6:.5 F6:1 E6:.5 D6:1.5", "C#6:1 E6:1 A6:1.5 G6:.5", "E6:.5 C#6:.5 A5:.5 C#6:.5 E6:1.5 -:.5"]
    for k, l in enumerate(A_): M.seq("brass", l, k * 4, .27, 0, .3, -12); M.seq("lead", l, 32 + k * 4, .26, .1, .3); M.seq("brass", l, 32 + k * 4, .16, -.2, .3, -12)
    for k, l in enumerate(B): M.seq("lead", l, 64 + k * 4, .27, 0, .35); M.seq("brass", l, 64 + k * 4, .17, .2, .3, -12)
    for k in range(8): M.seq("lead", (A_ if k < 6 else B)[k], 96 + k * 4, .25, 0, .3); M.seq("pluck", A_[k], 96 + k * 4, .16, -.3, .3, 12)
    for k, c in enumerate(prog):
        b = k * 4; q = chord(c, 4); root = m(CH[c].split()[0] + "2"); big = k >= 8
        for x in q: M.note("pad", x, b, 4, .09, (x % 3 - 1) * .5, .4, 1.0)
        for e, o in enumerate((0, 0, 12, 0, 0, 12, 0, 7)): M.note("bass", root + o, b + e * .5, .5, .22, 0, .02, .7)
        for h, d, g in ((0, "tom3", .55), (.75, "tom3", .35), (1.5, "tom2", .42), (2, "tom3", .5), (2.75, "tom1", .32), (3.25, "tom2", .36), (3.5, "tom1", .30)): M.put(drum(d), b + h, g, (h - 2) * .25, .18)
        for h in (0, 1, 2, 3) if big else (0, 2): M.put(drum("kick"), b + h, .6, 0, .02)
        for h in (1, 3): M.put(drum("clap"), b + h, .34, .1, .3); M.put(drum("snare"), b + h, .34 if big else .15, 0, .2)
        for h in range(8): M.put(drum("shk"), b + h * .5, .30 if h % 2 else .18, .4, .1)
        for h in (.5, 1.5, 2.5, 3.5):
            for x in q[1:]: M.note("brass", x, b + h, .25, .06, -.3, .25, .7)
        if k % 8 == 0: M.put(drum("crash"), b, .34, -.2, .3); M.put(drum("boom"), b, .5, 0, .3)
    M.out("volcano")

def volcfx():
    """عربة على سكة (حلقة)، صوت تبديل السكة، وسقوط حجر"""
    r = np.random.default_rng(31); n = int(1.6 * SR); t = np.arange(n) / SR; x = filt(r.normal(size=n + 4410), [90, 900], "band")[4410:] * (.8 + .3 * np.sin(2*np.pi*t*5/1.6)); 
    for i in range(8):
        for o, g in ((0, 1), (.055, .7)): j = int((i * .2 + o) * SR); L = min(n - j, 2600); tt = np.arange(L) / SR; x[j:j + L] += g * (np.sin(2*np.pi*210*tt) + .5*np.sin(2*np.pi*930*tt)) * np.exp(-tt * 70) * .55
    k = 2200; w = np.linspace(0, 1, k); x[:k] = x[:k] * w + x[-1] * (1 - w) * 0; save("s_cart", x * .6 / np.abs(x).max(), 3)
    t = np.arange(int(.35 * SR)) / SR; y = sum(a * np.sin(2*np.pi*f*t) * np.exp(-t*d) for f, a, d in ((820, 1, 16), (1730, .6, 22), (2890, .4, 30), (240, .8, 24))) + .5 * filt(r.normal(size=len(t)), 2500, "high") * np.exp(-t * 60); save("s_rail", y * .8 / np.abs(y).max(), 3)
    t = np.arange(int(1.2 * SR)) / SR; y = np.sin(2*np.pi*(44*t + 70/14*(1-np.exp(-14*t)))) * np.exp(-t*5) + .9*filt(r.normal(size=len(t)), 900)*np.exp(-t*7) + .25*filt(r.normal(size=len(t)), 2500, "high")*np.exp(-t*12); y = np.tanh(1.7 * y); save("s_meteor", y * .85 / np.abs(y).max(), 3)

def city():
    """المدينة: 150 نبضة/د (نبضتان ونصف في الثانية: الجسور تنطفئ كل 4 نبضات)، سينث-ويف بلحن أصلي"""
    CH["Gm"] = "G Bb D"; M = Mix(128, 150); prog = "Am F C G Am F Dm E".split() * 2 + "F G Am Am F G C E".split() + "Am F C G Dm F E Am".split(); CH["E"] = "E G# B"; CH["Am"] = "A C E"; CH["F"] = "F A C"; CH["C"] = "C E G"; CH["G"] = "G B D"; CH["Dm"] = "D F A"
    A_ = ["A5:.5 -:.25 A5:.25 C6:.5 B5:.5 A5:1 E5:1", "F5:.75 G5:.25 A5:.5 C6:.5 A5:1.5 -:.5", "G5:.5 -:.25 G5:.25 C6:.5 E6:.5 D6:1 C6:1", "B5:.75 A5:.25 G5:.5 B5:.5 D6:1.5 -:.5", "E6:.5 -:.25 E6:.25 D6:.5 C6:.5 B5:1 A5:1", "C6:.75 B5:.25 A5:.5 F5:.5 A5:1.5 -:.5", "D6:.5 C6:.5 A5:.5 F5:.5 D5:1 F5:1", "E5:.5 G#5:.5 B5:.5 E6:.5 D6:1 B5:1"]
    B = ["C6:1.5 A5:.5 F5:1 A5:1", "D6:1.5 B5:.5 G5:1 B5:1", "E6:1 D6:.5 C6:.5 A5:2", "E6:.5 D6:.5 C6:.5 B5:.5 A5:2", "F6:1.5 E6:.5 C6:1 A5:1", "G6:1.5 F6:.5 D6:1 B5:1", "E6:1 G6:1 E6:1 C6:1", "B5:.5 E6:.5 G#6:.5 B6:.5 G#6:1.5 -:.5"]
    for k, l in enumerate(A_): M.seq("pluck", l, k * 4, .28, 0, .35); M.seq("lead", l, 32 + k * 4, .26, .1, .35); M.seq("pluck", l, 32 + k * 4, .14, -.25, .4, 12)
    for k, l in enumerate(B): M.seq("lead", l, 64 + k * 4, .27, 0, .4); M.seq("pluck", l, 64 + k * 4, .15, .3, .4)
    for k in range(8): M.seq("lead", A_[k] if k < 6 else B[k], 96 + k * 4, .25, 0, .35); M.seq("pluck", A_[k], 96 + k * 4, .18, -.3, .4, 12)
    for k, c in enumerate(prog):
        b = k * 4; q = chord(c, 4); root = m(CH[c].split()[0] + "2"); big = k >= 8
        for x in q: M.note("pad", x, b, 4, .10, (x % 3 - 1) * .55, .45, 1.0)
        for e in range(8): M.note("bass", root + (12 if e % 2 else 0), b + e * .5, .42, .22, 0, .02, .8)
        for e in range(16): M.note("pluck", q[[0, 1, 2, 1][e % 4]] + (12 if e % 8 > 3 else 0), b + e * .25, .22, .075, .5 * (-1) ** e, .35, .8)
        for h in range(4): M.put(drum("kick"), b + h, .62, 0, .02)
        for h in (1, 3): M.put(drum("clap"), b + h, .38 if big else .28, .08, .35); M.put(drum("snare"), b + h, .26 if big else .12, 0, .3)
        for h in range(8): M.put(drum("shk"), b + h * .5, .30 if h % 2 else .14, .35, .1)
        if k % 4 == 3:
            for h, dr, g in ((3, "tom1", .3), (3.25, "tom1", .32), (3.5, "tom2", .36), (3.75, "tom3", .4)): M.put(drum(dr), b + h, g, (h - 3.4) * .6, .3)
        if k % 8 == 0: M.put(drum("crash"), b, .34, -.2, .35)
    M.out("city")

def cityfx():
    """محرك الأجنحة النفاثة (حلقة)"""
    r = np.random.default_rng(41); n = int(2.0 * SR); t = np.arange(n) / SR; x = filt(r.normal(size=n + 8820), [180, 2600], "band"); k = 8820; w = np.linspace(0, 1, k); x[:k] = x[:k] * w + x[n:n + k] * (1 - w); x = x[:n] * (.85 + .15 * np.sin(2*np.pi*t*3)); x = x / np.abs(x).max() * .6 + .22 * np.sin(2*np.pi*110*t) + .12 * np.sin(2*np.pi*220.5*t) * (1 + .3*np.sin(2*np.pi*4*t)); save("s_jet", x * .7 / np.abs(x).max(), 3)

def desert():
    """الصحراء: 138 نبضة/د، مقام حجاز على ري (ري مي♭ فا# صول لا سي♭ دو)، إيقاع مقسوم — 32 مازورة"""
    CH["D"] = "D F# A"; CH["Eb"] = "Eb G Bb"; CH["Gm"] = "G Bb D"; CH["Cm"] = "C Eb G"; M = Mix(128, 138); prog = "D D Eb D D Cm Eb D".split() * 2 + "Gm Gm D D Cm Gm Eb D".split() + "D Eb D Cm Gm Eb Cm D".split()
    A_ = ["D5:.75 Eb5:.25 F#5:.5 G5:.5 A5:1 G5:.5 F#5:.5", "G5:.5 F#5:.5 Eb5:.5 F#5:.5 D5:1.5 -:.5", "Bb5:.5 A5:.5 G5:.5 A5:.5 Bb5:.5 C6:.5 Bb5:1", "A5:.75 Bb5:.25 A5:.25 G5:.25 F#5:.5 A5:1.5 -:.5", "D6:.75 C6:.25 Bb5:.5 A5:.5 C6:1 Bb5:.5 A5:.5", "G5:.5 A5:.5 Bb5:.5 G5:.5 Eb5:1 G5:1", "Bb5:.5 A5:.25 G5:.25 F#5:.5 G5:.5 Eb5:1 F#5:1", "Eb5:.5 F#5:.25 G5:.25 F#5:.5 Eb5:.5 D5:1.5 -:.5"]
    B = ["D6:1.5 C6:.5 Bb5:1 G5:1", "Bb5:.5 C6:.5 D6:1 Bb5:1 G5:1", "A5:1.5 Bb5:.5 A5:.5 G5:.5 F#5:1", "F#5:.5 G5:.5 A5:.5 Bb5:.5 A5:1.5 -:.5", "Eb6:1.5 D6:.5 C6:1 G5:1", "D6:1.5 C6:.5 Bb5:1 D6:1", "Eb6:.5 D6:.5 C6:.5 Bb5:.5 G5:1 Bb5:1", "A5:.5 F#5:.5 G5:.5 Eb5:.5 D5:1.5 -:.5"]
    for k, l in enumerate(A_): M.seq("pluck", l, k * 4, .30, 0, .25); M.seq("lead", l, 32 + k * 4, .25, .1, .3); M.seq("pluck", l, 32 + k * 4, .18, -.25, .25)
    for k, l in enumerate(B): M.seq("lead", l, 64 + k * 4, .26, 0, .35); M.seq("brass", l, 64 + k * 4, .14, .2, .3, -12)
    for k in range(8): M.seq("lead", A_[k], 96 + k * 4, .25, 0, .3); M.seq("pluck", A_[k], 96 + k * 4, .20, -.3, .3, 12)
    for k, c in enumerate(prog):
        b = k * 4; q = chord(c, 4); root = m(CH[c].split()[0] + "2"); big = k >= 8
        for x in q: M.note("pad", x, b, 4, .08, (x % 3 - 1) * .5, .4, 1.0)
        for h, o in ((0, 0), (.75, 0), (1.5, 7), (2, 0), (2.75, 0), (3.5, 12)): M.note("bass", root + o, b + h, .5, .24, 0, .02, .75)
        for h, d, g in ((0, "tom3", .55), (.5, "tom1", .30), (1, "shk", .3), (1.5, "tom1", .42), (2, "tom3", .50), (2.5, "shk", .3), (3, "tom1", .40), (3.25, "tom1", .22), (3.5, "tom2", .28)): M.put(drum(d), b + h, g, (h - 2) * .2, .15)
        for h in (0, 2): M.put(drum("kick"), b + h, .5 if big else .35, 0, .02)
        if big:
            for h in (1, 3): M.put(drum("clap"), b + h, .32, .1, .3)
        for h in range(16): M.put(drum("shk"), b + h * .25, .16 if h % 2 else .24, .4, .1)
        if k % 8 == 0: M.put(drum("crash"), b, .28, -.2, .3)
    M.out("desert")

def desertfx():
    """خطوات النعامة (حلقة)، صيحتها، وعبور البوابة"""
    r = np.random.default_rng(51); n = int(.72 * SR); x = np.zeros(n)
    for i in range(4): j = int(i * .18 * SR); L = min(int(.10 * SR), n - j); tt = np.arange(L) / SR; x[j:j + L] += (np.sin(2*np.pi*(95 - 200*tt)*tt) * np.exp(-tt*46) + .5 * filt(r.normal(size=L), [500, 2600], "band") * np.exp(-tt*70)) * (1 if i % 2 == 0 else .8)
    save("s_hoof", x * .7 / np.abs(x).max(), 3)
    t = np.arange(int(.55 * SR)) / SR; f = 420 + 260 * np.sin(np.minimum(t * 9, 3.1)) + 40 * np.sin(2*np.pi*28*t); p = np.cumsum(f) / SR * 2 * np.pi; y = np.tanh(2.2 * (np.sin(p) + .6 * np.sin(2*p) + .3 * np.sin(3*p))) * np.sin(np.pi * np.minimum(t / .55, 1)) ** .5 * (.7 + .3 * np.sign(np.sin(2*np.pi*13*t))); save("s_squawk", filt(y, [350, 3800], "band") * .6, 3)
    t = np.arange(int(.9 * SR)) / SR; p = 2*np.pi*(220*t + 900*t*t); y = (np.sin(p) + .5*np.sin(1.5*p) + .35*np.sin(2.01*p)) * np.exp(-t*4.2) + .5 * filt(r.normal(size=len(t)), [800, 6000], "band") * np.sin(np.pi * np.minimum(t/.5, 1)) * np.exp(-t*2) + .6 * sum(np.sin(2*np.pi*q*t) * np.exp(-np.maximum(t-d, 0)*6) * (t > d) for q, d in ((880, .12), (1108, .2), (1318, .28), (1760, .36))) * .5; save("s_warp", y * .7 / np.abs(y).max(), 3)

def forest():
    """الغابة: 126 نبضة/د، مي ليدي ساحر (مي فا# صول# لا# سي دو# ري#)، أجراس ونقر وإيقاع قافز — 32 مازورة"""
    CH.update({"E": "E G# B", "F#": "F# A# C#", "C#m": "C# E G#", "B": "B D# F#", "G#m": "G# B D#"}); M = Mix(128, 126); prog = "E F# E F# C#m B E F#".split() * 2 + "C#m G#m E B C#m G#m F# F#".split() + "E F# G#m F# C#m B F# E".split()
    A_ = ["B5:.5 E6:.5 G#5:.5 B5:.5 A#5:.5 G#5:.5 F#5:1", "A#5:.5 C#6:.5 F#5:.5 A#5:.5 C#6:1.5 -:.5", "G#5:.5 B5:.5 E6:.5 D#6:.5 B5:1 G#5:1", "F#5:.5 G#5:.5 A#5:.5 C#6:.5 A#5:1.5 -:.5", "E6:.75 D#6:.25 C#6:.5 B5:.5 G#5:1 C#6:1", "D#6:.5 B5:.5 F#5:.5 B5:.5 A#5:1.5 -:.5", "G#5:.5 A#5:.5 B5:.5 E6:.5 F#6:1 E6:1", "C#6:.5 A#5:.5 G#5:.5 A#5:.5 F#5:1.5 -:.5"]
    B = ["C#6:1.5 D#6:.5 E6:1 G#5:1", "D#6:1.5 C#6:.5 B5:1 G#5:1", "E6:1 F#6:.5 G#6:.5 B5:2", "F#6:.5 D#6:.5 B5:.5 D#6:.5 F#5:2", "C#6:1.5 D#6:.5 E6:1 G#6:1", "F#6:1 D#6:.5 B5:.5 G#5:2", "A#5:.5 C#6:.5 F#6:1 E6:.5 D#6:.5 C#6:1", "A#5:.5 G#5:.5 A#5:.5 C#6:.5 F#6:1.5 -:.5"]
    for k, l in enumerate(A_): M.seq("bell", l, k * 4, .24, 0, .4); M.seq("lead", l, 32 + k * 4, .20, .1, .35); M.seq("bell", l, 32 + k * 4, .15, -.3, .4)
    for k, l in enumerate(B): M.seq("lead", l, 64 + k * 4, .22, 0, .4); M.seq("bell", l, 64 + k * 4, .13, .3, .4, 12)
    for k in range(8): M.seq("lead", A_[k], 96 + k * 4, .21, 0, .35); M.seq("pluck", A_[k], 96 + k * 4, .18, -.3, .3); M.seq("bell", A_[k], 96 + k * 4, .10, .35, .4, 12)
    for k, c in enumerate(prog):
        b = k * 4; q = chord(c, 4); root = m(CH[c].split()[0] + "2"); big = k >= 8
        for x in q: M.note("pad", x, b, 4, .10, (x % 3 - 1) * .5, .5, 1.0)
        for e in range(8): M.note("pluck", q[e % len(q)] + (12 if e % 4 == 3 else 0), b + e * .5 + (.08 if e % 2 else 0), .4, .11, .4 * (-1) ** e, .3, .7)
        for h, o in ((0, 0), (1, 12), (1.58, 0), (2, 7), (3, 12), (3.58, 7)): M.note("bass", root + o, b + h, .5, .23, 0, .02, .7)
        for h, d, g in ((.5, "tom1", .28), (1.58, "tom1", .24), (2.5, "tom2", .28), (3.58, "tom1", .30)): M.put(drum(d), b + h, g, (h - 2) * .25, .22)
        for h in (0, 2): M.put(drum("kick"), b + h, .55 if big else .4, 0, .02)
        for h in (1, 3): M.put(drum("clap"), b + h, .28 if big else .16, .1, .3)
        for h in range(8): M.put(drum("shk"), b + h * .5 + (.08 if h % 2 else 0), .26 if h % 2 else .16, .4, .1)
        if k % 8 == 0: M.put(drum("crash"), b, .24, -.2, .35)
    M.out("forest")

def forestfx():
    """نهر (حلقة) وارتداد الفطر"""
    r = np.random.default_rng(61); n = int(3.0 * SR); t = np.arange(n) / SR; k = int(.4 * SR); x = np.concatenate([(z := filt(r.normal(size=n + k), [250, 2200], "band"))[:n]]); w = np.linspace(0, 1, k); x[:k] = x[:k] * np.sqrt(w) + z[n:] * np.sqrt(1 - w); x *= .8 + .2 * np.sin(2*np.pi*t/1.5)
    for _ in range(46): j = int(r.uniform(0, n - 3000)); f = r.uniform(420, 1100); tt = np.arange(2600) / SR; x[j:j + 2600] += .7 * np.sin(2*np.pi*(f*tt + 2600*tt*tt)) * np.exp(-tt*60) * r.uniform(.3, 1)
    save("s_river", x * .6 / np.abs(x).max(), 3)
    t = np.arange(int(.38 * SR)) / SR; f = 170 + 420 * np.minimum(t / .16, 1) ** .7 + 34 * np.sin(2*np.pi*21*t) * np.exp(-t*5); p = 2*np.pi*np.cumsum(f) / SR; y = (np.sin(p) + .35 * np.sin(2*p) + .12 * np.sin(3*p)) * np.exp(-t*8.5) * np.minimum(t * 300, 1); save("s_boing", y * .75 / np.abs(y).max(), 3)

def menu():
    """108 نبضة/د، صول كبير: لحن قافز مرح، 16 مازورة"""
    M = Mix(64, 108); prog = "G D Em C G D C D Em C G D Em C D G".split(); CH["Em"] = "E G B"; CH["D"] = "D F# A"
    L = ["B4:.75 D5:.25 G5:1 F#5:.5 G5:.5 D5:1", "A4:.75 D5:.25 F#5:1 E5:.5 F#5:.5 D5:1", "B4:.5 E5:.5 G5:.5 B5:.5 A5:.5 G5:.5 E5:1", "E5:.5 G5:.5 C6:1 B5:.5 G5:.5 E5:1",
         "B4:.75 D5:.25 G5:1 F#5:.5 G5:.5 B5:1", "A5:.75 F#5:.25 D5:1 E5:.5 F#5:.5 A5:1", "G5:.5 E5:.5 C5:.5 E5:.5 G5:1 C6:1", "A5:.5 F#5:.5 A5:.5 C6:.5 D6:1.5 -:.5",
         "B5:1 G5:.5 B5:.5 E6:1 D6:.5 B5:.5", "C6:1 G5:.5 C6:.5 E6:1.5 -:.5", "D6:.5 B5:.5 G5:.5 B5:.5 D6:1 B5:1", "A5:.5 B5:.5 A5:.5 F#5:.5 D5:1.5 -:.5",
         "B5:1 G5:.5 B5:.5 E6:1 G6:1", "E6:.5 D6:.5 C6:.5 G5:.5 E5:1 G5:1", "F#5:.5 A5:.5 D6:.5 F#6:.5 E6:.5 D6:.5 A5:1", "G6:.5 D6:.5 B5:.5 D6:.5 G5:1.5 -:.5"]
    for k, l in enumerate(L): M.seq("pluck", l, k * 4, .50, .1, .35, 0); M.seq("lead", l, k * 4, .11 if k < 8 else .17, -.15, .35)
    for k, c in enumerate(prog):
        b = k * 4; q = chord(c, 4); r = m(CH[c].split()[0] + "2")
        for x in q: M.note("pad", x, b, 4, .10, (x % 3 - 1) * .5, .4, 1.0)
        for h, d, o in ((0, .75, 0), (1.5, .5, 7), (2, .75, 12), (3.5, .5, 7)): M.note("bass", r + o, b + h, d, .19, 0, .03)
        for h in (1, 3, 1.5 if k % 2 else 3.5):
            for x in q: M.note("pluck", x + 12, b + h, .5, .13, -.4, .3)
        for h in (0, 2): M.put(drum("kick"), b + h, .5, 0, .02)
        if k % 2: M.put(drum("kick"), b + 2.5, .35, 0, .02)
        for h in (1, 3): M.put(drum("clap"), b + h, .30, .05, .3)
        for h in range(8): M.put(drum("shk"), b + h * .5, .32 if h % 2 else .18, .35, .1)
        if k % 8 == 0: M.put(drum("crash"), b, .2, 0, .3)
        if k % 4 == 3:
            for i in range(4): M.note("bell", q[i % 3] + 24 + 12 * (i // 3), b + 3 + i * .25, .5, .10, .5 - i * .3, .5)
    M.out("menu")

def intro():
    """مقدمة 21 نبضة عند 133.33: 4 رافعة، 3×3 منافسون، 4 اللاعب، 4 التفاف — ضربة عند كل قطع"""
    M = Mix(21, 133.3333, False); cuts = [(0, "C", 4), (4, "F", 3), (7, "G", 3), (10, "Am", 3), (13, "C", 4), (17, "G", 4)]
    fan = {0: "G4:.5 C5:.5 E5:1 G5:2", 4: "A5:.5 F5:.5 A5:.5 C6:1.5", 7: "B5:.5 G5:.5 B5:.5 D6:1.5", 10: "C6:.5 A5:.5 C6:.5 E6:1.5", 13: "C6:.5 E6:.5 G6:1 E6:.5 G6:1.5", 17: "D6:.5 D6:.5 E6:.5 F6:.5 G6:2"}
    for i, (b, c, L) in enumerate(cuts):
        q = chord(c, 3); M.put(drum("boom"), b, .62, 0, .25); M.put(drum("crash"), b, .42, .2 * (-1) ** i, .3)
        for x in q + [q[0] + 12]: M.note("brass", x + 12, b, .6, .20, (x % 3 - 1) * .4, .4); M.note("pad", x + 12, b, L, .12, (x % 3 - 1) * .6, .4, 1)
        r = m(CH[c].split()[0] + "2")
        for e in range(L * 2): M.note("bass", r + (12 if e % 2 else 0), b + e * .5, .5, .19, 0, .03, .8)
        for e in range(L * 4): M.put(drum("tom3" if e % 4 == 0 else ("tom2" if e % 4 == 2 else "shk")), b + e * .25, .34 if e % 2 == 0 else .3, .3 * (-1) ** e, .2)
        M.seq("brass", fan[b], b, .30, 0, .4); M.seq("lead", fan[b], b, .15, .2, .4)
        if i:   # صعود قبل كل قطع
            t = np.arange(int(.45 * SR)) / SR; M.put(filt(R.normal(size=len(t)), 3000, "high") * (t / .45) ** 3 * .4, b - 1, .5, 0, .2)
    for h in range(16): M.put(drum("snare"), 17 + h * .25, .08 + .02 * h, 0, .2)
    M.dry = M.dry[:, : M.n + int(.8 * SR)]; M.wet = M.wet[:, : M.n + int(.8 * SR)]; f = np.ones(M.dry.shape[1]); k = int(.8 * SR); f[-k:] = np.linspace(1, 0, k); M.dry *= f; M.wet *= f; M.out("intro")

def finish():
    M = Mix(12, 140, False); M.seq("brass", "G4:.33 C5:.33 E5:.34 G5:1 E5:.5 G5:.5 C6:3", 0, .34, 0, .4); M.seq("lead", "G5:.33 C6:.33 E6:.34 G6:1 E6:.5 G6:.5 C7:3", 0, .14, .2, .4)
    for b, c, L in ((1, "C", 1), (2, "F", .5), (2.5, "G", .5), (3, "C", 4)):
        for x in chord(c, 4): M.note("brass", x, b, min(L, 2.5), .16, (x % 3 - 1) * .4, .4); M.note("pad", x, b, L, .14, 0, .4, 1)
        M.note("bass", m(CH[c].split()[0] + "2"), b, L, .4); M.put(drum("kick"), b, .6); M.put(drum("snare"), b, .3, 0, .3)
    M.put(drum("crash"), 3, .5, 0, .3); M.put(drum("boom"), 3, .8, 0, .3)
    for i in range(12): M.note("bell", chord("C", 6)[i % 3] + 12 * (i // 6), 3 + i * .25, .5, .10, .6 * (-1) ** i, .5)
    M.out("finish")

def sfx():
    T = lambda d: np.arange(int(d * SR)) / SR; ns = lambda t: R.normal(size=len(t)); w = lambda t, f: np.sin(2*np.pi*np.cumsum(np.broadcast_to(f, t.shape)) / SR); fx = {}
    t = T(.07); fx["click"] = w(t, 900 - 4000*t) * np.exp(-t*60)
    t = T(.35); fx["coin"] = np.where(t < .07, w(t, 1319), 0) * .8 + np.where(t >= .07, w(t, 1760) * np.exp(-(t-.07)*12), 0) + .3*np.where(t >= .07, w(t, 3520) * np.exp(-(t-.07)*20), 0)
    t = T(.28); fx["jump"] = w(t, 260 + 900*t**.8) * np.exp(-t*9) + .15*filt(ns(t), 2500, "high")*np.exp(-t*25)
    t = T(.18); fx["land"] = w(t, 90 + 60*np.exp(-t*40)) * np.exp(-t*22) + .35*filt(ns(t), 900)*np.exp(-t*30)
    t = T(.22); fx["swing"] = filt(ns(t), [700, 4500], "band") * np.sin(np.pi*t/.22)**2
    t = T(.42); fx["punch"] = np.tanh(3*(w(t, 60 + 170*np.exp(-t*28)) * np.exp(-t*11) + .8*filt(ns(t), 2600)*np.exp(-t*38) + .5*np.where(t < .012, ns(t), 0)))
    t = T(.45); fx["hurt"] = np.tanh(2*(w(t, 70 + 120*np.exp(-t*20))*np.exp(-t*9) + .5*filt(ns(t), 1800)*np.exp(-t*22))) + .25*w(t, 700 - 900*t)*np.exp(-t*8)
    t = T(.5); fx["crate"] = sum(np.where(t > q, filt(ns(t), [300 + 500*i, 2500 + 900*i], "band") * np.exp(-np.maximum(t-q, 0)*34), 0) for i, q in enumerate((0, .035, .08, .15))) + .6*w(t, 110)*np.exp(-t*20)
    t = T(.7); fx["boost"] = filt(ns(t), [500, 6000], "band") * np.sin(np.pi*np.clip(t/.7, 0, 1))**.6 * np.exp(-t*2) * .7 + .4*w(t, 200 + 900*t)*np.exp(-t*4)
    t = T(.8); fx["fall"] = w(t, 900*np.exp(-t*2.2)) * np.clip((.8-t)*4, 0, 1) * .8
    t = T(.22); fx["beep"] = (w(t, 660) + .3*w(t, 1320)) * np.exp(-t*8)
    t = T(.7); fx["go"] = (w(t, 1047) + .5*w(t, 1319) + .5*w(t, 1568) + .3*w(t, 2093)) * np.exp(-t*4.5)
    t = T(.8); fx["fire"] = filt(ns(t), 1700) * (1 + .6*filt(ns(t), 25)/.03*.1) * np.exp(-t*3) * np.clip(t*18, 0, 1) + .5*w(t, 90 + 60*t)*np.exp(-t*4)
    t = T(1.0); fx["ice"] = filt(ns(t), 5000, "high")*.35*np.sin(np.pi*t)**.7 + sum(np.where(t > i*.06, w(t, f)*np.exp(-np.maximum(t - i*.06, 0)*9), 0) for i, f in enumerate((2093, 2637, 3136, 2349, 3951)))*.28
    t = T(.6); fx["zap"] = np.sign(w(t, 110 + 80*np.sign(w(t, 31)))) * filt(ns(t), 3000, "high") * np.exp(-t*7) + .3*w(t, 1800 - 2500*t)*np.exp(-t*10)
    t = T(.8); fx["magic"] = sum(np.where(t > i*.07, w(t, f)*np.exp(-np.maximum(t - i*.07, 0)*8), 0) for i, f in enumerate((784, 988, 1175, 1480, 1976)))*.4
    t = T(.7); fx["stomp"] = np.tanh(3*w(t, 38 + 70*np.exp(-t*14))*np.exp(-t*5)) + .5*filt(ns(t), 500)*np.exp(-t*8)*4
    t = T(.9); fx["rocket"] = filt(ns(t), [150, 2600], "band") * np.clip(t*14, 0, 1) * np.exp(-t*2.8) + .3*w(t, 120 + 500*t)*np.exp(-t*3)
    t = T(.8); fx["shield"] = sum(w(t, f)*a for f, a in ((392, 1), (587, .7), (1046, .4), (1580, .25))) * np.exp(-t*5)
    t = T(.35); fx["card"] = filt(ns(t), [900, 7000], "band") * (t/.35)**2 * .8 
    t = T(.9); fx["splash"] = filt(ns(t), [350, 5200], "band") * (np.exp(-t*5) + .5*np.exp(-((t-.22)/.07)**2)) * np.clip(t*60, 0, 1) + .4*w(t, 240*np.exp(-t*9))*np.exp(-t*12)
    t = T(.42); fx["rankup"] = sum(np.where(t > i*.075, w(t, f)*np.exp(-np.maximum(t - i*.075, 0)*11), 0) for i, f in enumerate((784, 1047, 1319)))
    t = T(.36); fx["rankdown"] = sum(np.where(t > i*.09, w(t, f)*np.exp(-np.maximum(t - i*.09, 0)*11), 0) for i, f in enumerate((587, 440)))
    t = T(.35); fx["near"] = filt(ns(t), [1200, 8000], "band") * np.exp(-((t-.12)/.06)**2) + .25*w(t, 1500 + 1500*t)*np.exp(-t*12)
    t = T(3.4); vo = sum(filt(ns(t), [f*.85, f*1.18], "band")*a for f, a in ((620, 1), (1150, .8), (2500, .4))); fx["cheer"] = vo * np.clip(t*3, 0, 1) * np.clip((3.4-t)*1.1, 0, 1) * (1 + .35*np.sin(2*np.pi*5.3*t) * np.sin(2*np.pi*1.7*t)) + .25*sum(np.where((t*7.3 + p) % 1 < .06, ns(t), 0) for p in (0, .31, .63)) * np.clip((3.4-t), 0, 1) * .3
    t = T(1.1); fx["bees"] = (.6*np.sign(w(t, 205 + 22*np.sin(2*np.pi*7*t))) + .5*np.sign(w(t, 251 + 18*np.sin(2*np.pi*9*t))))*np.clip(t*12, 0, 1)*np.clip((1.1-t)*4, 0, 1); fx["bees"] = filt(fx["bees"], [260, 2600], "band")
    t = T(.30); fx["throw"] = filt(ns(t), [500, 3600], "band")*np.exp(-((t-.09)/.06)**2) + .35*w(t, 420 + 900*t)*np.exp(-t*11)
    t = T(.28); fx["gift"] = sum(np.where(t > i*.05, w(t, f)*np.exp(-np.maximum(t - i*.05, 0)*14), 0) for i, f in enumerate((659, 880, 1175, 1568)))
    t = T(.9); fx["thunder"] = filt(ns(t), [40, 900], "band")*np.exp(-t*4.5)*1.6 + filt(ns(t), [1500, 9000], "band")*np.exp(-t*26)
    for k, y in fx.items(): n = min(len(y)//2, 220); y = np.array(y, float); y[-n:] *= np.linspace(1, 0, n); y[:40] *= np.linspace(0, 1, 40); save("s_" + k, y / np.abs(y).max() * .85, 3)
if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for k in sys.argv[1:] or ["menu", "race", "snow", "rumble", "carve", "volcano", "volcfx", "city", "cityfx", "desert", "desertfx", "forest", "forestfx", "intro", "finish", "sfx"]: globals()[k]()
