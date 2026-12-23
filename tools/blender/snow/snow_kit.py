"""عناصر «قمة الثلج» المجسمة (منمذجة هنا كلها، مستوحاة من صورة الحلبة في شاشة المسارات). تستعمل أدوات valley_kit.
التشغيل: python3 snow_kit.py [اسم...]"""
import sys, os, math, numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../valley"))
import valley_kit as K
from valley_kit import M, hx, mix, box, tube, blob, rock, lathe, post, rope, boulder, cliff, grasscap
K.OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/snow")
SN_D, SN, SN_L = hx("9fc0ec"), hx("dcebff"), np.array([1., 1., 1.])
K.MOSS_D, K.MOSS, K.MOSS_L = SN_D, SN, SN_L                      # كل «طحلب» في الأدوات يصير ثلجًا
RK = (hx("3c4668"), hx("5f6d96"), hx("8d9cc4")); K.ROCK_D, K.ROCK, K.ROCK_L = RK
ICE_D, ICE, ICE_L = hx("3aa0e8"), hx("86d4ff"), hx("dcf6ff")
ST = (hx("56648c"), hx("8494bd"), hx("b3c1e2"))
W_D, W, W_L = K.WOOD_D, K.WOOD, K.WOOD_L; rs = np.random.default_rng
def cap(m, c, s, h=.22, seed=0, yaw=0.):
    """وسادة ثلج مدورة"""
    blob(m, np.array(c, float), 1., 2, (s[0] / 2, s[1] / 2, h), .07, 1.6, (SN_D, SN, SN_L), 1, seed)
def icicle(m, p, L, r):
    p = np.array(p, float); n = 5; V = [p + [r * math.cos(6.283 * k / n), r * math.sin(6.283 * k / n), 0] for k in range(n)] + [p + [r * .5 * math.cos(6.283 * k / n + .4), r * .5 * math.sin(6.283 * k / n + .4), -L * .45] for k in range(n)] + [p - [0, 0, L]]
    F = [[k, k + n, (k + 1) % n + n, (k + 1) % n] for k in range(n)] + [[k + n, 2 * n, (k + 1) % n + n] for k in range(n)]; m.add(V, F, np.array([ICE_L] * n + [ICE] * n + [ICE_L]))
def icicles(m, a, b, n, L, seed=0, r=.13):
    q = rs(seed); a, b = np.array(a, float), np.array(b, float)
    for i in range(n): l = L * q.uniform(.35, 1.) * (1.3 if i % 3 == 0 else .8); icicle(m, mix(a, b, (i + q.uniform(.2, .8)) / n), l, r * (.6 + .5 * l / L))
def fir(seed, H=9., tiers=5, rb=3.0):
    """شجرة تنوب مثقلة بالثلج: طبقات خضراء مزرقة فوق كل منها وسادة ثلج بأطراف متدلية"""
    q = rs(seed); m = M(); K.R = rs(seed); tube(m, [[0, 0, -.3], [0, 0, H * .3], [0, 0, H * .8]], [.42, .32, .1], 7)
    g0, g1, g2 = hx("0f3f48"), hx("1d6a62"), hx("3f9a80")
    for k in range(tiers):
        u = k / (tiers - 1); z = 1.3 + (H - 2.9) * u; r = rb * (1 - .72 * u); h = 2.5 * (1 - .30 * u); n = (11 - k) if not K.LO else 6; ph = q.uniform(0, 6)
        for lay, (rr, dz, c_in, c_out) in enumerate(((1., 0., g1, g2), (.90, .30, SN_L, SN))):
            N = n * 2; V = [[0, 0, z + h + dz * .6]]; C = [c_in]; tips = []
            for i in range(N):
                t = ph + math.pi * i / n; tip = i % 2 == 0; rad = r * rr * (q.uniform(1.0, 1.14) if tip else (.70 if lay == 0 else .74)); V.append([rad * math.cos(t), rad * math.sin(t), z + dz + (-.42 if tip else .24) * (1 - .3 * u) - (.10 if lay and tip else 0)]); C.append(c_out if tip else c_in * .85)
            for i in range(N): t = ph + math.pi * i / n; rad = r * rr * .48; V.append([rad * math.cos(t), rad * math.sin(t), z + dz + h * .40]); C.append(c_in)
            F = [[0, 1 + N + i, 1 + N + (i + 1) % N] for i in range(N)] + [[1 + N + i, 1 + i, 1 + (i + 1) % N, 1 + N + (i + 1) % N] for i in range(N)]
            V.append([0, 0, z + dz + (.35 if lay == 0 else .12)]); C.append(g0 * .6 if lay == 0 else SN_D * .8); F += [[len(V) - 1, 1 + (i + 1) % N, 1 + i] for i in range(N)]
            m.add(np.array(V), F, np.array(C) * (1 + q.uniform(-.05, .05, len(C))[:, None]), .93)
    cap(m, [0, 0, .02], [2.6, 2.6], .30, seed); return m
