"""أصوات الشخصيات: هتافات بلا كلمات (ضحكة، صيحة، تأوه، صرخة، احتفال، تحية، قفزة). مولّدة بالكامل بمحاكاة الحنجرة والفم، بلا تسجيلات ولا حقوق.
التشغيل: python3 tools/audio/make_voices.py [fox ...]   (numpy scipy ffmpeg) -> assets/audio/voice/<id>_<kind>.ogg"""
import numpy as np, os, subprocess, sys
from scipy.signal import lfilter, butter, sosfilt
SR = 32000; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/audio/voice"); os.makedirs(OUT, exist_ok=True)
VOW = dict(a=(760, 1200, 2550), A=(690, 1080, 2450), e=(520, 1850, 2550), i=(300, 2250, 2950), o=(480, 850, 2450), u=(400, 1000, 2350), y=(330, 2050, 2750), w=(310, 650, 2250), x=(500, 1500, 2500), m=(260, 1000, 2100))
# f0 النغمة، size حجم الفم (أكبر = صوت أصغر سنًا)، br نَفَس، gr زمجرة، vib اهتزاز
CH = dict(fox=dict(f0=255, size=1.17, br=.10, gr=.12), lulu=dict(f0=345, size=1.27, br=.14, gr=0), sosu=dict(f0=300, size=1.18, br=.10, gr=.03), bombo=dict(f0=200, size=1.10, br=.08, gr=.22), ziko=dict(f0=178, size=1.06, br=.16, gr=.05, mask=1), zain=dict(f0=235, size=1.13, br=.09, gr=.04),
          kung=dict(f0=122, size=.93, br=.08, gr=.18), dino=dict(f0=92, size=.80, br=.14, gr=.75), bibo=dict(f0=430, size=1.40, br=.12, gr=0), batboot=dict(f0=265, size=1.20, br=.06, gr=.35, squawk=1), robo=dict(f0=165, size=1.05, br=.0, gr=0, robot=1), arthur=dict(f0=104, size=.86, br=.10, gr=.55))
# كل نقطة: (زمن، مضاعف النغمة، حرف، جهر، نَفَس)
def ha(t, p, v="a", d=.125, a=1.): return [(t, p * 1.06, v, 0, .55 * a), (t + .032, p * 1.10, v, .25 * a, .45 * a), (t + .055, p * 1.08, v, a, .08), (t + d * .72, p * .97, v, .8 * a, .05), (t + d * .90, p * .92, v, 0, .12 * a)]
def kinds(c):
    lv = {"bibo": "e", "lulu": "e", "kung": "o", "dino": "A", "arthur": "A", "ziko": "e", "batboot": "a"}.get(c, "a"); st = {"kung": .185, "dino": .20, "arthur": .19, "bibo": .105, "lulu": .115}.get(c, .14); n = {"bibo": 7, "lulu": 6, "dino": 4, "kung": 4, "arthur": 4}.get(c, 5)
    L = []
    for i in range(n): L += ha(i * st, 1.28 - .30 * i / n + (.06 if i % 2 else 0), lv, st, 1 - .5 * i / n)
    return dict(
        laugh=(L, n * st + .06),
        punch=([(0, 1.05, "i", 0, .5), (.03, 1.15, "y", .6, .2), (.075, 1.62, "a", 1, .10), (.17, 1.45, "a", 1, .10), (.27, 1.0, "A", .5, .15), (.33, .85, "x", 0, .1)], .36),
        hurt=([(0, 1.35, "a", 0, .1), (.018, 1.62, "a", 1, .12), (.09, 1.45, "a", 1, .1), (.19, 1.05, "o", .8, .1), (.29, .80, "u", .35, .1), (.35, .74, "u", 0, .05)], .38),
        fall=([(0, 1.3, "w", 0, .1), (.05, 1.45, "o", .8, .1), (.14, 1.95, "a", 1, .12), (.40, 1.80, "a", 1, .12), (.75, 1.40, "a", .85, .12), (1.05, 1.0, "A", .45, .12), (1.22, .8, "o", 0, .05)], 1.26),
        win=([(0, 1.1, "w", 0, .1), (.05, 1.15, "u", .8, .08), (.22, 1.55, "u", 1, .08), (.30, 1.70, "u", .55, .2), (.345, 1.72, "u", .25, .4), (.40, 1.95, "u", 1, .08), (.62, 1.85, "u", 1, .08), (.80, 1.45, "u", .6, .08), (.90, 1.3, "u", 0, .05)], .94),
        hi=([(0, 1.12, "e", 0, .5), (.045, 1.18, "e", .9, .12), (.13, 1.42, "e", 1, .06), (.24, 1.25, "i", .85, .06), (.34, 1.0, "i", 0, .05)], .37),
        jump=([(0, 1.2, "x", 0, .45), (.03, 1.3, "A", .9, .12), (.09, 1.75, "a", .95, .1), (.15, 1.8, "x", 0, .1)], .18))
