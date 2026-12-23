"""عناصر حلبة «البركان» المجسمة (منمذجة هنا، مستوحاة من صورتها في شاشة المسارات). اللون البرتقالي الساطع = مضيء في الشيدر.
التشغيل: python3 volc_kit.py [اسم...]"""
import sys, os, math, numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../valley"))
import valley_kit as K
from valley_kit import M, hx, mix, box, tube, blob, rock, lathe, post, rope, boulder, cliff
K.OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/volcano")
RK = (hx("3a2a48"), hx("6a4a6c"), hx("9a7088")); K.ROCK_D, K.ROCK, K.ROCK_L = RK
K.MOSS_D, K.MOSS, K.MOSS_L = hx("6a4468"), hx("94607c"), hx("c08a90")
HOT, HOT_L, HOT_D = hx("ff9a2a") * 1.15, hx("ffd860") * 1.25, hx("ff5a18")
ST = (hx("4a3450"), hx("7d5868"), hx("b0838a")); WD = (hx("3f2620"), hx("6e4230"), hx("a06a44")); IR = (hx("2c2a34"), hx("4c4a58"), hx("7a7888")); rs = np.random.default_rng
def crack(m, a, b, w=.07, seg=5, seed=0, off=(0, -.03, 0)):
    """شق متوهج متعرج"""
    q = rs(seed); a, b = np.array(a, float), np.array(b, float); d = b - a; L = np.linalg.norm(d); s = np.cross(d / L, [0, 1, 0]); P = [mix(a, b, i / seg) + s * q.uniform(-.12, .12) * L * (0 < i < seg) + np.array(off) for i in range(seg + 1)]
    for i in range(seg):
        w0, w1 = w * math.sin(math.pi * (i + .15) / (seg + .3)), w * math.sin(math.pi * (i + 1.15) / (seg + .3)); V = [P[i] - s * w0, P[i] + s * w0, P[i + 1] + s * w1, P[i + 1] - s * w1]; m.add(V, [[0, 1, 2, 3], [3, 2, 1, 0]], np.array([HOT, HOT, HOT_L, HOT_L]))
def flame(m, c, s=1.):
    for i, (r, h, col) in enumerate(((.42, 1.35, HOT_D * 1.1), (.30, 1.05, HOT), (.17, .70, HOT_L))):
        n = 7; V = []; C = []
        for z, k in ((0, .7), (.28, 1.), (.6, .62), (1., 0.02)):
            for j in range(n): t = 6.283 * j / n + z * 1.2; q = r * s * k * (1 + .18 * math.sin(j * 2.6 + i)); V.append(np.array(c) + [q * math.cos(t) + .10 * s * z * math.sin(i), q * math.sin(t), h * s * z]); C.append(mix(col, HOT_L, .35 * (1 - z)))
        m.add(V, [[a * n + j, a * n + (j + 1) % n, (a + 1) * n + (j + 1) % n, (a + 1) * n + j] for a in range(3) for j in range(n)], np.array(C), .75)
def vcliff(seed, W=8., H=10., D=4.6, cols=4, n=5):
    m = cliff(seed, W, H, D, cols, False); q = rs(seed + 5)
    for i in range(cols): x = -W / 2 + W / cols * (i + .5); rock(m, [x, .1, H * .96], [W / cols * 1.3, D * 1.05, .8], seed * 9 + i, 5, .08, .7)
    for i in range(n): x, z = q.uniform(-W * .42, W * .42), H * q.uniform(.12, .75); crack(m, [x, -D * .56, z], [x + q.uniform(-.7, .7), -D * .54, z + q.uniform(1.2, 2.6)], q.uniform(.05, .11), 6, seed * 7 + i)
    return m