def snowcliff(seed, W_=8., H=10., D=4.6, cols=4):
    m = cliff(seed, W_, H, D, cols); q = rs(seed)
    for i in range(3): x = -W_ * .36 + i * W_ * .36; z = H * q.uniform(.86, .97); icicles(m, [x - 1.0, -D * .60, z], [x + 1.0, -D * .60, z], 6, 2.2, seed * 7 + i, .17)
    for i in range(3): cap(m, [q.uniform(-W_ * .4, W_ * .4), -D * .50, H * (.25 + .22 * i)], [q.uniform(1.6, 2.6), 1.3], .30, seed + i)
    return m
def snowman(seed=1):
    m = M(); c = (SN_D, SN, SN_L); bk = hx("1c2238"); red = hx("e23028")
    blob(m, [0, 0, .85], 1.15, 3, (1, 1, .92), .02, 1.5, c, 1, 1); blob(m, [0, 0, 2.25], .84, 3, (1, 1, .95), .02, 1.5, c, 1, 2); blob(m, [0, 0, 3.35], .62, 3, (1, 1, .96), .02, 1.5, c, 1, 3)
    for sg in (-1, 1): blob(m, [sg * .21, -.54, 3.48], .085, 1, (1, .6, 1.25), 0, 1, (bk,) * 3); tube(m, [[sg * .72, 0, 2.4], [sg * 1.3, -.1, 2.75], [sg * 1.62, -.1, 3.15]], [.07, .055, .03], 5, (W_D, W_D, W)); tube(m, [[sg * 1.42, -.1, 2.92], [sg * 1.72, -.15, 2.95]], [.04, .02], 4, (W_D, W_D, W))
    tube(m, [[0, -.55, 3.28], [.03, -1.08, 3.20]], [.115, .012], 7, (hx("ff8a1e"),) * 3)
    for i, z in enumerate((1.85, 2.2, 2.55)): blob(m, [0, -.83 + abs(z - 2.25) * .16, z], .08, 1, (1, .6, 1), 0, 1, (bk,) * 3)
    for i in range(5): t = -.55 + i * .275; blob(m, [math.sin(t) * .5, -.58 * math.cos(t) + .02, 3.12 + .06 * abs(i - 2) ** 1.5], .04, 1, (1, 1, 1), 0, 1, (bk,) * 3)
    lathe(m, [(.56, -.10), (.66, 0), (.56, .12)], 14, [red * .7, red, red * 1.1], [0, 0, 2.90]); box(m, [.30, -.70, 2.45], [.26, .12, .85], red, roll=-.12, bev=.1)
    lathe(m, [(.78, 0), (.80, .06), (.46, .08), (.44, .62), (.01, .64)], 14, [bk, bk * 1.6, bk, bk * 1.4, bk * 1.8], [0, .05, 3.82]); lathe(m, [(.47, .10), (.47, .22)], 14, [red, red], [0, .05, 3.82]); cap(m, [0, .05, 4.46], [.8, .8], .12, 3); cap(m, [0, 0, .02], [3.2, 3.2], .28, 9); return m
