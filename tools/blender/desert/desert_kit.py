"""عناصر حلبة «الصحراء» المجسمة (منمذجة هنا، مستوحاة من صورتها في شاشة المسارات): حجر رملي بكتل كبيرة وحواف ناعمة.
التشغيل: python3 desert_kit.py [اسم...]"""
import sys, os, math, numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../valley"))
import valley_kit as K
from valley_kit import M, hx, mix, box, tube, blob, rock, lathe, post, cliff, boulder
K.OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/desert"); rs = np.random.default_rng
K.ROCK_D, K.ROCK, K.ROCK_L = hx("8a4a2c"), hx("d08a50"), hx("f2c47e"); K.MOSS_D, K.MOSS, K.MOSS_L = hx("c88a4a"), hx("eeb568"), hx("ffdc98")
K.rock.__defaults__ = K.rock.__defaults__[:-2] + ((K.ROCK_D, K.ROCK, K.ROCK_L), 1)
ST = (hx("9c6a3e"), hx("dba462"), hx("f8d694")); SD = (hx("7a4c30"), hx("b37c48"), hx("d9a868")); WD = (hx("5a3420"), hx("8f5a30"), hx("c08a4c")); RED = hx("d42a20"); GO = hx("ffc93a"); GN = (hx("2f7a2a"), hx("5cb03a"), hx("a8dc58")); DK = hx("4a3226")
def blk(m, c, s, sd, yaw=0., col=ST, cuts=4, bev=.07): rock(m, c, s, sd, cuts, bev, 0, yaw, col=col)
def star(m, c, r, sg, col=GO, k=.45):
    c = np.array(c, float); V = [c] + [c + [r * (1 if i % 2 == 0 else k) * math.sin(math.pi * i / 5), 0, r * (1 if i % 2 == 0 else k) * math.cos(math.pi * i / 5)] for i in range(10)]; m.add(V, [[0, 1 + i, 1 + (i + 1) % 10][::sg] for i in range(10)], col)
