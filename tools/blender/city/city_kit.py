"""عناصر حلبة «المدينة» المجسمة (منمذجة هنا، مستوحاة من صورتها في شاشة المسارات). ألفا اللون: 1 صلب، 0 نيون مضيء، 0.5 جدار نوافذ (يرسمها الشيدر).
التشغيل: python3 city_kit.py [اسم...]"""
import sys, os, math, numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../valley"))
import valley_kit as K
from valley_kit import M, hx, mix, box, tube, lathe
K.OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/city"); rs = np.random.default_rng
CY, MG, YE, PU, OR, GR = hx("25d9ff"), hx("ff3fc4"), hx("ffc93a"), hx("8a5cff"), hx("ff8a3a"), hx("4dffa0")
W0, W1, W2 = hx("20264e"), hx("2b3468"), hx("3d3578"); ME, ML, MD = hx("4a5488"), hx("8f9cd0"), hx("262a4c"); BK = hx("14162e")
def bx(m, c, s, col, a=1., yaw=0., bev=0., pitch=0., roll=0.):
    n = len(m.v); box(m, c, s, col, yaw=yaw, pitch=pitch, roll=roll, bev=bev, grain=False)
    for q in m.c[n:]: q[3] = a
    return m
def neon(m, P, r, col, n=5): tube(m, P, [r] * len(P), n, (col,) * 3, a=0., rough=0); return m
def frame_neon(m, x, y, z, w, d, r, col):
    P = [[x - w / 2, y - d / 2, z], [x + w / 2, y - d / 2, z], [x + w / 2, y + d / 2, z], [x - w / 2, y + d / 2, z]]
    for a, b in zip(P, P[1:] + P[:1]): neon(m, [a, b], r, col, 4)
def tower(seed, tiers, col, neon_c, spire=8, corner=True):
    """برج متدرج: جدران نوافذ، حواف نيون عند كل درجة، وسارية"""
    m = M(); z = 0
    for i, (w, d, h) in enumerate(tiers):
        bx(m, [0, 0, z + h / 2], [w, d, h], col, .5); bx(m, [0, 0, z + h + .25], [w + .5, d + .5, .5], MD); frame_neon(m, 0, 0, z + h + .25, w + .7, d + .7, .16, neon_c)
        if corner:
            for sx, sy in ((-1, -1), (1, 1)): neon(m, [[sx * (w / 2 + .05), sy * (d / 2 + .05), z + h * .12], [sx * (w / 2 + .05), sy * (d / 2 + .05), z + h]], .13, neon_c, 4)
        z += h + .5
    if spire: tube(m, [[0, 0, z], [0, 0, z + spire]], [.35, .06], 5, (MD, ME, ML), rough=0); neon(m, [[0, 0, z + spire - .3], [0, 0, z + spire + .3]], .28, neon_c, 5)
    q = rs(seed)
    for _ in range(3): w = tiers[-1][0]; bx(m, [q.uniform(-.3, .3) * w, q.uniform(-.3, .3) * w, z + .5], [q.uniform(1, 2.2), q.uniform(1, 2.2), 1.2], ME)
    return m
def cyl(r=7., H=46., neon_c=CY):
    """برج أسطواني بحلقات ضوء وقبة"""
    m = M(); n = 16; lathe(m, [(r, 0), (r, H * .62), (r * .86, H * .64), (r * .86, H)], n, [W1, W1, W2, W2], a=.5)
    lathe(m, [(r * .92, H), (r * .92, H + .5), (r * .6, H + 3.2), (.01, H + 4.6)], n, [MD, ME, ME, ML])
    for z, q in ((H * .32, r), (H * .62, r), (H, r * .90)): lathe(m, [(q + .02, z), (q + .35, z + .1), (q + .35, z + .4), (q + .02, z + .5)], n, [neon_c] * 4, a=0.)
    tube(m, [[0, 0, H + 4.4], [0, 0, H + 12]], [.3, .06], 5, (MD, ME, ML), rough=0); return m