def kicker(L=5., H=1.5, w=3.8):
    """منحدر قفز: لوح جليدي بسهم متعرج مضيء داخل إطار خشبي، كما في الصورة"""
    m = M(); a = math.atan2(H, L); f = lambda y: (y + L) / L * H
    def slab(x0, x1, y0, y1, dz, col): m.add([[x0, y0, f(y0) + dz], [x1, y0, f(y0) + dz], [x1, y1, f(y1) + dz], [x0, y1, f(y1) + dz]], [[0, 1, 2, 3]], np.array(col) if np.ndim(col) == 2 else col)
    slab(-w / 2, w / 2, -L, 0, .03, [hx("1f7fd8"), hx("1f7fd8"), hx("3fb4f4"), hx("3fb4f4")])
    for k in range(3):     # شارات متعرجة
        y = -L + .75 + k * 1.45; g = hx("c8fbff") * 1.3; P = [(-1.35, 0), (0, .75), (1.35, 0)]
        for (xa, ya), (xb, yb) in zip(P, P[1:]): m.add([[xa, y + ya, f(y + ya) + .05], [xb, y + yb, f(y + yb) + .05], [xb, y + yb + .5, f(y + yb + .5) + .05], [xa, y + ya + .5, f(y + ya + .5) + .05]], [[0, 1, 2, 3]], g)
    for sg in (-1, 1):
        x = sg * w / 2; box(m, [x, -L / 2, H / 2 + .02], [.30, math.hypot(L, H) + .1, .34], W_L, pitch=a, bev=.12); m.add([[x, -L, 0], [x, 0, 0], [x, 0, H]], [[0, 1, 2][::sg]], W * .8); m.add([[x - sg * .05, -L, 0], [x - sg * .05, 0, 0], [x - sg * .05, 0, H]], [[2, 1, 0][::sg]], W * .8); box(m, [x, -.05, H / 2], [.34, .34, H + .3], W, bev=.12); box(m, [x, -L * .5, H * .25], [.26, .26, H * .5], W, bev=.12); cap(m, [x, -L * .6, f(-L * .6) + .20], [.42, 1.3], .10, 3 + sg); cap(m, [x, -.05, H + .20], [.55, .55], .16, 5 + sg)
    m.add([[-w / 2, 0, 0], [w / 2, 0, 0], [w / 2, 0, H], [-w / 2, 0, H]], [[1, 0, 3, 2]], W * .55); box(m, [0, .02, H - .05], [w, .22, .26], W_L, bev=.12); return m
def snowball():
    m = M(); blob(m, [0, 0, 0], 1.0, 3, (1, 1, 1), .06, 2.2, (hx("b4d0f4"), SN, SN_L), 1, 4); c = np.array(m.c); v = np.array(m.v); q = np.array([K.noise.noise(K.Vector(p * 2.6)) for p in v]); c[:, :3] *= (1 - .22 * np.clip(q * 2.5, 0, 1))[:, None]; m.c = c.tolist(); return m
def flagpole(col):
    m = M(); tube(m, [[0, 0, -.3], [0, 0, 1.5], [0, 0, 3.0]], [.075, .07, .065], 7, (col * .8, col, col * 1.1), rough=0)
    for i in range(4):
        x0, x1 = i * .30, (i + 1) * .30; h0, h1 = .42 * (1 - i / 4.4), .42 * (1 - (i + 1) / 4.4); y0, y1 = .08 * math.sin(i * 1.2), .08 * math.sin((i + 1) * 1.2); q = [[x0, y0, 2.5 - h0], [x1, y1, 2.5 - h1], [x1, y1, 2.5 + h1], [x0, y0, 2.5 + h0]]; c = col if i % 2 == 0 else SN_L; m.add(q, [[0, 1, 2, 3]], c, .85); m.add(q, [[3, 2, 1, 0]], c, .85)
    blob(m, [0, 0, 3.05], .13, 1, (1, 1, 1), 0, 1, (hx("ffd23a"),) * 3); cap(m, [0, 0, .02], [.9, .9], .22, 2); return m
def iceblock():
    m = M(); q = rs(3); rock(m, [0, 0, .64], [1.32, 1.32, 1.28], 8, 3, .09, 0, 0, col=(ICE_D, ICE, ICE_L)); cap(m, [0, 0, 1.27], [1.5, 1.5], .20, 2); cap(m, [0, 0, .02], [1.8, 1.8], .16, 7)
    for a, b in (([-.35, -.68, .3], [.0, -.68, .85]), ([.0, -.68, .85], [.38, -.68, .62])): tube(m, [a, b], [.03, .02], 4, (SN_L,) * 3, rough=0)
    return m
def snowlog():
    m = K.logob(); m2 = M(); n = 0; q = rs(4)
    for i in range(6): cap(m, [-1.65 + i * .66, 0, .86], [q.uniform(.8, 1.1), .66], q.uniform(.14, .24), i)
    return m
def icebeam():
    """عارضة خشبية تتدلى منها إبر جليد: انزلق تحتها"""
    m = M(); K.R = rs(12)
    for sg in (-1, 1): post(m, [sg * 1.92, 0, -.2], 3.1, .20); cap(m, [sg * 1.92, 0, 2.95], [.6, .6], .18, 3 + sg)
    for z in (2.45,): tube(m, [[-2.05, 0, z], [0, 0, z - .04], [2.05, 0, z]], [.23, .22, .23], 8, (W_D, W, W_L), rough=.05)
    for i in range(4): cap(m, [-1.45 + i * .97, 0, 2.66], [1.1, .5], .15, i)
    icicles(m, [-1.8, 0, 2.32], [1.8, 0, 2.32], 15, 1.12, 5, .13); return m