def arch(span=6.9, H=5.2, leg=3, depth=2.0):
    """قوس كتل مستقل كما في الصورة: ساقان مدرّجتان وعقد وحجر مفتاح منقوش"""
    m = M()
    for sg in (-1, 1):
        for i in range(leg): h = H / leg; blk(m, [sg * (span + 1.1), 0, h * (i + .5)], [2.5 - .12 * i, depth + .3 - .1 * i, h * 1.02], 10 + i + sg * 7)
        blk(m, [sg * (span + 1.1), 0, .2], [3.0, depth + .8, .9], 40 + sg, col=SD)
    n = 13; r = span + 1.0
    for i in range(n): t = math.pi * (i + .5) / n; blk(m, [r * math.cos(t), 0, H + r * .62 * math.sin(t)], [1.75 if i != n // 2 else 2.0, depth, 1.95 if i != n // 2 else 2.4], 60 + i, 0, ST if i % 3 else SD); v = np.array(m.v)
    box(m, [0, -depth / 2 - .10, H + r * .62], [1.1, .16, 1.1], SD[0], bev=.04); star(m, [0, -depth / 2 - .20, H + r * .62], .42, 1)
    for sg in (-1, 1): blk(m, [sg * (span - .2), .1, H + r * .62 + .1], [1.8, 1.6, 1.0], 90 + sg)
    return m
def aqueduct(L=12., H=30.):
    """باكية قناة معلقة: دعامتان وعقد تحت الطريق (السطح عند z=0، بطول 12 م على Y)"""
    m = M(); n = 9; r = 4.3
    for k in range(5): h = H / 5; blk(m, [0, -L / 2, -1.6 - h * (k + .5)], [12.6 + .5 * k, 3.3 + .25 * k, h * 1.02], 5 + k, 0, ST if k % 2 else SD, 3, .04)
    for sg in (-1, 1):
        for i in range(n): t = math.pi * (i + .5) / n; blk(m, [sg * 6.1, r * math.cos(t), -6.2 + r * math.sin(t)], [1.0, 1.55, 1.5], 30 + i + sg * 13, 0, ST if i % 2 else SD, 3)
        m.add([[sg * 6.0, r * math.cos(math.pi * i / 10), -6.2 + r * math.sin(math.pi * i / 10)] for i in range(11)] + [[sg * 6.0, L / 2 * math.cos(math.pi * i / 10) * (1 if i in (0, 10) else 1), -.6] for i in range(11)], [[i, i + 1, 12 + i, 11 + i][::sg] for i in range(10)], ST[1] * .85)
    P = [(r * math.cos(math.pi * i / 10), -6.2 + r * math.sin(math.pi * i / 10)) for i in range(11)]
    for i in range(10): (y0, z0), (y1, z1) = P[i], P[i + 1]; m.add([[-6, y0, z0], [6, y0, z0], [6, y1, z1], [-6, y1, z1]], [[3, 2, 1, 0], [0, 1, 2, 3]], SD[0] * .7)
    return m
def parapet(L=4.):
    m = M(); blk(m, [-1.05, 0, .34], [2.0, .7, .72], 3); blk(m, [1.0, .02, .32], [2.0, .68, .68], 4, 0, SD); blk(m, [-1.9, 0, .55], [.75, .9, 1.25], 5); return m
def wfence(L=4.):
    m = M(); K.R = rs(6); post(m, [-L / 2, 0, -.4], 1.7, .17, WD)
    for z in (.55, 1.05): tube(m, [[-L / 2, 0, z], [0, 0, z + K.R.uniform(-.05, .05)], [L / 2, 0, z]], [.09, .08, .09], 6, WD, rough=.06)
    return m
def column(seed=1, H=7., broken=False):
    m = M(); q = rs(seed); blk(m, [0, 0, .35], [2.3, 2.3, .9], seed); n = 5 if not broken else 3
    for i in range(n): h = H / 5; lathe(m, [(.78 + .02 * (i % 2), 0), (.84, .12), (.84, h - .12), (.78, h)], 10, [SD[0], ST[1], ST[1] * 1.05, SD[0]], [q.uniform(-.04, .04), q.uniform(-.04, .04), .8 + i * h])
    if not broken: lathe(m, [(.8, 0), (1.35, .55), (1.35, .8)], 10, [SD[1], ST[2], ST[2]], [0, 0, .8 + H]); blk(m, [0, 0, H + 1.9], [2.7, 2.7, .7], seed + 3)
    else: blk(m, [.1, 0, .8 + 3 * H / 5 + .2], [1.5, 1.5, .8], seed + 9, .4, SD)
    return m
def palm(seed=1, H=6.5):
    m = M(); K.R = rs(seed); q = rs(seed); b = q.uniform(.5, 1.1); P = [[b * (z / H) ** 2 * 1.4, .2 * math.sin(z), z] for z in np.linspace(-.3, H, 7)]; tube(m, P, [.42, .34, .30, .27, .25, .23, .22], 8, (WD[0], hx("a8743c"), hx("d09a58")), rough=.12)
    for z in np.linspace(.6, H - .4, 8): x = b * (z / H) ** 2 * 1.4; lathe(m, [(.30, 0), (.40 - .02 * z, .12), (.28, .22)], 7, [WD[0], hx("c08a4c"), WD[1]], [x, .2 * math.sin(z), z])
    top = np.array(P[-1])
    for i in range(11):
        t = i * 2.4 + q.uniform(-.2, .2); L = q.uniform(2.6, 3.4); up = .9 - .9 * (i % 3) / 2; d = np.array([math.cos(t), math.sin(t), 0]); s = np.array([-math.sin(t), math.cos(t), 0]); n = 6; V = []; C = []; A = []
        for k in range(n + 1): u = k / n; c = top + d * L * u * (1 - .12 * u) + [0, 0, up * u * 1.6 - 2.5 * u * u]; w = .52 * math.sin(math.pi * min(u * .92 + .10, 1)) + .03; V += [c - s * w - [0, 0, w * .55], c, c + s * w - [0, 0, w * .55]]; g = mix(GN[0], GN[2], u); C += [g * .85, g * 1.15, g * .85]; A += [1 - .35 * u] * 3
        F = [[k * 3 + j, k * 3 + j + 1, k * 3 + j + 4, k * 3 + j + 3] for k in range(n) for j in range(2)]; m.add(V, F + [f[::-1] for f in F], np.array(C), np.array(A))
    for t in (0, 2.1, 4.2): blob(m, top + [.3 * math.cos(t), .3 * math.sin(t), -.25], .24, 1, (1, 1, 1.1), 0., 1., (hx("6a3f20"), hx("9a6230"), hx("c98a4a")))
    return m
def cactus(seed=1, H=3.4):
    m = M(); K.R = rs(seed); c = (hx("2f7038"), hx("4f9c4a"), hx("8ccc66")); q = rs(seed)
    def col(P, r): tube(m, P, [r * .9, r, r, r * .8, r * .3], 9, c, rough=.10)
    col([[0, 0, -.2], [0, 0, H * .35], [0, 0, H * .7], [0, 0, H * .95], [0, 0, H * 1.03]], .42)
    for sg, z in ((-1, H * .38), (1, H * .55)): tube(m, [[0, 0, z], [sg * .75, 0, z + .05], [sg * .98, 0, z + .45], [sg * .98, 0, z + 1.15], [sg * .97, 0, z + 1.32]], [.24, .27, .28, .24, .08], 8, c, rough=.08)
    for p in ([0, 0, H * 1.03], [.98, 0, H * .55 + 1.33]): blob(m, p, .20, 1, (1.2, 1.2, .7), .2, 2., (hx("d43a7a"), hx("ff6aa8"), hx("ffb0d0")))
    return m
def cacti():
    """حاجز صبار منخفض يُقفز (4 م)"""
    m = M(); K.R = rs(4); q = rs(4); c = (hx("2f7038"), hx("4f9c4a"), hx("8ccc66"))
    for i in range(6): x = -1.7 + i * .68; h = q.uniform(.55, .85); blob(m, [x, q.uniform(-.12, .12), h * .5], .40, 2, (.95, .85, h * 1.25), .05, 1.5, c); blob(m, [x, 0, h * 1.02], .11, 1, (1.2, 1.2, .8), .1, 2., (hx("d43a7a"), hx("ff6aa8"), hx("ffd0e0")))
    for i in range(3): blk(m, [-1.4 + i * 1.4, .15, .08], [.7, .6, .35], i, .4, SD)
    return m
def lowwall():
    m = M()
    for i in range(3): blk(m, [-1.33 + i * 1.33, 0, .30], [1.36, .72, .64], 20 + i, 0, ST if i % 2 else SD)
    for i in range(2): blk(m, [-.7 + i * 1.4, 0, .74], [1.1, .6, .32], 30 + i)
    return m
def lintel():
    """عارضة حجرية مرتفعة: انزلق تحتها"""
    m = M()
    for sg in (-1, 1):
        for i in range(3): blk(m, [sg * 1.75, 0, .4 + i * .82], [.62, .7, .84], 50 + i + sg * 5, 0, SD if i % 2 else ST)
    blk(m, [0, 0, 2.55], [4.3, .8, .75], 60); blk(m, [0, 0, 1.72], [3.6, .5, .85], 61, 0, SD); 
    for x in (-1., 0, 1.): star(m, [x, -.30, 1.72], .27, 1)
    return m
def ball():
    m = M(); rock(m, [0, 0, 0], [2.0, 2.0, 2.0], 3, 22, .07, 0, 0, col=ST); v = np.array(m.v); v = v / np.linalg.norm(v, axis=1)[:, None] * (.25 * np.linalg.norm(v, axis=1) + .72)[:, None]; m.v = v.tolist()
    for u in (0, 1): tube(m, [[.97 * math.cos(t), .97 * math.sin(t), 0] if u == 0 else [0, .97 * math.cos(t), .97 * math.sin(t)] for t in np.linspace(0, 6.2832, 19)], [.09] * 19, 5, (SD[0], SD[0], SD[1]), rough=0, cap=False)
    return m
def swing():
    """جرة فخارية ضخمة متأرجحة بحبلين"""
    m = M(); c = (hx("a8502c"), hx("d9743c"), hx("f5a862")); lathe(m, [(.05, -.86), (.55, -.80), (.92, -.25), (.90, .25), (.48, .68), (.44, .80), (.62, .92), (.50, .96), (.30, .80)], 14, [c[0], c[1], c[1], c[2], c[1], c[1], c[2], c[2], DK])
    for z, q in ((.18, .94), (-.30, .92)): lathe(m, [(q, z - .05), (q + .03, z), (q, z + .05)], 14, [GO, hx("ffe28a"), GO])
    for sg in (-1, 1): tube(m, [[sg * .45, 0, .85], [sg * .12, 0, 5.2]], [.05, .05], 5, (K.ROPE * .7, K.ROPE, K.ROPE), rough=0)
    return m
def gantry(span=7.2, H=6.5):
    m = M(); K.R = rs(2)
    for sg in (-1, 1): post(m, [sg * span, 0, -.3], H + .6, .32, WD); tube(m, [[sg * span, 0, H - 1.6], [sg * (span - 1.6), 0, H]], [.16, .16], 6, WD)
    tube(m, [[-span - .6, 0, H], [0, 0, H + .05], [span + .6, 0, H]], [.28, .26, .28], 8, WD, rough=.05); return m
def gate(span=6.9, H=6.2):
    m = arch(span, H - 1.2, 3, 1.8); nx, nz, x0, h = 18, 3, span - .5, .46
    for i in range(nx):
        for j in range(nz):
            a, b = mix(-x0, x0, i / nx), mix(-x0, x0, (i + 1) / nx); z = H + .4 - j * h; c = hx("fff6e0") if (i + j) % 2 else hx("2a2420")
            for y, f in ((-.10, [0, 1, 2, 3]), (.10, [3, 2, 1, 0])): m.add([[a, y, z - h], [b, y, z - h], [b, y, z], [a, y, z]], [f], c)
    K.R = rs(1); tube(m, [[-span - .5, 0, H + .5], [span + .5, 0, H + .5]], [.13, .13], 6, WD); return m
def spikes():
    """رقعة أشواك 2×2 م تطلع من الأرض (الرؤوس عند z=0.85)"""
    m = M(); q = rs(3); ir = (hx("4a4650"), hx("8a8894"), hx("dcdce8"))
    for i in range(3):
        for j in range(3): x, y = -.66 + i * .66, -.66 + j * .66; lathe(m, [(.20, -.5), (.19, .05), (.11, .45), (.012, .85)], 6, [ir[0], ir[0], ir[1], ir[2]], [x, y, 0])
    return m
def spikebase(): m = M(); blk(m, [0, 0, -.06], [2.02, 2.3, .22], 7, 0, (hx("6a4a34"), hx("8a6242"), hx("a87c54")), 2, .05); [lathe(m, [(.24, .055), (.02, .06)], 8, [DK, hx("1c120e")], [-.66 + i * .66, -.66 + j * .66, 0]) for i in range(3) for j in range(3)]; return m
def door(w=8., H=5.2):
    """نصف جدار حجري منزلق (حافته الداخلية عند x=0 ويمتد نحو +x)"""
    m = M()
    for j in range(3):
        for i in range(3): blk(m, [w / 3 * (i + .5), 0, H / 3 * (j + .5)], [w / 3 * 1.0, 1.0, H / 3 * 1.0], 5 + i + j * 3, 0, ST if (i + j) % 2 else SD, 3, .045)
    lathe(m, [(.9, 0), (1.0, .10), (.8, .16), (.02, .16)], 14, [GO, GO, SD[0], SD[0]]); n = len(m.v) - 56; v = np.array(m.v[n:]); m.v[n:] = np.stack([v[:, 0] + 1.5, -v[:, 2] - .48, v[:, 1] + 2.7], 1).tolist(); star(m, [1.5, -.68, 2.7], .62, 1)
    tube(m, [[.02, -.52, .1], [.02, -.52, H - .1]], [.10, .10], 6, (GO, GO, GO), rough=0); return m
def portal(r=1.75, H=3.9):
    """إطار بوابة حجري بأحجار خضراء مضيئة (القرص المضيء يُضاف في اللعبة)"""
    m = M(); n = 11
    for i in range(n): t = -.35 + (math.pi + .70) * i / (n - 1); blk(m, [(r + .32) * math.cos(t), 0, 2.05 + (r + .32) * math.sin(t)], [.86, .95, .86], 5 + i, 0, ST if i % 2 else SD, 4)
    blk(m, [0, 0, .12], [4.3, 1.5, .5], 30, 0, SD)
    for i in range(5): t = math.pi * (i + 1) / 6; blob(m, [(r + .32) * math.cos(t), -.50, 2.05 + (r + .32) * math.sin(t)], .17, 1, (1, .5, 1), 0., 1., (hx("30ff70"),) * 3)
    return m
def pyramid(R=60., H=52.):
    m = M(); n = 13
    for i in range(n): a, b = R * (1 - i / n), H / n; c = mix(ST[1], ST[2], i / n) * (1 if i % 2 else .93); z = i * b; V = [[-a, -a, z], [a, -a, z], [a, a, z], [-a, a, z], [-a * .985, -a * .985, z + b], [a * .985, -a * .985, z + b], [a * .985, a * .985, z + b], [-a * .985, a * .985, z + b]]; m.add(V, [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7]], c)
    m.add([[-5, -5, H - .2], [5, -5, H - .2], [5, 5, H - .2], [-5, 5, H - .2], [0, 0, H + 6]], [[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4]], GO); return m
def banner():
    m = M(); K.R = rs(3); post(m, [0, 0, -.3], 6.2, .14, WD); blob(m, [0, 0, 6.0], .22, 1, (1, 1, 1), 0., 1., (GO * .8, GO, GO)); tube(m, [[-.3, 0, 5.3], [2.0, 0, 5.3]], [.07, .07], 5, WD); V = [[.15, 0, 5.2], [1.85, 0, 5.2], [1.85, .06, 2.9], [1.4, .03, 2.4], [1.0, .02, 2.9], [.6, .03, 2.4], [.15, .06, 2.9]]
    for y, f in ((-.02, [[0, 6, 4, 1], [6, 5, 4], [4, 3, 2], [4, 2, 1]]), (.02, [[1, 4, 6, 0], [4, 5, 6], [2, 3, 4], [1, 2, 4]])): m.add(np.array(V) + [0, y, 0], f, RED, .9)
    star(m, [1.0, -.05, 4.0], .62, 1, GO); star(m, [1.0, .09, 4.0], .62, -1, GO); return m
def tent():
    m = M(); K.R = rs(5); a, b = hx("d8402c"), hx("fff0d0"); n = 12; r = 3.2
    for i in range(n): t0, t1 = 6.2832 * i / n, 6.2832 * (i + 1) / n; c = a if i % 2 else b; P = lambda q, z, t: [q * math.cos(t), q * math.sin(t), z]; m.add([P(r, 2.0, t0), P(r, 2.0, t1), P(.1, 4.4, t1), P(.1, 4.4, t0)], [[0, 1, 2, 3], [3, 2, 1, 0]], c, .97); m.add([P(r, 2.0, t0), P(r, 2.0, t1), P(r * 1.02, 1.5, (t0 + t1) / 2)], [[0, 1, 2], [2, 1, 0]], c, .92)
    for i in range(4): t = .8 + i * 1.57; post(m, [r * .9 * math.cos(t), r * .9 * math.sin(t), -.2], 2.3, .10, WD)
    blk(m, [0, 0, .3], [2.2, 1.2, .7], 4, .3, WD); [lathe(m, [(.02, 0), (.26, .05), (.30, .3), (.14, .5), (.18, .6)], 8, [hx("a8502c"), hx("d9743c"), hx("f5a862"), hx("d9743c"), hx("f5a862")], [-.6 + i * .6, 0, .65]) for i in range(3)]; return m
def pots():
    m = M(); q = rs(6); c = (hx("a8502c"), hx("d9743c"), hx("f5a862"))
    for x, y, s in ((0, 0, 1.2), (1.1, .3, .85), (.4, -.8, .7)): lathe(m, [(.02, 0), (.38 * s, .02), (.62 * s, .45 * s), (.58 * s, .85 * s), (.28 * s, 1.15 * s), (.36 * s, 1.3 * s), (.24 * s, 1.28 * s)], 11, [c[0], c[1], c[1], c[2], c[1], c[2], DK], [x, y, 0])
    return m
def wallp(W=6., H=8.6):
    """لوح جدار داخلي للهرم (الوجه -Y): كتل، عمود مربع، وشريط رموز بسيطة"""
    m = M(); q = rs(9)
    for j in range(5):
        for i in range(3): blk(m, [-W / 2 + W / 3 * (i + .5) + (.5 if j % 2 else 0) * 0, .35 + q.uniform(-.05, .05), H / 5 * (j + .5)], [W / 3 * 1.01, .9, H / 5 * 1.01], 11 + i + j * 3, 0, SD if (i + j) % 2 else ST, 3, .04)
    blk(m, [-W / 2, -.05, H / 2], [1.0, 1.1, H], 44, 0, ST, 2, .05); blk(m, [-W / 2, -.12, H - .4], [1.5, 1.5, .8], 45, 0, SD)
    box(m, [.35, -.12, 4.2], [4.2, .10, 1.5], SD[0] * .8, bev=.02); g = hx("2fc8b0"); y = -.19
    star(m, [-1.2, y, 4.2], .5, 1, GO)
    m.add([[0, y, 3.7], [.9, y, 3.7], [.45, y, 4.65]], [[0, 1, 2]], g); n = 12; m.add([[1.75, y, 4.2]] + [[1.75 + .42 * math.cos(6.2832 * k / n), y, 4.2 + .42 * math.sin(6.2832 * k / n)] for k in range(n)], [[0, 1 + k, 1 + (k + 1) % n] for k in range(n)], hx("ff7a3a")); return m
def rockn(seed, s): m = boulder(seed, s, .10, 2); return m
# ---- النعامة (المقدمة -Y): أجزاء منفصلة تتحرك في اللعبة
FE, FEL, SK = hx("3a2c34"), hx("fdf4e8"), (hx("d98a78"), hx("f2b49c"), hx("ffd8c4"))
def os_body():
    """الأصل عند الورك"""
    m = M(); K.R = rs(7); blob(m, [0, .02, .18], .62, 3, (.80, 1.15, .80), .05, 1.8, (FE * .6, FE, FE * 1.8)); q = rs(7)
    for sg in (-1, 1):
        for i in range(6): t = i / 5; c = np.array([sg * (.46 + .06 * math.sin(i)), -.25 + .75 * t, .28 - .10 * t]); d = np.array([sg * .16, .42, -.10 + .08 * t]); s = np.array([0, .10, .15]); m.add([c - s, c + s, c + d + s * .4, c + d * 1.25, c + d - s * .6], [[0, 1, 2, 3, 4], [4, 3, 2, 1, 0]], np.array([FE * 1.2, FE * 1.4, FEL, FEL, FEL * .9]), .85)
    for i in range(9): a = -.9 + 1.8 * i / 8; c = np.array([.22 * math.sin(a), .60, .34]); d = np.array([.42 * math.sin(a), .30 + .08 * math.cos(i * 2), .52 * math.cos(a * .8)]); s = np.array([.10 * math.cos(a), 0, -.10 * math.sin(a)]); m.add([c - s * .6, c + s * .6, c + d * .7 + s * 1.3, c + d * 1.05, c + d * .7 - s * 1.3], [[0, 1, 2, 3, 4], [4, 3, 2, 1, 0]], np.array([FEL * .8, FEL * .8, FEL, FEL, FEL]), .75)
    blob(m, [0, -.02, .60], .34, 2, (1.15, 1.25, .42), 0., 1., (RED * .7, RED, RED * 1.3)); lathe(m, [(.36, .0), (.40, .04), (.36, .08)], 14, [GO, hx("ffe28a"), GO], [0, -.02, .57]); return m
def os_neck():
    """الأصل عند قاعدة العنق"""
    m = M(); K.R = rs(2); P = [[0, 0, 0], [0, -.22, .30], [0, -.26, .70], [0, -.20, 1.08], [0, -.24, 1.28]]; tube(m, P, [.17, .12, .095, .09, .10], 8, SK, rough=.04); lathe(m, [(.20, -.02), (.25, .05), (.19, .13)], 10, [FEL * .9, FEL, FEL], [0, -.04, .02])
    blob(m, [0, -.32, 1.40], .19, 2, (.95, 1.15, .90), 0., 1., SK); m.add([[-.10, -.46, 1.40], [.10, -.46, 1.40], [0, -.80, 1.34], [0, -.48, 1.47], [0, -.48, 1.30]], [[0, 2, 3], [3, 2, 1], [0, 4, 2], [2, 4, 1]], hx("ffb03a"))
    for sg in (-1, 1): blob(m, [sg * .15, -.38, 1.48], .085, 2, (.7, 1, 1.1), 0., 1., (hx("ffffff"),) * 3); blob(m, [sg * .205, -.42, 1.48], .042, 1, (.6, 1, 1.1), 0., 1., (hx("1a1018"),) * 3)
    for i in range(5): a = -.6 + .3 * i; m.add([[.02, -.26, 1.55], [-.02, -.26, 1.55], [.16 * math.sin(a), -.16 + .05 * i, 1.80]], [[0, 1, 2], [2, 1, 0]], FE, .8)
    tube(m, [[-.2, -.40, 1.36], [-.24, -.10, .9], [-.2, .1, .3]], [.018] * 3, 4, (RED,) * 3, rough=0); tube(m, [[.2, -.40, 1.36], [.24, -.10, .9], [.2, .1, .3]], [.018] * 3, 4, (RED,) * 3, rough=0); return m
def os_thigh(): m = M(); K.R = rs(3); tube(m, [[0, 0, .08], [0, 0, -.2], [0, 0, -.62]], [.19, .16, .07], 8, SK, rough=.04); return m
def os_shin(): m = M(); K.R = rs(4); tube(m, [[0, 0, .03], [0, .0, -.34], [0, 0, -.66]], [.075, .055, .055], 7, SK, rough=.03); [tube(m, [[x * .3, .04, -.64], [x, -.24, -.70]], [.06, .035], 5, SK, rough=0) for x in (-.09, .09)]; return m
def aloe():
    m = M(); q = rs(5)
    for i in range(12): t = i * 2.4; L = q.uniform(.6, 1.1); d = np.array([math.cos(t), math.sin(t), 0]); s = np.array([-math.sin(t), math.cos(t), 0]); m.add([-s * .10, s * .10, d * L * .5 + s * .07 + [0, 0, L * .7], d * L * .8 + [0, 0, L], d * L * .5 - s * .07 + [0, 0, L * .7]], [[0, 1, 2, 3, 4], [4, 3, 2, 1, 0]], np.array([GN[0], GN[0], GN[1], GN[2], GN[1]]), .9)
    return m
KIT = {"d_cliff_a": (lambda: cliff(1, 8, 10, 4.8, 4, False), 34), "d_cliff_b": (lambda: cliff(2, 8, 14, 4.8, 3, False), 34), "d_cliff_c": (lambda: cliff(3, 8, 6.5, 4.4, 3, False), 34), "d_rock_a": (lambda: rockn(1, (2.6, 2.2, 1.9)), 34), "d_rock_b": (lambda: rockn(2, (3.6, 2.8, 3.0)), 34), "d_rock_c": (lambda: rockn(3, (1.5, 1.3, .9)), 34),
 "d_arch": (arch, 34), "d_aq": (aqueduct, 34), "d_parapet": (parapet, 34), "d_fence": (wfence, 45), "d_col": (column, 40), "d_colb": (lambda: column(2, 7., True), 40), "d_palm_a": (palm, 60), "d_palm_b": (lambda: palm(5, 8.5), 60), "d_cactus": (cactus, 55), "d_cacti": (cacti, 55), "d_low": (lowwall, 34), "d_high": (lintel, 34), "d_ball": (ball, 34), "d_swing": (swing, 45), "d_gantry": (gantry, 40), "d_gate": (gate, 34),
 "d_spikes": (spikes, 30), "d_spikebase": (spikebase, 34), "d_door": (door, 34), "d_portal": (portal, 34), "d_pyramid": (pyramid, 10), "d_banner": (banner, 40), "d_tent": (tent, 40), "d_pots": (pots, 50), "d_wall": (wallp, 34), "d_aloe": (aloe, 40), "d_os_body": (os_body, 50), "d_os_neck": (os_neck, 50), "d_os_thigh": (os_thigh, 60), "d_os_shin": (os_shin, 60)}
if __name__ == "__main__":
    os.makedirs(K.OUT, exist_ok=True)
    for n in sys.argv[1:] or list(KIT): f, an = KIT[n]; K.export(n, f(), an, 2.6, 0 if n in ("d_pyramid", "d_spikes") else .45)