def magma_ball(r=1.0, seed=3):
    m = M(); rock(m, [0, 0, 0], [2.1, 2.1, 2.1], seed, 20, .07, 0, 0, col=(hx("2e2230"), hx("54404e"), hx("806470"))); v = np.array(m.v); v = v / np.linalg.norm(v, axis=1)[:, None] * (.35 * np.linalg.norm(v, axis=1) + .65)[:, None] * r; m.v = v.tolist(); q = rs(seed)
    for i in range(14):
        a = q.normal(size=3); a /= np.linalg.norm(a); b = a + q.normal(size=3) * .55; b /= np.linalg.norm(b); P = [a, (a + b) / np.linalg.norm(a + b), b]
        for p0, p1 in zip(P, P[1:]): t = np.cross(p0, p1); t /= np.linalg.norm(t) + 1e-9; w = .055; m.add([p0 * 1.045 * r - t * w, p0 * 1.045 * r + t * w, p1 * 1.045 * r + t * w, p1 * 1.045 * r - t * w], [[0, 1, 2, 3], [3, 2, 1, 0]], np.array([HOT, HOT, HOT_L, HOT_L]))
    return m
def torch(H=2.6):
    m = M(); q = rs(2)
    for i in range(3): rock(m, [0, 0, .3 + i * H / 3], [1.05 - .12 * i, 1.05 - .12 * i, H / 3 * 1.05], 20 + i, 4, .07, 0, 0, col=ST)
    lathe(m, [(.30, 0), (.62, .28), (.74, .50), (.66, .52), (.40, .34)], 10, [IR[0], IR[1], IR[2], IR[1], HOT_D], [0, 0, H - .05]); flame(m, [0, 0, H + .28], 1.05); return m
def banner():
    m = M(); K.R = rs(3); red = hx("d5281f"); post(m, [0, 0, -.3], 6.2, .14, WD); tube(m, [[-.2, 0, 5.4], [2.0, 0, 5.4]], [.07, .07], 5, WD); V = [[.15, 0, 5.32], [1.85, 0, 5.32], [1.85, .06, 2.9], [1.0, .02, 2.2], [.15, .06, 2.9]]; go = hx("ffc93a")
    for y, f in ((-.02, [4, 3, 2, 1, 0]), (.02, [0, 1, 2, 3, 4])): m.add(np.array(V) + [0, y, 0], [f], red, .9)
    for sd in (-1, 1):
        y = sd * .05 + .02; O = [(0, -.55), (.42, -.30), (.46, .10), (.22, .42), (.26, .02), (.05, .85), (-.20, .35), (-.40, .55), (-.46, .0), (-.38, -.32)]; m.add([[1.0, y, 4.0]] + [[1.0 + a, y, 4.0 + b] for a, b in O], [[0, 1 + i, 1 + (i + 1) % 10][::-sd] for i in range(10)], go, .9)
        I = [(0, -.42), (.20, -.25), (.16, .02), (.0, .30), (-.18, .02), (-.2, -.25)]; m.add([[1.0, y * 1.5, 3.95]] + [[1.0 + a, y * 1.5, 3.95 + b] for a, b in I], [[0, 1 + i, 1 + (i + 1) % 6][::-sd] for i in range(6)], red, .9)
    return m
def arch(r=8.8, H=9.4):
    """بوابة نفق بحجارة مقوسة مزدوجة ووهج داخلي، كما في الصورة"""
    m = M(); n = 17
    for ring, (dr, y, s) in enumerate(((0., 0., 2.4), (2.0, .8, 2.4), (4.1, 1.7, 2.4))):
        for i in range(n): t = math.pi * (i + .5) / n; rock(m, [(r + dr + .8) * math.cos(t), y, -.8 + (H + dr + .6) * math.sin(t)], [2.1 + .3 * ring, s, 1.95 + .2 * ring], 70 + i + ring * 30, 4, .07, .3, 0, col=ST)
    N = 36; V = []; C = []
    for i in range(N + 1):
        t = math.pi * i / N
        for rr, y in ((r - .05, -1.12), (r - .32, -1.16), (r - .32, 1.0)): V.append([rr * math.cos(t), y, -.8 + rr / r * H * math.sin(t)]); C.append(HOT)
    m.add(V, [[i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3] for i in range(N) for j in range(2)] + [[i * 3 + j + 3, i * 3 + j + 4, i * 3 + j + 1, i * 3 + j] for i in range(N) for j in range(2)], np.array(C)); return m