def iceball():
    m = M(); rock(m, [0, 0, 0], [1.85, 1.85, 1.85], 5, 16, .08, 0, 0, col=(ICE_D, ICE, ICE_L)); cap(m, [0, 0, .78], [1.25, 1.25], .20, 2); lathe(m, [(.95, -.10), (.99, 0), (.95, .10)], 16, [hx("4a5570")] * 3); rope(m, [-.55, 0, .75], [-.10, 0, 5.2], 0, .07); rope(m, [.55, 0, .75], [.10, 0, 5.2], 0, .07); return m
def snowgantry(span=7.2, H=6.6):
    m = K.gantry(span, H)
    for i in range(8): cap(m, [-6.6 + i * 1.88, 0, H + .27], [2.0, .62], .18, i)
    icicles(m, [-6.5, 0, H - .25], [6.5, 0, H - .25], 22, .9, 3, .11); return m
def snowgate(span=6.8, H=6.2):
    m = K.gate(span, H, 1, True, False)
    for i in range(8): cap(m, [-6.8 + i * 1.94, 0, H + .42 + .28 * math.cos((-6.8 + i * 1.94) / span * 1.4) - .1], [2.1, .8], .24, i)
    for sg in (-1, 1): cap(m, [sg * (span + .75), .25, H * .72 - .35], [.95, .95], .22, 3)
    icicles(m, [-span, -.05, H - 2.2], [span, -.05, H - 2.2], 26, .7, 3, .10); return m
def snowfence(L=4.):
    m = K.fence(L); 
    for i in range(3): cap(m, [-L / 3 + i * L / 3, 0, .96], [1.35, .24], .10, i)
    cap(m, [-L / 2, 0, 1.17], [.46, .46], .16, 5); return m
def snowlamp():
    m = K.lamp(); cap(m, [1.12, 0, 3.42], [.72, .72], .15, 2); cap(m, [0, 0, 3.74], [.5, .5], .15, 3); cap(m, [.6, 0, 3.86], [.9, .3], .09, 4); return m
def snowbanner():
    m = M(); K.R = rs(3); red = hx("d5281f"); w = SN_L; post(m, [0, 0, -.3], 6.2, .14); tube(m, [[-.2, 0, 5.4], [2.0, 0, 5.4]], [.07, .07], 5, (W_D, W, W_L)); cap(m, [1.0, 0, 5.48], [1.9, .24], .10, 2); cap(m, [0, 0, 5.95], [.5, .5], .17, 3)
    V = [[.15, 0, 5.32], [1.85, 0, 5.32], [1.85, .06, 2.9], [1.0, .02, 2.2], [.15, .06, 2.9]]
    for y, f in ((-.02, [4, 3, 2, 1, 0]), (.02, [0, 1, 2, 3, 4])): m.add(np.array(V) + [0, y, 0], [f], red, .9)
    for sd in (-1, 1):         # ندفة ثلج مرسومة على الوجهين
        y = sd * .05 + .02
        for k in range(6):
            t = math.pi / 3 * k + math.pi / 6; d = np.array([math.cos(t), 0, math.sin(t)]); s = np.array([-math.sin(t), 0, math.cos(t)]); c = np.array([1.0, y, 4.15])
            for p, dr, L, wd in ((c, d, .66, .05), (c + d * .36, (d + s) * .7, .24, .04), (c + d * .36, (d - s) * .7, .24, .04)):
                n = np.array([-dr[2], 0, dr[0]]) / np.linalg.norm(dr) * wd; q = [p - n, p + n, p + dr * L + n, p + dr * L - n]; m.add(q, [[0, 1, 2, 3], [3, 2, 1, 0]], w, .9)
    return m