def saucer(H=52.):
    """برج الصحن: ساق نحيلة وصحن مضيء كما في الصورة"""
    m = M(); n = 20; lathe(m, [(5.5, 0), (3.0, H * .2), (2.2, H * .7), (3.4, H - 2)], 12, [MD, ME, ME, ML]); lathe(m, [(3.2, H - 2), (13, H + 1.6), (14.5, H + 2.6)], n, [MD, ME, ML]); lathe(m, [(14.5, H + 2.6), (14.0, H + 4.6), (12.6, H + 5.4)], n, [W1, W2, W2], a=.5)
    lathe(m, [(12.6, H + 5.4), (6, H + 7.2), (4.4, H + 10), (.01, H + 11)], n, [ME, ME, ML, ML])
    for z, q, c in ((H + 2.4, 14.6, CY), (H + 5.3, 12.8, MG), (H * .35, 2.9, PU), (H * .55, 2.6, PU)): lathe(m, [(q, z), (q + .4, z + .1), (q + .4, z + .5), (q, z + .6)], n, [c] * 4, a=0.)
    tube(m, [[0, 0, H + 10.8], [0, 0, H + 20]], [.35, .06], 5, (MD, ME, ML), rough=0); neon(m, [[0, 0, H + 19.6], [0, 0, H + 20.3]], .4, YE); return m
def lamp():
    """عمود إنارة منحنٍ بشريط نيون (الذراع نحو +x)"""
    m = M(); lathe(m, [(.34, 0), (.30, .3), (.16, .5)], 8, [MD, ME, ME]); tube(m, [[0, 0, .3], [0, 0, 4.2], [.35, 0, 5.2], [1.5, 0, 5.7]], [.13, .11, .10, .08], 7, (MD, ME, ML), rough=0); neon(m, [[.75, 0, 5.38], [2.0, 0, 5.78]], .13, CY, 6); neon(m, [[-.14, 0, .8], [-.14, 0, 3.4]], .05, MG, 4); return m
def edge(L=4., c=CY):
    """حاجز جانبي منخفض بخط نيون (بطول 4 م على X)"""
    m = M(); bx(m, [0, 0, .16], [L, .34, .32], MD); bx(m, [0, 0, .62], [L, .10, .16], ME)
    for x in (-L / 2 + .3, L / 2 - .3): bx(m, [x, 0, .5], [.16, .2, .7], ML)
    neon(m, [[-L / 2, -.02, .80], [L / 2, -.02, .80]], .075, c, 6); neon(m, [[-L / 2, -.19, .16], [L / 2, -.19, .16]], .05, MG if c is CY else CY, 4); return m
def halfring(r=9.0):
    """حلقة نيون للأنبوب: قوس كامل بثلاثة خطوط"""
    m = M(); n = 28; A = np.linspace(-.62, math.pi + .62, n)
    for q, y, w, col, a in ((r + .5, 0, .42, MD, 1.), (r + .06, -.34, .13, CY, 0.), (r + .06, .34, .13, MG, 0.), (r + .95, 0, .10, YE, 0.)): tube(m, [[q * math.cos(t), y, q * math.sin(t)] for t in A], [w] * n, 6, (col, mix(col, ML, .35) if a else col, col), a=a, rough=0, cap=False)
    return m
def ring(r=2.0):
    """حلقة طيران"""
    m = M(); n = 24; A = np.linspace(0, 2 * math.pi, n + 1)
    tube(m, [[r * math.cos(t), 0, r * math.sin(t)] for t in A], [.17] * (n + 1), 7, (YE, YE, YE), a=0., rough=0, cap=False); tube(m, [[(r + .34) * math.cos(t), 0, (r + .34) * math.sin(t)] for t in A], [.07] * (n + 1), 5, (OR, OR, OR), a=0., rough=0, cap=False)
    for k in range(4): t = math.pi / 4 + k * math.pi / 2; bx(m, [(r + .18) * math.cos(t), 0, (r + .18) * math.sin(t)], [.5, .5, .5], ML, 1., roll=t, bev=.12)
    return m