def pier(span=14., W_=13.4, drop=16.):
    m = M(); q = rs(5); n = 12; r = span / 2 - 1.3
    for sg in (-1, 1):
        for k in range(5): h = drop / 5; rock(m, [sg * 3.3, 0, -1.6 - r - h * (k + .5) + .8], [6.9, 2.9 + .12 * k, h * 1.04], 40 + k + sg * 7, 4, .05, 0, 0, col=ST)
    P = [(r * math.cos(math.pi * i / n) + span / 2, -1.0 - r + r * math.sin(math.pi * i / n)) for i in range(n + 1)]
    for i in range(n):
        (y0, z0), (y1, z1) = P[i], P[i + 1]; c = ST[1] * q.uniform(.85, 1.1); m.add([[-W_ / 2, y0, z0], [W_ / 2, y0, z0], [W_ / 2, y1, z1], [-W_ / 2, y1, z1]], [[3, 2, 1, 0]], mix(c, HOT_D, .25) * .8)
        for sg in (-1, 1):
            x = sg * W_ / 2; m.add([[x, y0, z0], [x, y1, z1], [x, y1, -.1], [x, y0, -.1]], [[0, 1, 2, 3], [3, 2, 1, 0]], np.array([c * .8, c * .8, c, c])); ty, tz = (y0 + y1) / 2 - span / 2, (z0 + z1) / 2; a = math.atan2(tz + 1.0 + r, ty); box(m, [x + sg * .10, ty * 1.07 + span / 2, -1 - r + (tz + 1 + r) * 1.07], [.5, 1.50, 1.25], ST[2] * q.uniform(.8, 1.), pitch=a - math.pi / 2, bev=.1)
    for sg in (-1, 1): x = sg * W_ / 2; m.add([[x, -1.4, -r - 1.2], [x, 1.4, -r - 1.2], [x, 1.4, -.1], [x, -1.4, -.1]], [[0, 1, 2, 3], [3, 2, 1, 0]], ST[1]); box(m, [x + sg * .12, span / 2, -.34], [.7, span * 1.01, .55], ST[2], bev=.08)
    return m
def railing(L=4.):
    """سور خشبي داكن بأعمدة سميكة وعارضتين، كما في الجسر بالصورة"""
    m = M(); K.R = rs(6); post(m, [-L / 2, 0, -.4], 1.75, .22, WD); box(m, [-L / 2, 0, 1.36], [.56, .56, .20], WD[1], bev=.12)
    for z in (.55, 1.02): tube(m, [[-L / 2 - .1, 0, z], [0, 0, z + K.R.uniform(-.04, .04)], [L / 2 + .1, 0, z]], [.11, .10, .11], 6, WD, rough=.06)
    return m
def railtrack(L=4.):
    """قطعة سكة منجم بطول 4 م على Y"""
    m = M(); q = rs(4)
    for i in range(4): box(m, [q.uniform(-.05, .05), -L / 2 + L * (i + .5) / 4, .06], [2.15, .36, .16], np.array(WD[1]) * q.uniform(.8, 1.15), yaw=q.uniform(-.05, .05), bev=.1)
    for sg in (-1, 1): box(m, [sg * .72, 0, .20], [.12, L * 1.004, .16], IR[1], bev=0); box(m, [sg * .72, 0, .285], [.20, L * 1.004, .05], IR[2] * 1.35, bev=0)
    return m