def pier(span=14., W_=13.4, drop=16.):
    """وحدة جسر حجري: دعامة وقوس مستدير تحت السطح (z=0 مستوى الطريق، الامتداد على Y)"""
    m = M(); q = rs(5); n = 12; r = span / 2 - 1.3
    for sg in (-1, 1): 
        for k in range(5): h = drop / 5; rock(m, [sg * 3.3, 0, -1.6 - r - h * (k + .5) + .8], [6.9, 2.9 + .12 * k, h * 1.04], 40 + k + sg * 7, 4, .05, .35 if k == 0 else .05, 0, col=ST)
    P = []
    for i in range(n + 1): t = math.pi * i / n; P.append((r * math.cos(t), -1.0 - r + r * math.sin(t) * 1.0))
    for i in range(n):       # باطن القوس وواجهتاه بحجارة القوس
        (y0, z0), (y1, z1) = P[i], P[i + 1]; y0 += span / 2; y1 += span / 2; c = ST[1] * q.uniform(.85, 1.1); m.add([[-W_ / 2, y0, z0], [W_ / 2, y0, z0], [W_ / 2, y1, z1], [-W_ / 2, y1, z1]], [[3, 2, 1, 0]], c * .7)
        for sg in (-1, 1):
            x = sg * W_ / 2; m.add([[x, y0, z0], [x, y1, z1], [x, y1, -.1], [x, y0, -.1]], [[0, 1, 2, 3][::sg * -1]], np.array([c * .8, c * .8, c, c])); t = (P[i][0] + P[i + 1][0]) / 2, (P[i][1] + P[i + 1][1]) / 2; a = math.atan2(t[1] + 1.0 + r, t[0]); box(m, [x + sg * .10, t[0] * 1.07 + span / 2, -1 - r + (t[1] + 1 + r) * 1.07], [.5, 1.05, 1.5], ST[2] * q.uniform(.85, 1.05), pitch=a - math.pi / 2, bev=.1)
    for sg in (-1, 1): x = sg * W_ / 2; m.add([[x, -1.4, -r - 1.2], [x, 1.4, -r - 1.2], [x, 1.4, -.1], [x, -1.4, -.1]], [[0, 1, 2, 3][::sg]], ST[1]); box(m, [x + sg * .12, span / 2, -.34], [.7, span * 1.01, .55], ST[2], bev=.08); icicles(m, [x + sg * .42, .3, -.55], [x + sg * .42, span - .3, -.55], 17, 1.7, 5 + sg, .15)
    return m
def parapet(L=4.):
    """سور حجري منخفض بثلج، على امتداد X"""
    m = M(); q = rs(7)
    for i in range(4): rock(m, [-L / 2 + L * (i + .5) / 4, 0, .26], [L / 4 * 1.03, .62, .74], 30 + i, 3, .07, 0, 0, col=ST)
    box(m, [0, 0, .66], [L * 1.01, .82, .18], ST[2], bev=.1); rock(m, [-L / 2, 0, .55], [.95, .95, 1.5], 9, 4, .07, 0, 0, col=ST); cap(m, [-L / 2, 0, 1.32], [1.15, 1.15], .28, 1)
    for i in range(3): cap(m, [-L * .27 + i * L * .29, 0, .74], [1.5, .9], .20, 4 + i)
    return m
def cabin(seed=1, a="b5402c"):
    """كوخ جبلي بسقف مثلج ونوافذ مضيئة"""
    m = M(); K.R = rs(seed); q = rs(seed); w, d, h = 5.2, 5.0, 2.9; lg = hx("ffcf6a")
    for i in range(7): z = .25 + i * .42; [tube(m, [[-w / 2 - .25, sg * d / 2, z], [w / 2 + .25, sg * d / 2, z]], [.23, .23], 6, (W_D, W, W_L), rough=.04) for sg in (-1, 1)]; [tube(m, [[sg * w / 2, -d / 2 - .25, z + .2], [sg * w / 2, d / 2 + .25, z + .2]], [.23, .23], 6, (W_D, W, W_L), rough=.04) for sg in (-1, 1)]
    box(m, [0, 0, 1.5], [w - .1, d - .1, 3.0], W_D, bev=0); H = 2.7
    for sg in (-1, 1): m.add([[-w / 2, sg * d / 2, h], [w / 2, sg * d / 2, h], [0, sg * d / 2, h + H * .92]], [[0, 1, 2][::-sg]], W); n = np.array([sg * H, 0, w / 2 + .5]); 
    for sg in (-1, 1):        # سقف: خشب ثم ثلج سميك
        A = [0, 0, h + H]; B = [sg * (w / 2 + .9), 0, h - .55]
        for t0, t1, y, c in ((0, .22, d / 2 + .75, hx(a)), (.22, .62, d / 2 + .60, SN)):
            nr = np.array([sg * (h + H - (h - .55)), 0, w / 2 + .9]); nr = nr / np.linalg.norm(nr); V = []
            for t in (t0, t1): V += [np.array(A) + nr * t + [0, -y, 0], np.array(B) + nr * t + [0, -y, 0], np.array(B) + nr * t + [0, y, 0], np.array(A) + nr * t + [0, y, 0]]
            F = [[4, 5, 6, 7], [3, 2, 1, 0], [0, 1, 5, 4], [2, 3, 7, 6], [1, 2, 6, 5]]; m.add(V, F if sg > 0 else [f[::-1] for f in F], np.array([c * .8] * 4 + [SN_L if t0 else c] * 4))
        icicles(m, [sg * (w / 2 + .95), -d / 2, h - .45], [sg * (w / 2 + .95), d / 2, h - .45], 9, .8, 3 + sg, .1)
    cap(m, [0, 0, h + H + .55], [1.5, d + 1.1], .30, 4)
    for x, y, s, r in ((-1.35, -d / 2 - .24, .95, 0), (1.35, -d / 2 - .24, .95, 0), (w / 2 + .24, 0, 1.1, 1), (-w / 2 - .24, 0, 1.1, 1)):
        dd = [s, .12, s] if not r else [.12, s, s]; box(m, [x, y, 1.75], [dd[0] + (.26 if not r else 0), dd[1] + (.26 if r else 0), s + .26], W_L, bev=.08); e = np.sign(y) * .07 if not r else 0; ex = np.sign(x) * .07 if r else 0; box(m, [x + ex, y + e, 1.75], dd, lg * 1.35, bev=0, grain=False); box(m, [x + ex * 1.7, y + e * 1.7, 1.75], [dd[0] if not r else .12, dd[1] if r else .12, .09], W_D, bev=0); box(m, [x + ex * 1.7, y + e * 1.7, 1.75], [.09 if not r else .12, .09 if r else .12, s], W_D, bev=0)
    box(m, [0, -d / 2 - .22, 1.15], [1.05, .16, 2.1], hx(a), bev=.08); box(m, [1.4, 1.1, h + H * .75], [.95, .95, 2.4], ST[1], bev=.1); cap(m, [1.4, 1.1, h + H * .75 + 1.2], [1.25, 1.25], .26, 6); cap(m, [0, 0, .02], [w + 3, d + 3], .35, 9); return m