def drone():
    """طائرة توصيل كرتونية: جسم مستدير بعيون، أربع مراوح، وطرد معلق"""
    m = M(); K.blob(m, [0, 0, .86], .52, 2, (1.15, .95, .72), 0., 1., (hx("e8edff") * .7, hx("e8edff"), hx("ffffff")), 1.); 
    for x in (-.2, .2): K.blob(m, [x, -.45, .92], .13, 1, (1, .5, 1.2), 0., 1., (CY,) * 3, 0.)
    for sx in (-1, 1):
        for sy in (-1, 1): tube(m, [[sx * .4, sy * .3, .95], [sx * .82, sy * .62, 1.12]], [.07, .06], 5, (MD, ME, ML), rough=0); lathe(m, [(.36, 1.13), (.42, 1.17), (.36, 1.21), (.05, 1.18)], 10, [ME, MG, ME, ML], [sx * .82, sy * .62, 0], a=1.); neon(m, [[sx * .82 + .36 * math.cos(t), sy * .62 + .36 * math.sin(t), 1.2] for t in np.linspace(0, 6.283, 9)], .035, MG, 4)
    for x in (-.2, .2): tube(m, [[x, 0, .55], [x, 0, .40]], [.03, .03], 4, (MD,) * 3, rough=0)
    bx(m, [0, 0, .16], [.72, .62, .52], hx("d99a52"), bev=.05); bx(m, [0, 0, .16], [.16, .64, .54], hx("ffd98a")); return m
def car(c1="ff4f8a", c2="ffd23a"):
    """سيارة طائرة صغيرة مستديرة (المقدمة -Y)"""
    m = M(); a, b = hx(c1), hx(c2); K.blob(m, [0, 0, .62], 1.0, 2, (.92, 1.35, .42), 0., 1., (a * .6, a, a * 1.3), 1.); K.blob(m, [0, .15, .98], .66, 2, (.90, 1.05, .62), 0., 1., (BK, hx("2a4a8a"), hx("7ab8ff")), 1.)
    bx(m, [0, .95, 1.0], [1.5, .3, .12], b, bev=.04)
    for x in (-.45, .45): K.blob(m, [x, -1.22, .62], .17, 1, (1, .5, .8), 0., 1., (hx("fff2b0"),) * 3, 0.); neon(m, [[x - .2, 1.28, .66], [x + .2, 1.28, .66]], .08, hx("ff3a4a"), 4)
    for sx in (-1, 1):
        for y in (-.75, .75): lathe(m, [(.36, .10), (.40, .22), (.30, .34)], 9, [CY, ME, ML], [sx * .72, y, 0], a=1.); lathe(m, [(.02, .06), (.34, .10)], 9, [CY, CY], [sx * .72, y, 0], a=0.)
    return m
def tram(L=6.6):
    """ترام يعبر عرض الشارع (طوله على X)"""
    m = M(); a = hx("6a4cff"); bx(m, [0, 0, 1.45], [L, 2.0, 2.3], a, bev=.10); bx(m, [0, 0, 2.72], [L * .92, 1.6, .3], ML, bev=.04); bx(m, [0, 0, .36], [L * .95, 1.7, .3], MD)
    for sg in (-1, 1):
        for i in range(4): bx(m, [-L / 2 + 1.05 + i * 1.5, sg * 1.0, 1.75], [1.15, .08, .85], hx("ffe9a8"), 0.)
        neon(m, [[-L / 2 + .2, sg * 1.03, .82], [L / 2 - .2, sg * 1.03, .82]], .07, CY, 4); bx(m, [sg * (L / 2), 0, 1.7], [.08, 1.5, .9], hx("9fe4ff"), 0.); bx(m, [sg * (L / 2 + .02), 0, .85], [.08, 1.2, .16], YE, 0.)
    return m
def crate():
    m = M(); bx(m, [0, 0, .62], [1.24, 1.24, 1.24], hx("d8622a"), bev=.08); bx(m, [0, 0, .62], [1.28, .9, .9], hx("ff9a3c"), bev=.04); bx(m, [0, 0, .62], [.9, 1.28, .9], hx("ff9a3c"), bev=.04)
    for x in (-.6, .6):
        for y in (-.6, .6): neon(m, [[x, y, .1], [x, y, 1.14]], .045, YE, 4)
    for sg in (-1, 1): bx(m, [0, sg * .645, .62], [.5, .02, .12], YE, 0.); bx(m, [0, sg * .645, .62], [.12, .02, .5], YE, 0.)
    return m