def cart():
    """عربة منجم: صندوق حديدي منفرج بحواف نحاسية وعجلات"""
    m = M(); c, l, g = hx("7a3f38"), hx("a85a46"), hx("e0a83a"); z0, z1 = .42, 1.12; B = lambda w, d, z: [[-w, -d, z], [w, -d, z], [w, d, z], [-w, d, z]]
    lo, hi, li = B(.60, .78, z0), B(.86, 1.05, z1), B(.76, .95, z1); fl = B(.52, .70, z0 + .10); V = lo + hi + li + fl
    m.add(V, [[3, 2, 1, 0]] + [[i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i] for i in range(4)] + [[4 + i, 4 + (i + 1) % 4, 8 + (i + 1) % 4, 8 + i] for i in range(4)] + [[8 + i, 8 + (i + 1) % 4, 12 + (i + 1) % 4, 12 + i] for i in range(4)] + [[12, 13, 14, 15]], np.array([c * .7] * 4 + [l] * 4 + [g] * 4 + [c * .4] * 4))
    for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)): tube(m, [hi[a], hi[b]], [.065, .065], 6, (g * .8, g, g * 1.2), rough=0); tube(m, [lo[a], hi[a]], [.055, .055], 5, (g * .8, g, g * 1.2), rough=0)
    for y in (-.46, .46):
        tube(m, [[-.78, y, .26], [.78, y, .26]], [.06, .06], 6, IR, rough=0)
        for sg in (-1, 1): v0 = len(m.v); lathe(m, [(.01, -.07), (.27, -.07), (.30, 0), (.27, .07), (.01, .07)], 12, [IR[1], IR[2], IR[2], IR[1], g]); a = np.array(m.v[v0:]); m.v[v0:] = np.stack([a[:, 2] + sg * .74, a[:, 0] + y, a[:, 1] + .27], 1).tolist()
    box(m, [0, 0, .36], [.9, 1.5, .12], IR[0], bev=.05); lathe(m, [(.10, 0), (.16, .05), (.16, .2), (.08, .26)], 8, [IR[1], HOT, HOT_L, IR[1]], [0, -1.10, .82]); return m
def beam():
    """عارضة منجم منخفضة بفوانيس: انزلق تحتها"""
    m = M(); K.R = rs(12)
    for sg in (-1, 1): post(m, [sg * 1.92, 0, -.2], 3.2, .22, WD)
    for z, r in ((2.6, .26), (1.62, .20)): tube(m, [[-2.1, 0, z], [0, 0, z - .05], [2.1, 0, z]], [r, r * .95, r], 8, WD, rough=.06)
    for i in range(5): x = -1.55 + i * .78; tube(m, [[x, 0, 2.5], [x + .5 * (-1) ** i, 0, 1.7]], [.07, .07], 5, WD)
    for x in (-1.2, 1.2): lathe(m, [(.05, 0), (.16, .05), (.17, .26), (.05, .36)], 7, [IR[1], HOT, HOT_L, IR[1]], [x, -.28, 1.12]); tube(m, [[x, -.28, 1.45], [x, -.1, 1.65]], [.03, .03], 4, IR)
    return m
def trestle(H=12.):
    """حامل خشبي لسكة معلقة، سطحه عند z=0"""
    m = M(); K.R = rs(7)
    for x, dx in ((-5.4, -1.6), (-1.8, -.5), (1.8, .5), (5.4, 1.6)): tube(m, [[x + dx, 0, -H], [x, 0, -.3]], [.30, .26], 7, WD, rough=.05)
    for z in (-.45, -H * .36, -H * .70): w = 6.4 + 1.6 * -z / H; tube(m, [[-w, 0, z], [w, 0, z]], [.24, .24], 7, WD, rough=.05)
    for sg in (-1, 1): tube(m, [[sg * 6.0, .1, -H * .36], [sg * -5.8, .1, -.6]], [.15, .15], 5, WD); tube(m, [[sg * 6.8, -.1, -H * .72], [sg * -6.2, -.1, -H * .36]], [.15, .15], 5, WD)
    return m
def clog():
    m = K.logob(); c = np.array(m.c); c[:, :3] = c[:, :3].mean(1, keepdims=True) * np.array([[.62, .48, .50]]); m.c = c.tolist(); q = rs(3)
    for i in range(6): x = -1.6 + i * .64; crack(m, [x, -.44, .30], [x + q.uniform(-.2, .4), -.40, .68], .05, 4, i)
    return m