def caveark(r=8.8, H=9.4):
    """مدخل الكهف: قوس حجري مستدير بحافة جليدية مضيئة وثلج وإبر جليد"""
    m = M(); q = rs(6); n = 17
    for ring, (dr, y, w, s) in enumerate(((0., 0., 2.2, 2.3), (1.9, .9, 2.6, 2.3))):
        for i in range(n):
            t = math.pi * (i + .5) / n; c = [(r + dr + .8) * math.cos(t), y, -.8 + (H + dr + .6) * math.sin(t)]; rock(m, c, [2.2 if ring else 1.9, s, 1.9], 70 + i + ring * 30, 4, .07, .75, -0., col=ST)
    N = 36; V = []; C = []
    for i in range(N + 1):
        t = math.pi * i / N
        for rr, y in ((r - .10, -1.0), (r - .45, -1.05), (r - .45, 1.0)): V.append([rr * math.cos(t), y, -.8 + rr / r * H * math.sin(t)]); C.append(ICE_L * 1.2)
    m.add(V, [[i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3] for i in range(N) for j in range(2)] + [[i * 3 + j + 3, i * 3 + j + 4, i * 3 + j + 1, i * 3 + j] for i in range(N) for j in range(2)], np.array(C))
    for i in range(13): t = math.pi * (.14 + .72 * i / 12); L = q.uniform(.9, 2.3); icicle(m, [(r - .5) * math.cos(t), -.5, -.8 + (H - .4) * math.sin(t)], L, .20)
    for i in range(9): t = math.pi * (.10 + .80 * i / 8); cap(m, [(r + 3.1) * math.cos(t), .4, -.8 + (H + 3.0) * math.sin(t)], [3.4, 3.2], .75, i)
    return m
def shard(seed=1):
    m = M(); q = rs(seed)
    for i in range(6):
        t = i * 1.05 + q.uniform(-.2, .2); L = q.uniform(1.6, 2.4) * (1.5 if i == 0 else .8); w = .30 * L * .55; tl = np.array([math.cos(t), math.sin(t), 0]) * (0 if i == 0 else q.uniform(.3, .55)); o = tl * 1.1; ax = np.array([tl[0], tl[1], 1.]); ax /= np.linalg.norm(ax); u = np.cross(ax, [1, .2, 0]); u /= np.linalg.norm(u); v = np.cross(ax, u); n = 5; V = [o + (u * math.cos(6.283 * k / n) + v * math.sin(6.283 * k / n)) * w * (1 if j else .8) + ax * L * (.62 * j) - [0, 0, .2] for j in (0, 1) for k in range(n)] + [o + ax * L]
        for k in range(n): c = mix(ICE_D, ICE_L, q.uniform(.1, 1)); k2 = (k + 1) % n; m.add([V[k], V[k2], V[n + k2], V[n + k]], [[0, 1, 2, 3]], np.array([c * .6, c * .6, c, c])); m.add([V[n + k], V[n + k2], V[2 * n]], [[0, 1, 2]], np.array([c, c, ICE_L]))
    cap(m, [0, 0, 0], [2.4, 2.4], .28, 3); return m