def low():
    """حاجز منخفض يُقفز (4 م)"""
    m = M(); bx(m, [0, 0, .40], [4.0, .5, .42], hx("2a2f5c"), bev=.06)
    for i in range(6): bx(m, [-1.68 + i * .67, -.262, .40], [.36, .02, .34], hx("ff5a4a") if i % 2 else hx("fff0d0"), 0.)
    for x in (-1.7, 1.7): bx(m, [x, 0, .1], [.3, .8, .2], MD); K.blob(m, [x, 0, .72], .13, 1, (1, 1, 1), 0., 1., (OR,) * 3, 0.)
    neon(m, [[-2, 0, .64], [2, 0, .64]], .06, OR, 5); return m
def high():
    """عارضة ليزر مرتفعة: انزلق تحتها (4 م)"""
    m = M()
    for x in (-1.92, 1.92): bx(m, [x, 0, 1.5], [.24, .34, 3.0], MD, bev=.05); neon(m, [[x, -.2, .2], [x, -.2, 2.9]], .05, PU, 4)
    for z, c in ((1.22, MG), (1.75, MG), (2.28, MG)): neon(m, [[-1.9, 0, z], [1.9, 0, z]], .085, c, 6)
    bx(m, [0, 0, 2.78], [3.9, .22, .42], hx("2a2f5c"), bev=.04); [bx(m, [x, -.13, 2.78], [.42, .02, .16], YE, 0.) for x in (-1.2, 0, 1.2)]; return m
def orb(r=.95):
    """كرة نيون متدحرجة/متأرجحة"""
    m = M(); K.blob(m, [0, 0, 0], r * .93, 3, (1, 1, 1), 0., 1., (hx("8a1f6a"), hx("d8389a"), hx("ff7ac8")), 1.)
    for u in (0, 1, 2):
        P = [];
        for t in np.linspace(0, 2 * math.pi, 21): c, s = r * .95 * math.cos(t), r * .95 * math.sin(t); P.append([[c, s, 0], [c, 0, s], [0, c, s]][u])
        tube(m, P, [.055] * 21, 4, ([MG, CY, YE][u],) * 3, a=0., rough=0, cap=False)
    return m
def swing():
    m = orb(.86); tube(m, [[0, 0, .8], [0, 0, 5.3]], [.09, .09], 6, (MD, ME, ML), rough=0); return m
def gantry(span=7.2, H=6.5):
    m = M()
    for sg in (-1, 1): bx(m, [sg * span, 0, H / 2], [.7, .7, H], MD, bev=.06); neon(m, [[sg * (span - .37), -.37, .3], [sg * (span - .37), -.37, H - .3]], .07, MG, 4)
    bx(m, [0, 0, H], [span * 2 + .8, .6, .55], ME, bev=.05); neon(m, [[-span, -.34, H - .1], [span, -.34, H - .1]], .07, CY, 4); return m
def gate(span=6.9, H=6.4):
    m = M()
    for sg in (-1, 1):
        bx(m, [sg * (span + .3), 0, H / 2 + .4], [1.3, 1.3, H + 1.4], MD, bev=.06); bx(m, [sg * (span + .3), -.68, H / 2], [.8, .04, H - 1], CY if sg < 0 else MG, 0.); lathe(m, [(.9, 0), (1.1, .25), (.5, .9), (.01, 1.5)], 8, [ME, ML, YE, YE], [sg * (span + .3), 0, H + 1.1])
    bx(m, [0, 0, H + .7], [span * 2 + .4, .9, .5], ME, bev=.05); neon(m, [[-span, -.5, H + .98], [span, -.5, H + .98]], .10, YE, 5); nx, nz, x0, h = 18, 3, span - .4, .46
    for i in range(nx):
        for j in range(nz):
            a, b = mix(-x0, x0, i / nx), mix(-x0, x0, (i + 1) / nx); z = H + .35 - j * h; c = hx("f7f5ff") if (i + j) % 2 else hx("1a1c34")
            for y, f in ((-.10, [0, 1, 2, 3]), (.10, [3, 2, 1, 0])): m.add([[a, y, z - h], [b, y, z - h], [b, y, z], [a, y, z]], [f], c, 0. if (i + j) % 2 else 1.)
    return m