def gantry(span=7.2, H=6.6):
    m = M(); K.R = rs(2)
    for sg in (-1, 1):
        for i in range(4): rock(m, [sg * span, 0, .7 + i * 1.65], [1.5 - .1 * i, 1.5 - .1 * i, 1.72], 50 + i + sg, 4, .06, .2, 0, col=ST)
        lathe(m, [(.4, 0), (.72, .3), (.8, .5), (.4, .4)], 9, [IR[0], IR[1], IR[2], HOT_D], [sg * span, 0, H + .4]); flame(m, [sg * span, 0, H + .7], .9)
    tube(m, [[x, 0, H] for x in np.linspace(-span - .3, span + .3, 5)], [.34] * 5, 8, IR, rough=.02); return m
def ironball():
    m = magma_ball(.95, 6); 
    for x, y in ((-.5, .1), (.5, .1)): rope(m, [x, 0, .7], [x * .2, 0, 5.2], 0, .08, col=IR)
    return m
def gate(span=6.8, H=6.4):
    m = M(); q = rs(1)
    for sg in (-1, 1):
        for i in range(5): rock(m, [sg * (span + .5), 0, .5 + i * 1.32], [2.2 - .12 * i, 2.0 - .1 * i, 1.38], 90 + i + sg * 3, 4, .06, .2, 0, col=ST)
        lathe(m, [(.5, 0), (.95, .35), (1.05, .6), (.55, .5)], 10, [IR[0], IR[1], IR[2], HOT_D], [sg * (span + .5), 0, H + .55]); flame(m, [sg * (span + .5), 0, H + .95], 1.5)
        for z in (2.0, 4.2): crack(m, [sg * (span + .3), -1.02, z], [sg * (span + .7), -.98, z + 1.2], .09, 5, int(z) + sg)
    for i in range(7): x = -span + .2 + i * (2 * span - .4) / 6; rock(m, [x, 0, H + .1 + .5 * math.cos(x / span * 1.5)], [2.35, 1.7, 1.15], 120 + i, 4, .07, .3, 0, col=ST)
    nx, nz, x0, h = 18, 3, span - .7, .46
    for i in range(nx):
        for j in range(nz):
            a, b = mix(-x0, x0, i / nx), mix(-x0, x0, (i + 1) / nx); z = H - .55 - j * h; c = hx("f7f5ee") if (i + j) % 2 else hx("23252c")
            for y, f in ((-.10, [0, 1, 2, 3]), (.10, [3, 2, 1, 0])): m.add([[a, y, z - h], [b, y, z - h], [b, y, z], [a, y, z]], [f], c)
    return m
def ribs(r=9.2, H=9.5):
    """قوس من ضلوع كائن متحجر عملاق فوق الطريق"""
    m = M(); K.R = rs(4); b = (hx("a88f78"), hx("dcc6a4"), hx("f6ead0"))
    for sg in (-1, 1): tube(m, [[sg * r, 0, -1.0], [sg * (r + .8), .1, H * .35], [sg * r * .82, .2, H * .72], [sg * r * .38, .2, H * .98], [sg * .3, .2, H * 1.02]], [.72, .66, .55, .42, .30], 8, b, rough=.05)
    blob(m, [0, .2, H * 1.03], 1.0, 2, (1.1, 1.0, .8), .08, 1.4, b); return m
def deadtree(seed=1):
    m = M(); K.R = rs(seed); q = rs(seed); c = (hx("241a24"), hx("453240"), hx("6c5262")); H = 6.5; tube(m, [[0, 0, -.3], [.2, 0, 1.6], [-.15, .1, 3.4], [.25, .1, 5.0]], [.55, .40, .28, .16], 7, c)
    for i in range(7): t = q.uniform(0, 6.28); z = 2.4 + i * .42; L = q.uniform(1.2, 2.4); tube(m, [[.0, 0, z], [L * .5 * math.cos(t), L * .5 * math.sin(t), z + .7], [L * math.cos(t + .3), L * math.sin(t + .3), z + 1.7]], [.15, .10, .03], 5, c, cap=False)
    crack(m, [.05, -.42, .5], [.1, -.32, 2.0], .06, 5, 3); return m