def synth(c, keys, dur, seed):
    p = CH[c]; r = np.random.default_rng(seed); n = int((dur + .05) * SR); t = np.arange(n) / SR; T = np.array([k[0] for k in keys]); I = lambda v: np.interp(t, T, v)
    sm = lambda x, ms: np.convolve(np.pad(x, 400, mode="edge"), np.hanning(int(SR * ms / 1000)) / np.hanning(int(SR * ms / 1000)).sum(), "same")[400:-400]
    mult = sm(I([k[1] for k in keys]), 18); voc = sm(I([k[3] for k in keys]), 9); asp = sm(I([k[4] for k in keys]), 9); F = [sm(I([VOW[k[2]][j] for k in keys]), 22) * p["size"] for j in range(3)]
    f0 = p["f0"] * mult
    if p.get("robot"): f0 = p["f0"] * 2 ** (np.round(np.log2(mult) * 6) / 6)          # درجات واضحة كالآلة
    else: f0 = f0 * (1 + .012 * sm(r.normal(size=n), 14) * 12 + .010 * np.sin(2 * np.pi * 5.8 * t))
    if p.get("squawk"): f0 = f0 * (1 + .05 * np.sin(2 * np.pi * 27 * t))
    ph = np.cumsum(f0) / SR; fr = ph % 1; oq = .62          # نبضة حنجرة (Rosenberg) ومشتقتها
    g = np.where(fr < oq * .7, .5 * (1 - np.cos(np.pi * fr / (oq * .7))), np.where(fr < oq, np.cos(np.pi / 2 * (fr - oq * .7) / (oq * .3)), 0)); src = np.diff(g, prepend=0) * SR / f0 * .16
    if p["gr"]: src *= 1 + p["gr"] * (.8 * np.sign(np.sin(np.pi * ph)) * .5 + .7 * np.sin(2 * np.pi * 34 * t + 2 * sm(r.normal(size=n), 20) * 12)); src += p["gr"] * .35 * r.normal(size=n) * g
    src = .25 * src + 2.6 * lfilter([1, -.93], [1], src)          # صوت مرتفع: طاقة أكثر في الحدة
    noise = r.normal(size=n) * .30; ex = src * voc + noise * (asp + p["br"] * voc * (.4 + .6 * g))
    fs = F + [np.full(n, 3500 * p["size"]), np.full(n, 4500 * p["size"])]; bw = [85, 105, 150, 220, 300]; y = ex; B = int(SR * .004)
    for f, b in zip(fs, bw):          # مرشحات الفم متسلسلة، تتغير كل 4 مللي ثانية
        f = np.minimum(f, SR * .46); o = np.empty(n); z = np.zeros(2); R = np.exp(-np.pi * b * 1.25 * p["size"] ** .5 / SR)
        for i in range(0, n, B):
            a1, a2 = -2 * R * np.cos(2 * np.pi * f[min(i + B // 2, n - 1)] / SR), R * R; o[i:i + B], z = lfilter([1 + a1 + a2], [1, a1, a2], y[i:i + B], zi=z)
        y = o
    y = y + 5.5 * sosfilt(butter(1, 2200, 'high', fs=SR, output='sos'), y) + 1.2 * sosfilt(butter(1, 700, 'high', fs=SR, output='sos'), y)          # حضور: مكبّر الهاتف لا يُسمع الغليظ
    if p['size'] < 1: y += 2.5 * sosfilt(butter(2, 900, 'high', fs=SR, output='sos'), y)
    if p.get("mask"): y = sosfilt(butter(2, 2300, fs=SR, output="sos"), y) * 1.1
    if p.get("robot"): y = .55 * y / (np.abs(y).max() + 1e-9) * (1 + .6 * np.sign(np.sin(2 * np.pi * 62 * t))) ; q = np.round(y * 22) / 22; d = int(.009 * SR); y = q + .55 * np.pad(q, (d, 0))[:n]
    y = sosfilt(butter(2, 70, "high", fs=SR, output="sos"), y); y /= np.abs(y).max() + 1e-9; y = np.tanh(y * (1.5 + p["gr"])) ; e = np.clip(np.minimum(t / .004, (t[-1] - t) / .03), 0, 1); y *= e
    rms = np.sqrt(np.mean(y[np.abs(y) > .02] ** 2)); y = y * min(.23 / rms, .92 / np.abs(y).max()); return y
def main(ids):
    for c in ids:
        for k, (keys, dur) in kinds(c).items():
            if c in ("dino", "kung", "arthur"): keys = [(a * 1.18,) + tuple(b) for a, *b in keys]; dur *= 1.18
            y = synth(c, keys, dur, hash((len(c), k == "laugh")) % 999 + ord(c[0])); subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "2", f"{OUT}/{c}_{k}.ogg"], input=y.astype("<f4").tobytes(), check=True)
if __name__ == "__main__": main(sys.argv[1:] or list(CH))