def board(c=MG, kind=0):
    """لوحة إعلانات مضيئة على عمودين: أسهم أو أشكال (بلا نصوص)"""
    m = M(); w, h, z = 5.2, 2.8, 4.6
    for x in (-1.7, 1.7): bx(m, [x, .2, z / 2 - .4], [.24, .24, z - .8], MD)
    bx(m, [0, .1, z], [w, .3, h], BK, bev=.05)
    P = [[-w / 2, -.08, z - h / 2], [w / 2, -.08, z - h / 2], [w / 2, -.08, z + h / 2], [-w / 2, -.08, z + h / 2]]
    for a, b in zip(P, P[1:] + P[:1]): neon(m, [a, b], .09, c, 5)
    y = -.07
    if kind == 0:
        for i in range(3): x = -1.5 + i * 1.5; m.add([[x - .5, y, z + .8], [x, y, z + .8], [x + .55, y, z], [x, y, z - .8], [x - .5, y, z - .8], [x + .05, y, z]], [[5, 2, 1, 0], [4, 3, 2, 5]], YE, 0.)
    elif kind == 3:
        for i in range(3): x = -1.5 + i * 1.5; m.add([[x + .5, y, z + .8], [x, y, z + .8], [x - .55, y, z], [x, y, z - .8], [x + .5, y, z - .8], [x - .05, y, z]], [[0, 1, 2, 5], [5, 2, 3, 4]], YE, 0.)
    elif kind == 1:
        for i in range(9): a = .4 + 1.6 * abs(math.sin(i * 1.7 + 1)); bx(m, [-2.0 + i * .5, y, z - 1.0 + a / 2], [.32, .03, a], [CY, MG, YE][i % 3], 0.)
    else:
        for r, q in ((1.05, YE), (.72, OR), (.36, MG)): m.add([[0, y - .01 * (1.1 - r), z]] + [[r * (1 if k % 2 == 0 else .55) * math.sin(math.pi * k / 5), y - .01 * (1.1 - r), z + r * (1 if k % 2 == 0 else .55) * math.cos(math.pi * k / 5)] for k in range(10)], [[0, 1 + (k + 1) % 10, 1 + k] for k in range(10)], q, 0.)
    return m
def pylon(H=30.):
    """دعامة تحت الطريق (سطحها عند z=0)"""
    m = M(); bx(m, [0, 0, -.5], [11.4, 1.6, 1.0], ME, bev=.08); bx(m, [0, 0, -H / 2 - .8], [2.4, 1.8, H], MD, bev=.05); neon(m, [[0, -.95, -1.4], [0, -.95, -H]], .10, PU, 4); neon(m, [[-5.5, -.82, -.55], [5.5, -.82, -.55]], .08, CY, 4); return m
def wingpack():
    """حقيبة أجنحة نفاثة كرتونية: جناحان مضيئان ومحركان (الظهر +Y، الأعلى +Z)"""
    m = M(); a = hx("ff8a2a"); bx(m, [0, 0, 0], [.42, .24, .5], hx("e8edff"), bev=.08)
    for sg in (-1, 1):
        lathe(m, [(.07, -.36), (.13, -.26), (.13, .16), (.02, .30)], 8, [MD, ML, a, a], [sg * .17, .16, 0]); lathe(m, [(.01, -.40), (.08, -.37)], 8, [CY, CY], [sg * .17, .16, 0], a=0.)
        for y, k in ((0, 1), (.05, -1)): V = [[sg * .18, .08 + y, .20], [sg * .85, .14 + y, .42], [sg * 1.55, .22 + y, .20], [sg * 1.15, .20 + y, .02], [sg * .55, .14 + y, -.14], [sg * .18, .08 + y, -.12]]; m.add(V, [[0, 1, 2, 3, 4, 5][::sg * k]], np.array([a, a * 1.1, hx("ffd23a"), hx("ffd23a"), a, a]))
        neon(m, [[sg * .20, .10, .23], [sg * .85, .16, .45], [sg * 1.57, .24, .21]], .035, CY, 4)
    return m