def spikes(seed=1):
    m = M(); q = rs(seed)
    for i in range(6): x, y = q.uniform(-1.6, 1.6), q.uniform(-1., 1.); h = q.uniform(1.4, 3.6); rock(m, [x, y, h * .42], [.9 + .2 * h, .8 + .2 * h, h], seed * 5 + i, 9, .05, .2, q.uniform(0, 6)); 
    v = np.array(m.v); k = np.clip(1.15 - v[:, 2] / 3.6, .25, 1)[:, None]; m.v = np.c_[v[:, :2] * k, v[:, 2:]].tolist(); return m
def volcano(R0=120., H=118., G=44):
    """البركان الكبير: مخروط بأخاديد وفوهة وأنهار حمم متفرعة"""
    n = 56; Z = np.linspace(0, 1, 17); V = []; C = []; q = rs(4); nz = lambda a, z, f, o: K.noise.noise(K.Vector((math.cos(a) * f + o, math.sin(a) * f, z * f * .8 + o)))
    riv = [(.35, .05), (1.25, .045), (2.0, .06), (2.75, .04), (3.6, .05), (4.5, .06), (5.5, .045)]
    for z in Z:
        for k in range(n):
            a = 6.2832 * k / n; r = R0 * (.17 + .83 * (1 - z) ** 1.55); g = nz(a, z, 3.2, 1) * .13 + nz(a, z, 7., 5) * .06; r *= 1 + g * (1 - z * .5); V.append([r * math.cos(a), r * math.sin(a), z * H * (1 + .05 * nz(a, 0, 2, 9) * z) - 8]); li = .5 + .5 * math.cos(a + 2.2); c = mix(hx("2e2038"), hx("7c5468"), np.clip(li + g * 2.5, 0, 1)) * (.8 + .3 * z); heat = 0
            for a0, w in riv: aa = a0 + .22 * math.sin(z * 7 + a0 * 5) * (1 - z); d = abs((a - aa + math.pi) % 6.2832 - math.pi); heat = max(heat, 1 - d / (w + .05 * z))
            C.append(mix(c, HOT_L if heat > .55 else HOT, 1.) if heat > .15 and z > .10 else mix(c, HOT_D, .35 * max(0, heat + .5)) if heat > -.5 else c)
    F = [[i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k] for i in range(len(Z) - 1) for k in range(n)]; V.append([0, 0, H * .93 - 8]); C.append(HOT_L); F += [[len(V) - 1, (len(Z) - 1) * n + k, (len(Z) - 1) * n + (k + 1) % n] for k in range(n)]
    m = M(); m.add(V, F, np.array(C)); return m
def tie():
    """عارضة سكة واحدة"""
    m = M(); box(m, [0, 0, .06], [2.15, .36, .16], WD[1], bev=.1); return m
def lamp():
    """فانوس يتدلى من عارضة السقف (نقطة التعليق z=0)"""
    m = M(); K.R = rs(9); tube(m, [[0, 0, 0], [.03, 0, -.5], [0, 0, -.95]], [.035] * 3, 5, IR, rough=0)
    lathe(m, [(.02, .42), (.30, .24), (.34, .16), (.22, .14), (.25, -.02), (.27, -.26), (.20, -.34), (.30, -.38), (.28, -.48), (.02, -.52)], 9, [IR[1], IR[2], IR[2], IR[1], HOT_L, HOT, HOT_L, IR[1], IR[2], IR[0]], [0, 0, -1.3]); return m