def ices(L=4., seed=1): m = M(); icicles(m, [-L / 2, 0, 0], [L / 2, 0, 0], 11, 1.9, seed, .17); [cap(m, [-L / 3 + i * L / 3, 0, .05], [L / 2.6, .7], .2, i) for i in range(3)]; return m
def board():
    """لوح تزلج: طوله على Y، ألوانه بيضاء كي تُصبغ لكل متسابق"""
    m = M(); L, w, n = 2.0, .27, 14; V = []; C = []
    for i in range(n + 1):
        u = i / n * 2 - 1; y = u * L / 2; ww = w * (1 - abs(u) ** 6 * .75) * (1 - .10 * (1 - u * u)); z = .16 * max(0, abs(u) - .72) / .28
        for x, dz in ((-ww, .05), (ww, .05), (ww, .0), (-ww, .0)): V.append([x, y, z + dz]); C.append([1, 1, 1] if (abs(u) > .5 or abs(u) < .14) and dz else [.62, .62, .62])
    F = []
    for i in range(n): a, b = i * 4, i * 4 + 4; F += [[a, a + 1, b + 1, b], [a + 2, a + 3, b + 3, b + 2], [a + 1, a + 2, b + 2, b + 1], [a + 3, a, b, b + 3]]
    F += [[0, 3, 2, 1], [n * 4, n * 4 + 1, n * 4 + 2, n * 4 + 3]]; m.add(V, F, np.array(C, float))
    for y in (-.42, .42): box(m, [0, y, .09], [.44, .20, .07], hx("2a3350"), bev=.1, grain=False)
    return m
def drift(seed=1):
    m = M(); q = rs(seed)
    for i in range(4): cap(m, [q.uniform(-1.2, 1.2), q.uniform(-1.0, 1.0), .0], [q.uniform(2.2, 3.4), q.uniform(1.8, 2.8)], q.uniform(.45, .85), seed * 5 + i)
    return m
def mountain(seed, W_=150., H=78., G=26):
    """قمة بعيدة: حقل ارتفاع بحواف متفرعة (ضجيج حافّي)، صخر على المنحدر الحاد وثلج على ما عداه"""
    m = M(); s = np.linspace(-1, 1, G); P = np.zeros((G, G, 3)); nz = lambda x, y, f, o: K.noise.noise(K.Vector((x * f + seed * 3.7, y * f + o, seed * 1.9)))
    for i, x in enumerate(s):
        for j, y in enumerate(s):
            wx, wy = x + .16 * nz(x, y, 2.1, 5), y + .16 * nz(x, y, 2.1, 9); r = math.hypot(wx, wy * 1.15); b = max(0, 1 - r) ** 1.25; rg = (1 - abs(nz(x, y, 2.6, 1)) * 2) * .55 + (1 - abs(nz(x, y, 5.6, 2)) * 2) * .28 + nz(x, y, 11, 3) * .16
            P[i, j] = [x * W_ * .62, y * W_ * .5, H * (b * (.80 + .42 * rg) + .05 * rg * min(1, b * 4)) - 8]
    V = P.reshape(-1, 3); F = []
    for i in range(G - 1):
        for j in range(G - 1):
            a, b, c, d = i * G + j, (i + 1) * G + j, (i + 1) * G + j + 1, i * G + j + 1
            if max(V[q][2] for q in (a, b, c, d)) > -5: F += [[a, b, c], [a, c, d]] if (i + j) % 2 else [[a, b, d], [b, c, d]]
    n = np.zeros_like(V)
    for f in F: q = np.cross(V[f[1]] - V[f[0]], V[f[2]] - V[f[0]]); n[f] += q
    n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9; li = np.clip(.5 + .75 * (n @ np.array([-.62, -.38, .45])), 0, 1)[:, None]; st = np.clip((.60 - n[:, 2]) * 6 + .35 * np.array([nz(*(p[:2] / 40), 3, 7) for p in V]), 0, 1)[:, None] * np.clip((V[:, 2:3] + 2) / 10, 0, 1)
    C = mix(mix(hx("7c9ddc"), SN_L, li), mix(hx("44598f"), hx("8fa6d8"), li), st); m.add(V, F, C); return m