def holo():
    """شعاع إعلانات عرضي (وحدة 4 م)"""
    m = M(); neon(m, [[-2, 0, .55], [2, 0, .55]], .10, MG, 6); neon(m, [[-2, 0, -.55], [2, 0, -.55]], .10, MG, 6)
    for i in range(5): x = -1.6 + i * .8; neon(m, [[x - .3, 0, -.5], [x + .3, 0, .5]], .06, hx("ff8ae0"), 4)
    return m
def roofbox(seed=1):
    """معدات أسطح: وحدات تكييف وخزان وهوائي"""
    m = M(); bx(m, [0, 0, .6], [2.4, 1.6, 1.2], ME, bev=.05); bx(m, [0, -.82, .6], [1.6, .04, .7], CY, 0.); lathe(m, [(.8, 0), (.8, 1.6), (.4, 2.0), (.01, 2.1)], 10, [MD, ME, ML, ML], [2.2, .3, 0]); tube(m, [[-1, .3, 1.2], [-1, .3, 3.4]], [.05, .03], 4, (ME, ML, ML), rough=0); neon(m, [[-1, .3, 3.3], [-1, .3, 3.6]], .10, hx("ff3a4a"), 5); return m
def palm():
    """شجرة مضيئة في أصيص"""
    m = M(); lathe(m, [(.7, 0), (.85, .7), (.7, .75), (.05, .7)], 8, [MD, ME, ML, BK]); tube(m, [[0, 0, .6], [.1, 0, 1.8], [0, 0, 3.0]], [.16, .12, .10], 6, (hx("4a3a6a"),) * 3); 
    for k, (r, z, h) in enumerate(((1.45, 1.3, 1.5), (1.15, 2.2, 1.4), (.80, 3.1, 1.5))): lathe(m, [(.05, z - .05), (r, z), (r * .55, z + h * .5), (.03, z + h)], 9, [hx("0f4a4a"), hx("2fd890"), hx("1f9a78"), hx("5affc0")]); neon(m, [[r * 1.0 * math.cos(q), r * 1.0 * math.sin(q), z] for q in np.linspace(0, 6.283, 10)], .05, [GR, CY, MG][k], 4)
    neon(m, [[.9 * math.cos(t), .9 * math.sin(t), .8] for t in np.linspace(0, 6.283, 13)], .05, GR, 4); return m
KIT = {"c_tower_a": lambda: tower(1, [(15, 13, 26), (11, 10, 16), (7, 7, 9)], W1, CY), "c_tower_b": lambda: tower(2, [(12, 15, 40), (8, 11, 7)], W2, MG, 6), "c_tower_c": lambda: tower(3, [(17, 17, 14), (10, 10, 34), (6, 6, 8)], W0, PU, 12), "c_tower_d": lambda: tower(4, [(20, 12, 24)], W1, YE, 0), "c_cyl": cyl, "c_saucer": saucer,
  "c_lamp": lamp, "c_edge": edge, "c_edge_m": lambda: edge(4., MG), "c_halfring": halfring, "c_ring": ring, "c_drone": drone, "c_car_a": car, "c_car_b": lambda: car("2fd6c0", "ff5ac0"), "c_tram": tram, "c_crate": crate, "c_low": low, "c_high": high, "c_orb": orb, "c_swing": swing, "c_gantry": gantry, "c_gate": gate,
  "c_board_a": lambda: board(MG, 0), "c_board_l": lambda: board(MG, 3), "c_board_b": lambda: board(CY, 1), "c_board_c": lambda: board(PU, 2), "c_pylon": pylon, "c_wing": wingpack, "c_holo": holo, "c_roof": roofbox, "c_palm": palm}
if __name__ == "__main__":
    os.makedirs(K.OUT, exist_ok=True)
    for n in sys.argv[1:] or list(KIT): K.export(n, KIT[n](), 34, 2.6, .30)