def ore(seed=1):
    """كومة خام: حجارة داكنة وبينها قطع ذهب"""
    m = M(); q = rs(seed); go = (hx("b06a10"), hx("e8a020"), hx("ffcf50"))
    for i in range(9): a = q.uniform(0, 6.28); r = q.uniform(0, 1.15); h = 1.0 - r * .62; w = q.uniform(.55, .95); rock(m, [r * math.cos(a), r * math.sin(a), h * .55], [w, w, w * .85], seed * 11 + i, 5, .08, .2, q.uniform(0, 6), col=ST)
    for i in range(8): a = q.uniform(0, 6.28); r = q.uniform(.1, 1.25); h = 1.18 - r * .66; w = q.uniform(.22, .40); rock(m, [r * math.cos(a), r * math.sin(a), h], [w, w, w * .8], seed * 17 + i, 3, .08, 0, q.uniform(0, 6), col=go)
    return m
def stal(seed=1):
    """هوابط صخرية تتدلى من السقف (z=0)"""
    m = M(); q = rs(seed)
    for i in range(5): x, y, h = q.uniform(-1.3, 1.3), q.uniform(-.8, .8), q.uniform(.8, 2.4); w = .30 + .18 * h; lathe(m, [(w * 1.5, .5), (w, 0), (w * .62, -h * .38), (w * .30, -h * .75), (.02, -h)], 7, [ST[0], ST[1], ST[1], ST[2], ST[2]], [x, y, 0])
    return m
def vein(seed=1):
    """عرق ذهب في الجدار: صخور ناتئة تتخللها كتل ذهبية (الوجه نحو -y)"""
    m = M(); q = rs(seed); go = (hx("b06a10"), hx("e8a020"), hx("ffcf50"))
    for i in range(6): rock(m, [q.uniform(-1.7, 1.7), .25, .4 + i * .75], [q.uniform(1.3, 2.2), .9, q.uniform(.8, 1.2)], seed * 13 + i, 5, .08, .3, 0, col=ST)
    for i in range(11): k = i / 10; w = q.uniform(.24, .52); rock(m, [-1.3 + 2.6 * k + q.uniform(-.25, .25), -.24, .6 + 3.6 * k + q.uniform(-.3, .3)], [w * 1.3, .42, w], seed * 19 + i, 3, .10, 0, 0, col=go)
    return m
def sign(sg): m = K.arrow(sg); return m
KIT = {"v_cliff_a": lambda: (vcliff(1), 34), "v_cliff_b": lambda: (vcliff(2, 8, 13., 4.8, 4, 7), 34), "v_cliff_c": lambda: (vcliff(3, 8, 7., 4.4, 3, 3), 34), "v_rock_a": lambda: (boulder(1, (2.6, 2.2, 1.9), .4), 34), "v_rock_b": lambda: (boulder(2, (3.4, 2.8, 2.6), .4), 34), "v_rock_c": lambda: (boulder(3, (1.6, 1.4, 1.1), .4, 3), 34),
  "v_ball": lambda: (magma_ball(), 34), "v_torch": lambda: (torch(), 40), "v_banner": lambda: (banner(), 40), "v_arch": lambda: (arch(), 34), "v_pier": lambda: (pier(), 34), "v_railing": lambda: (railing(), 45), "v_cart": lambda: (cart(), 35), "v_beam": lambda: (beam(), 45), "v_trestle": lambda: (trestle(), 45),
  "v_log": lambda: (clog(), 45), "v_gantry": lambda: (gantry(), 40), "v_iron": lambda: (ironball(), 34), "v_gate": lambda: (gate(), 34), "v_ribs": lambda: (ribs(), 50), "v_tree": lambda: (deadtree(), 45), "v_spikes": lambda: (spikes(), 30), "v_volcano": lambda: (volcano(), 60), "v_tie": lambda: (tie(), 30), "v_lamp": lambda: (lamp(), 40), "v_ore": lambda: (ore(), 30), "v_stal": lambda: (stal(), 40), "v_vein": lambda: (vein(), 30)}
if __name__ == "__main__":
    os.makedirs(K.OUT, exist_ok=True)
    for n in sys.argv[1:] or list(KIT): m, an = KIT[n](); K.export(n, m, an, 2.6, 0 if n in ("v_volcano",) else .45)