def gondola():
    m = M(); c = hx("e8403a"); g = hx("ffcf6a"); dk = hx("2a3350"); box(m, [0, 0, -2.9], [2.0, 2.6, .5], c, bev=.2, grain=False); box(m, [0, 0, -1.45], [2.0, 2.6, .55], c, bev=.2, grain=False); box(m, [0, 0, -2.2], [1.8, 2.4, 1.1], g * 1.2, bev=.05, grain=False)
    for x in (-.94, .94):
        for y in (-1.2, 0, 1.2): box(m, [x, y, -2.2], [.12, .14, 1.1], c, bev=0, grain=False)
    cap(m, [0, 0, -1.18], [2.3, 2.9], .30, 2); tube(m, [[0, 0, -1.2], [0, 0, 0]], [.09, .09], 6, (dk,) * 3, rough=0); box(m, [0, 0, .02], [.3, .9, .22], dk, bev=.1, grain=False); return m
def tower(H=20.):
    m = M(); c = (hx("3a4668"), hx("5d6d98"), hx("8d9cc4"))
    for sx in (-1, 1): tube(m, [[sx * 1.5, 0, -4], [sx * .35, 0, H]], [.30, .20], 6, c, rough=0)
    for k in range(5): z = k * H / 5.5; w = 1.35 - 1.05 * z / H; box(m, [0, 0, z], [w * 2.1, .16, .2], c[1], bev=0)
    box(m, [0, 0, H], [4.6, .5, .5], c[1], bev=.1); cap(m, [0, 0, H + .28], [4.6, .8], .25, 1); cap(m, [0, 0, 0], [5, 3.4], .5, 4); return m
def snowsign(sg):
    m = K.arrow(sg); [cap(m, [-.95 + i * .95, .02, 2.5], [1.15, .34], .13, i) for i in range(3)]; return m
KIT = {"s_fir_a": lambda: (fir(1), 50), "s_fir_b": lambda: (fir(2, 12.5, 6, 3.7), 50), "s_fir_c": lambda: (fir(5, 6., 4, 2.2), 50),
  "s_cliff_a": lambda: (snowcliff(1), 34), "s_cliff_b": lambda: (snowcliff(2, 8, 13., 4.8, 4), 34), "s_cliff_c": lambda: (snowcliff(3, 8, 7., 4.4, 3), 34),
  "s_rock_a": lambda: (boulder(1, (2.6, 2.2, 1.9), .9), 34), "s_rock_b": lambda: (boulder(2, (3.4, 2.8, 2.6), .9), 34), "s_rock_c": lambda: (boulder(3, (1.6, 1.4, 1.1), .95, 3), 34),
  "s_snowman": lambda: (snowman(), 60), "s_kicker": lambda: (kicker(), 30), "s_ball": lambda: (snowball(), 60), "s_flag_r": lambda: (flagpole(hx("ff3b30")), 50), "s_flag_b": lambda: (flagpole(hx("2f8bff")), 50), "s_ice": lambda: (iceblock(), 34),
  "s_log": lambda: (snowlog(), 45), "s_beam": lambda: (icebeam(), 45), "s_iceball": lambda: (iceball(), 34), "s_gantry": lambda: (snowgantry(), 45), "s_gate": lambda: (snowgate(), 45), "s_fence": lambda: (snowfence(), 45), "s_lamp": lambda: (snowlamp(), 40), "s_banner": lambda: (snowbanner(), 40),
  "s_pier": lambda: (pier(), 34), "s_parapet": lambda: (parapet(), 34), "s_cabin_a": lambda: (cabin(1), 34), "s_cabin_b": lambda: (cabin(2, "2f6fb8"), 34), "s_ark": lambda: (caveark(), 34), "s_shard": lambda: (shard(), 20), "s_ices": lambda: (ices(), 40), "s_board": lambda: (board(), 40), "s_drift": lambda: (drift(), 70),
  "s_mount_a": lambda: (mountain(3), 60), "s_mount_b": lambda: (mountain(8, 190., 96.), 60), "s_gondola": lambda: (gondola(), 34), "s_tower": lambda: (tower(), 34), "s_arrow_r": lambda: (snowsign(1), 30), "s_arrow_l": lambda: (snowsign(-1), 30)}
if __name__ == "__main__":
    os.makedirs(K.OUT, exist_ok=True)
    for n in sys.argv[1:] or list(KIT) + [q + "_lo" for q in KIT if q.startswith("s_fir")]:
        K.LO = n.endswith("_lo"); m, an = KIT[n[:-3] if K.LO else n](); K.export(n, m, an, 2.6, 0 if n.startswith(("s_board", "s_mount", "s_drift", "s_ball")) else .45)
