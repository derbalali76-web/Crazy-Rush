"""خزانة الملابس المشتركة: كل دالة تعيد قائمة قطع. المقاسات على جمجمة قياسية SK وجذع b.T."""
from base import *
P_ = Part
SK = ell((0, 0, 145), (36, 33, 32))
GOLD, SILV, WH, BK = '#ffc420', '#c9d3e6', '#f6f7fd', '#22222c'
def N_(f, lo, hi): return Node(f, lo, hi)
def ang(P): return np.arctan2(P[:, 0], P[:, 1])          # 0 أمام، ±π خلف
def FURRY(n, amp=1.6, sc=4.5, seed=0): return Node(lambda P: (n(P) - amp * (noise(P, sc, seed) - .45) * 2) * .8, n.lo - amp, n.hi + amp)
def cosine(x, p=1.0): return np.maximum(np.cos(x), 0) ** p


class Body:
    def __init__(s, skin, w=1.0, d=.82, belly=0, **k):
        s.skin, s.w = skin, w; T = torso(w, d, **k); s.T = U(T, ell((0, 3 + belly * .3, 76), (15 * w + belly * .6, 13 * w + belly, 15 + belly * .4)), k=8) if belly else T; s.R = 17.4 * w + belly * .5; s.sq = .86 if not belly else .95; Body.D = s.R * s.sq          # عمق الجذع: العباءة تبتعد عنه


def zwall(Rx, Ry, z0, top, t=1.3, flare=0.0, zref=None, bot=None):
    """جدار حول الرأس بارتفاع يتغير مع الزاوية: top(a)->z."""
    zr = z0 if zref is None else zref; m = 1 + abs(flare) * 45; s = (Rx + Ry) / 2
    def f(P):
        a = ang(P); k = 1 + flare * (P[:, 2] - zr); q = np.sqrt((P[:, 0] / Rx) ** 2 + (P[:, 1] / Ry) ** 2); d = np.abs(q - k) * s - t; d2 = (P[:, 2] - top(a)) * .75; d3 = (z0 if bot is None else bot(a)) - P[:, 2]; return np.maximum(d, np.maximum(d2, d3))
    return Node(f, (-Rx * m - 2, -Ry * m - 2, z0 - 12), (Rx * m + 2, Ry * m + 2, z0 + 62))
def disc(Rx, Ry, zf, t=1.4, c=(0, 0)):
    """حافة قبعة: z = zf(x,y) داخل بيضاوي."""
    def f(P):
        x, y = P[:, 0] - c[0], P[:, 1] - c[1]; q = np.sqrt((x / Rx) ** 2 + (y / Ry) ** 2); return np.maximum((np.abs(P[:, 2] - zf(x, y)) - t) * .72, (q - 1) * min(Rx, Ry))
    g = np.linspace(-1, 1, 21); X, Y = np.meshgrid(g * Rx, g * Ry); m = (X / Rx) ** 2 + (Y / Ry) ** 2 <= 1.05; Z = zf(X[m], Y[m]); return Node(f, (c[0] - Rx - 1, c[1] - Ry - 1, Z.min() - t - 1), (c[0] + Rx + 1, c[1] + Ry + 1, Z.max() + t + 1))
def topline(top, w, z0=None): return Node(lambda P: top(ang(P)) - w - P[:, 2], [-INF] * 3, [INF] * 3)          # داخل = الشريط العلوي (مقلوب)
def above(top, w): return Node(lambda P: top(ang(P)) - w - P[:, 2], [-INF] * 3, [INF] * 3)


# ================================================================== الرأس
def captain_hat(main, trim=GOLD, band='#d8222a', em='skull', emc=WH, feather=None, z=0):
    top = lambda a: 172 + z + 25 * cosine(a, 1.6) + 13 * cosine(a - np.pi, 1.4) + 9 * np.exp(-((np.abs(a) - 1.45) / .22) ** 2) - 5 * np.exp(-((np.abs(a) - .95) / .22) ** 2)
    L = [P_('hatdome', INT(ell((0, 0, 160 + z), (36, 33, 27)), slab(2, 157 + z, 200 + z)), Paint(main, .15), 'head', 1.1, .7)]
    w = zwall(42, 37, 158 + z, top, 1.5, .0065); p = Paint(main, .15).fur(.06, 6).fill(above(top, 3.6), trim, .75, w=.2)
    if em: p.decal(emblem(em, 19, emc), (0, 40, 178 + z), (24.7, 24.7), amin=.2, depth=16)
    L.append(P_('hatbrim', w, p, 'head', 1.1, 1.5))
    if band: L.append(P_('hatband', tor((0, 0, 158.5 + z), 37.2, 1.9, (-3, 0, 0), .92, 1.5), Paint(band, .3), 'head', .9, .6))
    if feather: L.append(P_('feather', U(curve([(-30, -8, 176 + z), (-42, -22, 196 + z), (-46, -42, 200 + z), (-44, -58, 190 + z)], [3, 8, 8.5, 1.0], 12, ((1, .3, 0), .3)), k=1), Paint(feather, .3).fur(.25, 3, (0, 1, .3)), 'head', .9, .8))
    return L


def brim_hat(main, band, dome=(27, 29, 21), curl=.013, R=(57, 50), pinch=True, gem=None, z=0, tex=None):
    zf = lambda x, y: 160 + z + curl * x * x * (np.abs(x) / (np.abs(x) + 14)) - .005 * y * y
    d = ell((0, -2, 166 + z), (dome[0] + 6, dome[1] + 2, dome[2] + 4)); d = INT(d, slab(2, 159 + z, 230 + z))
    if pinch: d = SUB(d, ell((0, 0, 196 + z), (7, 30, 9)), MIR(ell((25, 18, 187 + z), (9, 16, 9))), k=5)
    L = [P_('hatdome', d, Paint(main, .12).fur(.08, 5), 'head', 1.0, 1.0), P_('hatbrim', disc(R[0], R[1], zf), Paint(main, .12).fur(.08, 5).line(Node(lambda P: np.sqrt((P[:, 0] / R[0]) ** 2 + (P[:, 1] / R[1]) ** 2) - .965, [-INF] * 3, [INF] * 3), .04, '#00000040'[:7], k=.35), 'head', 1.1, 1.2)]
    L.append(P_('hatband', tor((0, -1, 164.5 + z), 33.6, 1.5, None, .94, 2.0), Paint(band, .4), 'head', .9, .6))
    if gem: L.append(P_('hatgem', ell((0, 33, 167 + z), (4.6, 3, 4.6)), Paint(gem, .95).line(ell((0, 33, 167 + z), (3.6, 9, 3.6)), 1.0, GOLD), 'head', .7, .3))
    return L


def witch_hat(main, trim=GOLD, star=GOLD, under=None, bend=1.0, band=None, fur=None, flowers=None):
    zf = lambda x, y: 160 + 5.5 * np.sin(np.arctan2(x, y) * 2 + 1.0) * (np.hypot(x, y) / 60) ** 2 + .0035 * x * x - .0028 * (y + 6) ** 2
    cone = curve([(0, -1, 160), (0, -3, 178), (-3, -12, 197), (-9 * bend, -30, 209), (-15 * bend, -48, 203), (-12 * bend, -60, 194), (-6 * bend, -62, 200)], [34, 27, 18, 11, 6, 3.2, 1.4], 24); cone = INT(cone, slab(2, 159, 240))
    L = [P_('hatcone', cone, Paint(main, .2).fur(.07, 7), 'head', 1.0, 3.0)]
    bp = Paint(main, .2).fur(.07, 7).fill(Node(lambda P: .945 - np.sqrt((P[:, 0] / 61) ** 2 + ((P[:, 1] + 2) / 55) ** 2), [-INF] * 3, [INF] * 3), trim, .7, w=.012)
    if under: u = hexc(under); bp.L.append(lambda P, N, C, A: (np.where((N[:, 2] < -.2)[:, None], u, C), A))
    b = disc(61, 55, zf, 1.5, (0, -2)); L.append(P_('hatbrim', FURRY(b, 2.2, 4) if fur else b, bp if not fur else Paint(fur).fur(.12, 3), 'head', 1.2, 1.5))
    L.append(P_('hatband', tor((0, -1, 164.5), 34.0, 1.5, None, .95, 2.4), Paint(band or trim, .7), 'head', .9, .6))
    if star: L.append(P_('hatstar', prism(star_pts(0, 0, 12.5, .5), 1.6, (0, 34.5, 172), (12, 0, 0), .9, 1.6), Paint(star, .9), 'head', .8, .6))
    if flowers: L += flower_ring(flowers, 163, 38, 7, span=2.2)
    return L


def flower_ring(cols, z=163, R=37, n=9, span=np.pi, size=5.2, tilt=0.0):
    L = []; g = {}
    for i in range(n):
        a = -span + 2 * span * i / (n - 1 if span < np.pi else n); c = np.array([np.sin(a) * R, np.cos(a) * R * .92, z + tilt * np.cos(a)]); u = np.array([np.cos(a), -np.sin(a), 0]); w = np.array([np.sin(a), np.cos(a), .35]); w /= np.linalg.norm(w); v = np.cross(w, u); col = cols[i % len(cols)]
        g.setdefault(col, []).append(U(*[ell(c + (u * np.cos(t) + v * np.sin(t)) * size * .62 + w * 1.4, (size * .46, size * .46, size * .46)) for t in np.arange(5) * 2 * np.pi / 5], k=.6)); g.setdefault('#ffd23a', []).append(ell(c + w * 3.0, size * .34))
    for k, (col, ns) in enumerate(g.items()): L.append(P_(f'flower{k}', U(*ns), Paint(col, .2), 'head', .8, .9 if col != '#ffd23a' else .5))
    g2 = tor((0, 0, z - 1), R - 1, 2.0, None, .92, 1.2); L.append(P_('leaves', g2, Paint('#3aa83a').fur(.3, 3), 'head', .9, .5)); return L


def crown(col=GOLD, gem='#ff2a3a', z=168, R=27.5, n=7, hh=13, low=6.5, balls=True, front=0.0, tilt=0, sq=.94, back=1.0):
    tri = lambda a: np.abs(((a / (2 * np.pi) * n) % 1) - .5) * 2      # 1 عند الرؤوس
    top = lambda a: z + low + (hh * tri(a + np.pi / n * 0) ** 1.15 + front * np.exp(-(a / .38) ** 2)) * np.where(np.abs(a) > 1.7, back, 1)
    w = zwall(R, R * sq, z - 1, top, 1.5, .0075); p = Paint(col, .85).line(slab(2, z + 1.2, z + 1.4), 1.0, '#a86a00', k=.6).line(slab(2, z + low - 1.6, z + low - 1.4), .8, '#a86a00', k=.5)
    L = [P_('crown', XF(w, (0, 0, z), rot=(tilt, 0, 0)), p, 'head', .8, 1.6)]; G, B = [], []
    for i in range(n):
        a = 2 * np.pi * i / n + np.pi * (1 if n % 1 else 0); a = 2 * np.pi * (i + .0) / n
        def pt(a, zz, o=1.6): k = 1 + .0075 * (zz - z); return (np.sin(a) * (R * k + o), np.cos(a) * (R * k + o) * sq, zz)
        G.append(ell(pt(a, z + low * .55 + .8), (2.5, 2.5, 2.5)))
        if balls: B.append(ell(pt(a + np.pi / n * 0, z + low + hh * (1 if abs(a - np.pi) > .1 or True else 1) + (front if i == 0 else 0) + 1.2, 0), 2.4))
    if gem: L.append(P_('crowngem', XF(U(*G), (0, 0, z), rot=(tilt, 0, 0)), Paint(gem, .95), 'head', .7, .7))
    return L


def ice_crown(col=GOLD, ice='#7adcff', z=166, R=29):
    L = crown(col, None, z, R, 5, 10, 7, False, 10); S = []
    for i in range(5):
        for a, h in ((2 * np.pi * i / 5, 15 + (9 if i == 0 else 0)), (2 * np.pi * (i + .5) / 5, 9)):
            c = np.array([np.sin(a) * (R + 3), np.cos(a) * (R + 3) * .94, z + 9]); S.append(chain([c, c + (0, 0, h * .35), c + np.array([np.sin(a) * 2, np.cos(a) * 2, h])], [2.6, 3.8, .3]))
    L.append(P_('ice', U(*S), Paint(ice, .95).grad(2, z + 8, z + 34, '#3aa8f0', '#e8fbff', .9), 'head', .8, 1.0)); return L


def goggles(frame='#9fb4d8', lens='#1f7af0', strap=BK, z=161, y=31.5, tilt=14, glow=False, s=1.0):
    R_ = (tilt, 0, -20); c = (14.2 * s, y, z); fr = MIR(U(ell(c, (14.6 * s, 6.6, 10.6 * s), R_))); br = box((0, y + 3.8, z), (4.5, 2.4, 3.4), 1.6); le = MIR(ell((14.4 * s, y + 2.6, z), (11.6 * s, 5.6, 8.0 * s), R_))
    lp = Paint(lens, .98).grad(2, z - 8, z + 8, '#6ad8ff' if not glow else lens, lens, .8) if not glow else Paint(lens, .9); lp.L.append(lambda P, N, C, A: (C + (1 - C) * (np.exp(-(((np.abs(P[:, 0]) - 11 + (P[:, 2] - z) * .5)) / 1.8) ** 2) * .55)[:, None], A if not glow else np.full(len(P), .25, f32)))
    return [P_('gframe', U(fr, br, k=2), Paint(frame, .8), 'head', .8, 1.1), P_('glens', le, lp, 'head', .8, .7), P_('gstrap', tor((0, -1.5, z - 2), 35.6, 1.4, (-7, 0, 0), .95, 2.7), Paint(strap, .3).line(slab(2, z - 3, z - 2.6), .5, '#4a4a5a'), 'head', .9, .7)]


def dome(main, t=3.4, zf=157, zb=140, paint=None, name='helm', extra=None, cut=None, h=1.0, w=1.3):
    n = INT(OFF(SK, t), plane(0, (zf - zb) / 66.0, -1, -(zf + zb) / 2)); 
    if cut: n = SUB(n, *cut, k=1)
    if extra: n = U(n, *extra, k=2)
    return P_(name, n, paint or Paint(main, .6), 'head', h, w)


def shell_helmet(main, open_=(29, 23), oz=139, t=5.0, rim=GOLD, paint=None, bottom=116, h=1.05):
    """خوذة كاملة بفتحة وجه."""
    o = Node(lambda P: np.where(P[:, 1] > 4, (np.sqrt((P[:, 0] / open_[0]) ** 2 + ((P[:, 2] - oz) / open_[1]) ** 2) - 1) * 24, 9.), [-60, 4, oz - 40], [60, 60, oz + 40]); body = INT(OFF(U(SK, ell((0, 3, 130), (29, 27, 18)), k=10), t), slab(2, bottom, 230)); n = SUB(body, o, k=1.0); L = [P_('helm', n, paint or Paint(main, .7), 'head', h, 1.8)]
    if rim: L.append(P_('rim', INT(SHELL(o, 1.6), OFF(body, 1.1), SUB(half((0, 0, 1), 400), OFF(SK, .5))), Paint(rim, .7), 'head', .9, .9))
    return L


def ear_discs(col, inner='#3ad0ff', z=139, x=40, r=9.5, glow=True):
    p = Paint(col, .7).fill(MIR(cyl((x + 3.6, 0, z), r * .62, 4, .5, (0, 90, 0))), BK).line(MIR(cyl((x + 3.6, 0, z), r * .40, 9, .3, (0, 90, 0))), 1.6, inner, GLOW if glow else None)
    return [P_('eardisc', MIR(cyl((x, 0, z), r, 4.6, 1.8, (0, 90, 0))), p, 'head', .8, .8)]


def winter_hat(main, fur=WH, pom=True, gog=None, snow=True, gz=170, gy=27, flaps=True, zf=165, zb=144):
    p = Paint(main, .15).fur(.07, 6)
    if snow:
        for a in (0.9, 2.3, -.9, -2.3, 3.14): p.decal(emblem('snow', 11, '#ffffff'), (np.sin(a) * 30, np.cos(a) * 28, 170), (14.3, 14.3), d=(np.sin(a), np.cos(a), .55), depth=9, amin=.3)
    L = [dome(main, 3.6, zf + 1, zb + 1, p, 'cap')]
    ring = tor((0, -.5, (zf + zb) / 2 + 1), 37.6, 5.0, (-np.degrees(np.arctan((zf - zb) / 66)), 0, 0), .93, 1.15); L.append(P_('furring', FURRY(ring, 1.8, 4), Paint(fur).fur(.14, 2.6), 'head', 1.2, 1.4))
    if flaps: L.append(P_('flaps', FURRY(MIR(ell((36.5, -4, 134), (5.5, 10, 12))), 1.6, 4), Paint(fur).fur(.14, 2.6), 'head', 1.2, .8))
    if pom: L.append(P_('pom', FURRY(ell((0, -8, 184), 9.0), 2.0, 3.6), Paint(fur).fur(.16, 2.4), 'head', 1.0, .7))
    if gog: L += goggles(gog[0], gog[1], gog[2] if len(gog) > 2 else BK, gz, gy, 30, s=.88)
    return L


def beanie(main, stripe=WH, pom=WH, em='snow'):
    p = Paint(main, .1).fur(.08, 3).fill(slab(2, 164, 168), stripe).decal(emblem(em, 13, stripe), (0, 34, 176), (17, 17), d=(0, 1, .4), depth=14); p.L.append(lambda P, N, C, A: (C * (1 + .10 * np.sin(ang(P) * 46))[:, None], A))
    r = tor((0, -.5, 156), 36.8, 3.0, (-9, 0, 0), .93, 1.9); q = Paint(stripe, .05); q.L.append(lambda P, N, C, A: (C * (1 + .12 * np.sin(ang(P) * 60))[:, None], A))
    return [dome(main, 3.0, 158, 146, p, 'cap'), P_('roll', r, q, 'head', .9, .9), P_('pom', FURRY(ell((0, -6, 185), 9.5), 2, 3.6), Paint(pom).fur(.16, 2.4), 'head', 1.0, .7)]


def viking(main='#4a5a78', band=GOLD, horn='#fff0cf'):
    return [dome(main, 3.0, 159, 146, Paint(main, .75).fill(MIR(slab(0, -1, 2.6)), band, .8).line(slab(2, 158, 159), .1, band), 'helm'), P_('helmband', tor((0, -.5, 154), 37.4, 1.7, (-11, 0, 0), .93, 2.2), Paint(band, .85), 'head', .9, .8), P_('studs', U(*[ell((np.sin(a) * 38.8, np.cos(a) * 36, 154 + 7 * np.cos(a)), 1.9) for a in np.arange(12) * np.pi / 6]), Paint('#6ad0ff', .9), 'head', .8, .5),
            P_('horns', MIR(curve([(33, 0, 164), (47, 0, 168), (55, 1, 181), (52, 2, 200)], [7.5, 7.2, 5.2, .5], 14)), Paint(horn, .4).grad(2, 176, 200, horn, '#c88a3a', .9), 'head', .9, 1.0), P_('hornring', MIR(cyl((36.5, 0, 165.4), 8.6, 2.4, 1.0, (0, 78, 0))), Paint(band, .85), 'head', .8, .5)]


def samurai(main='#b51f22', trim=GOLD, crest=GOLD):
    top = lambda a: 163 + 0 * a; bot = lambda a: 126 + 34 * np.exp(-(a / .85) ** 2); sh = zwall(42, 38, 122, top, 1.6, -.0115, 160, bot)
    p = Paint(main, .5); p.L.append(lambda P, N, C, A: (np.where(((P[:, 2] % 8.5) < 1.5)[:, None], hexc(trim), C), A)); p.L.append(lambda P, N, C, A: (C * (1 + .10 * np.sin(ang(P) * 40))[:, None], A))
    d = Paint(main, .7); d.L.append(lambda P, N, C, A: (C + (hexc(trim) - C) * (np.abs(np.sin(ang(P) * 5)) < .07)[:, None] * (P[:, 2] > 164)[:, None], A))
    L = [dome(main, 3.6, 161, 152, d, 'helm'), P_('neckguard', sh, p, 'head', 1.0, 1.3), P_('peak', INT(disc(41, 41, lambda x, y: 160 - .010 * y * y - .004 * x * x, 1.4), plane(0, -1, 0, -14)), Paint(main, .7).fill(Node(lambda P: .9 - np.sqrt((P[:, 0] / 41) ** 2 + (P[:, 1] / 41) ** 2), [-INF] * 3, [INF] * 3), trim, .8, w=.02), 'head', .9, .6),
         P_('crest', U(MIR(curve([(2, 35, 168), (12, 37, 180), (17, 37, 194), (13, 35, 208)], [3.6, 4.2, 3.6, .4], 14, ((0, 1, 0), .42))), prism(star_pts(0, 0, 7.5, .75, 8), 1.6, (0, 36.5, 169), None, .6, 1.2)), Paint(crest, .9), 'head', .8, 1.0), P_('knob', ell((0, -2, 181), (4.5, 4.5, 3)), Paint(trim, .85), 'head', .8, .3)]
    return L


def knight(main='#b9c4d8', trim=GOLD, plume='#e0222a', open_=(27, 17), oz=143):
    p = Paint(main, .9); p.L.append(lambda P, N, C, A: (C + (hexc(trim) - C) * (np.abs(P[:, 0]) < 2.2)[:, None] * (P[:, 2] > 160)[:, None], A)); L = shell_helmet(main, open_, oz, 4.4, trim, p, 118)
    L.append(P_('visor', INT(OFF(SK, 7.6), slab(2, 163, 178), plane(0, -1, 0, -6)), Paint(main, .9).fill(Node(lambda P: np.maximum(np.abs(((P[:, 0] + 100) % 7) - 3.5) - 1.0, np.abs(P[:, 2] - 170) - 4), [-INF] * 3, [INF] * 3), '#2a3040'), 'head', .9, .8))
    if plume: L.append(P_('plume', U(*[spike((0, y, z), (0, y + dy, z + dz), 6.5, (0, -3, 5)) for y, z, dy, dz in ((6, 176, -14, 26), (-6, 177, -24, 24), (-18, 172, -30, 16), (-28, 162, -30, 6), (-33, 150, -26, -8))], k=4), Paint(plume, .3).fur(.25, 3, (0, 1, .4)), 'head', 1.0, 1.0))
    return L


def hood(main, trim=None, inner=None, point=10, open_=(29, 25), oz=140, paint=None, t=4.8, furrim=None):
    o = Node(lambda P: np.where(P[:, 1] > 2, (np.sqrt((P[:, 0] / open_[0]) ** 2 + ((P[:, 2] - oz) / open_[1]) ** 2) - 1) * 24, 9.), [-60, 2, oz - 40], [60, 60, oz + 40]); b = OFF(U(SK, ell((0, -4, 126), (28, 26, 18)), k=12), t); b = U(b, spike((0, -14, 170), (0, -34 - point, 186), 17, (0, 0, 5)), k=14) if point else b; b = INT(b, slab(2, 108, 230)); n = SUB(b, o, k=1.4)
    L = [P_('hood', n, paint or Paint(main, .15).fur(.08, 6), 'head', 1.15, 1.8)]
    if furrim: L.append(P_('hoodrim', FURRY(INT(SHELL(o, 4.2), OFF(b, 3.0), SUB(half((0, 0, 1), 400), OFF(SK, -1))), 1.6, 3.6), Paint(furrim).fur(.14, 2.6), 'head', 1.2, 1.3))
    elif trim: L.append(P_('hoodrim', INT(SHELL(o, 1.7), OFF(b, .9), SUB(half((0, 0, 1), 400), OFF(SK, .2))), Paint(trim, .5), 'head', .9, .9))
    return L


def dragon_head(main='#d42018', gold=GOLD, eye_='#ffd23a'):
    p = Paint(main, .4); p.L.append(lambda P, N, C, A: (C * (1 - .28 * (np.abs(np.sin(ang(P) * 11 + ((P[:, 2] // 6) % 2) * 1.57)) * (((P[:, 2] / 6) % 1)) > .62))[:, None], A))
    n = U(INT(OFF(SK, 4.4), plane(0, .40, -1, -148)), ell((0, 27, 171), (20, 20, 9.5)), MIR(ell((8, 43, 173), (5, 5, 5))), MIR(ell((15, 16, 180), (8, 9, 7))), k=6)
    L = [P_('dragon', n, p, 'head', 1.0, 1.8), P_('dteeth', U(*[spike((x, y, 162.5), (x * 1.02, y + .5, 153), 2.6, n=4) for x, y in ((-18, 30), (-11, 39), (-4, 43.5), (4, 43.5), (11, 39), (18, 30))]), Paint(WH, .5), 'head', .8, .7), P_('deyes', MIR(ell((15.5, 24, 182), (4.4, 3.4, 4.4))), Paint(eye_, .8).fill(MIR(ell((15.5, 27, 182), (1.4, 3, 4))), '#1a0a0a'), 'head', .7, .4)]
    L.append(P_('dhorns', MIR(U(curve([(17, 0, 180), (28, -14, 194), (30, -32, 204)], [5.2, 4.2, .4], 10), curve([(28, -6, 172), (40, -20, 178), (43, -34, 186)], [4, 3.2, .4], 8), k=1)), Paint(gold, .7), 'head', .9, .9)); L.append(P_('dmane', U(*[spike((x, y, z), (x * 1.5, y - 22, z + dz), 6, (0, 0, 3)) for x, y, z, dz in ((0, -20, 176, 16), (-14, -24, 170, 8), (14, -24, 170, 8), (-22, -26, 158, 0), (22, -26, 158, 0), (0, -32, 160, 4), (-12, -32, 148, -6), (12, -32, 148, -6))], k=2), Paint(gold, .5).grad(1, -58, -26, '#ff8a1a', gold, .8), 'head', 1.0, 1.2)); return L


def visor(col='#b03aff', frame='#2a2440', z=147, h=8.5):
    v = INT(OFF(SK, 5.0), slab(2, z - h, z + h), plane(0, -1, 0, -6)); return [P_('visor', v, Paint(frame, .8).fill(INT(slab(2, z - h + 2.6, z + h - 2.6), plane(0, -1, 0, -12)), col, .22), 'head', .9, 1.0)]


def headphones(col=WH, inner='#b03aff', z=140): return ear_discs(col, inner, z, 40, 11) + [P_('phoneband', INT(tor((0, 0, z), 40.5, 2.6, (90, 0, 0), .98, 1.8), slab(2, z, 300)), Paint(col, .7), 'head', .9, .7)]


# ================================================================== الجسم
def arms(b, col, r=(6.8, 6.0, 5.6), end=UA + FA + 2, paint=None, t0=1): return P_('arms', MIR(chain([A(t0), A(UA), A(end)], r)), paint or Paint(col).grad(2, 56, 96, '#5a3a5a', col, .18), 'arm', .9, .9, hide=2.5)
def short_sleeves(col, trim=None, t1=15, r=(9.6, 9.0)):
    n = INT(MIR(chain([A(-2), A(t1 + 6)], r)), MIR(XF(half((0, 0, -1), t1), (0, 0, 0), SH, ARMROT))); p = Paint(col, .15).fur(.05, 5)
    if trim: p.fill(MIR(XF(half((0, 0, 1), -t1 + 2.6), (0, 0, 0), SH, ARMROT)), trim)
    return P_('sleeves', n, p, 'sleeve', .9, .9)
def sleeves(col, r=(9.4, 8.6, 9.0), t1=UA + FA - 3, paint=None): return P_('sleeves', INT(MIR(chain([A(-2), A(UA), A(t1 + 5)], r)), MIR(XF(half((0, 0, -1), t1), (0, 0, 0), SH, ARMROT))), paint or Paint(col, .15).fur(.05, 5), 'sleeve', .95, 1.1)
def cuffs(col, t0=UA + FA - 11, t1=UA + FA - 1, r=9.6, flare=1.2, gloss=.6, line=None, fur=False):
    n = cuff(t0, t1, r, 1.5, flare); p = Paint(col, gloss)
    if line: p.fill(MIR(XF(slab(2, -1.0, 1.0), (0, 0, 0), A((t0 + t1) / 2), ARMROT)), line)
    return P_('cuffs', FURRY(n, 1.4, 3.5) if fur else n, Paint(col).fur(.14, 2.6) if fur else p, 'forearm', .9, .8)
def hands(col, s=1.0, gloss=.3, tips=None, em=None):
    p = Paint(col, gloss)
    if tips: p.fill(MIR(XF(half((0, 0, 1), -6.4), (0, 0, 0), FC, ARMROT, s)), tips)
    if em: p.decal(emblem(em[0], 9, em[1]), tuple(np.array(FC) + np.array([np.cos(AN), 0, np.sin(AN)]) * 7), (11.7, 11.7), d=(np.cos(AN), 0, np.sin(AN)), mirror=True, depth=6)
    return P_('hands', fist(s), p, 'forearm', .7, 2.6)
def legs(col, r=(8.8, 7.6, 7.0), z1=22, paint=None, z0=54): return P_('legs', MIR(chain([LEGP(z0), LEGP(38), LEGP(z1)], r)), paint or Paint(col).grad(2, 22, 52, '#5a3a5a', col, .15), 'leg', .95, .9, hide=2.5)
def socks(col, stripe=None, z=(21, 33), r=9.1): p = Paint(col, .1); (p.fill(slab(2, z[1] - 4.4, z[1] - 2.2), stripe) if stripe else 0); return P_('socks', MIR(cyl((14.7, -.2, (z[0] + z[1]) / 2), r, (z[1] - z[0]) / 2, 2.2)), p, 'shin', .8, 2.0)
def shoes(col, sole=WH, toe=None, em=None, emc=WH, trim=None, lace=WH, heel=None, high=23, edge=None, panel=None, tongue=None, tread='#c9cfdf', glow=None, s=1.0):
    up, so, lc, tg = sneaker(high); sp = sole_paint(sole, tread, edge)
    if glow: sp = Paint(sole, .6).fill(half((0, 0, 1), 2.6), glow, GLOW).line(half((0, 0, 1), 4.6), 1.4, glow, GLOW)
    L = [P_('shoes', up, shoe_paint(col, toe, bool(em), emc, trim, heel, em or 'star', panel), 'shin', .9, 1.4), P_('soles', so, sp, 'shin', .9, .9)]
    if lace: L += [P_('laces', lc, Paint(lace, .3), 'shin', .7, .8), P_('tongue', tg, Paint(tongue or col, .3), 'shin', .8, .4)]
    return L
def boots(col, sole='#7a4a22', trim=GOLD, high=33, toe=None, em=None, fur=None, flare=2.0, buckle=None, gloss=.45, tread='#5a3416', band=None):
    up, so = boot(high, flare); p = Paint(col, gloss).fill(slab(2, high - 3.6, 60), trim or col, .7).fill(slab(2, 5, 8.2), trim or col, .7)
    if toe: p.fill(half((0, -1, .25), -14.5), toe, .7)
    if band: p.fill(slab(2, 19, 22.4), band, .7)
    if em: p.decal(emblem(em[0], 10, em[1]), (24, -2, 22), (13, 13), d=(1, 0, .1), mirror=True, depth=9)
    L = [P_('shoes', up, p, 'shin', .9, 1.4), P_('soles', so, sole_paint(sole, tread), 'shin', .9, .8)]
    if fur: L.append(P_('bootfur', FURRY(MIR(tor((14.7, -2.4, high), 8.6, 3.2, None, 1, 1.25)), 1.4, 3.4), Paint(fur).fur(.14, 2.6), 'shin', 1.0, .9))
    if buckle: L.append(P_('bootbuckle', MIR(box((15.2, 10.5, 17.5), (4.4, 1.8, 3.4), 1.0, (-52, 0, 0))), Paint(buckle, .8).fill(MIR(box((15.2, 11, 17.5), (2.4, 5, 1.6), .5, (-52, 0, 0))), col), 'shin', .7, .5))
    return L


def frontgap(w0=3.0, k=.12, z0=100): return Node(lambda P: np.where(P[:, 1] > 0, np.abs(P[:, 0]) - (w0 + (z0 - P[:, 2]) * k), 9.), [-40, 0, 20], [40, 60, 120])
def torso_paint(b, col, *a): return P_('torso', b.T, Paint(col, .15), 'hips', 1.0, 1.0)
def top(b, col, t=1.7, z=(60, 100), neck=(12, 12), gap=None, paint=None, name='top', w=1.2, fur=.05):
    n = INT(OFF(b.T, t), slab(2, *z)); cuts = [ell((0, 3, 108), (neck[0], neck[1] + 8, 13))] + ([gap] if gap else []); return P_(name, SUB(n, *cuts, k=.6), paint or Paint(col, .15).fur(fur, 5), 'hips', .95, w)
def coat_skirt(b, col, trim=GOLD, zb=42, z0=74, gap=.42, flare=.016, t=1.2, tw=3.0, back=0.0, bone='skirt', wave=.035, paint=None):
    Rx, Ry = b.R + 2.4, b.R * b.sq + 2.6
    def f(P):
        a = ang(P); k = 1 + flare * (z0 - P[:, 2]) + wave * np.sin(a * 7) * (z0 - P[:, 2]) / 30; q = np.sqrt((P[:, 0] / Rx) ** 2 + (P[:, 1] / Ry) ** 2); d = np.abs(q - k) * (Rx + Ry) / 2 - t; bb = zb - back * cosine(a - np.pi, 1.5); return np.maximum(np.maximum(d, np.maximum(P[:, 2] - z0, bb - P[:, 2])), (gap - np.abs(a)) * Ry if gap > 0 else -9)
    m = 1 + flare * (z0 - zb + back) + wave * 2; n = Node(f, (-Rx * m - 2, -Ry * m - 2, zb - back - 1), (Rx * m + 2, Ry * m + 2, z0 + 1)); p = paint or Paint(col, .15).fur(.05, 5)
    if trim: p.fill(Node(lambda P: np.minimum(P[:, 2] - (zb - back * cosine(ang(P) - np.pi, 1.5)) - tw, (np.abs(ang(P)) - gap) * Ry * (1.15) - tw if gap > 0 else 9), [-INF] * 3, [INF] * 3), trim, .7)
    A0 = np.linspace(gap, 2 * np.pi - gap, 38) if gap > 0 else np.arange(40) * np.pi / 20
    def pt(a, v):
        aa = np.arctan2(np.sin(a), np.cos(a)); bb = zb - back * cosine(aa - np.pi, 1.5); z = z0 + (bb - z0) * v; k = 1 + flare * (z0 - z) + wave * np.sin(aa * 7) * (z0 - z) / 30; r = k / np.sqrt((np.sin(a) / Rx) ** 2 + (np.cos(a) / Ry) ** 2)
        N = np.c_[np.sin(a) / Rx, np.cos(a) / Ry, np.full(len(a), flare * .8)]; return np.c_[r * np.sin(a), r * np.cos(a), z], N / np.linalg.norm(N, axis=1, keepdims=True)
    S = sheet(pt, A0, np.linspace(0, 1, 7), gap <= 0, t * .8, .5); ip = Paint(p.base, .1); ip.L = [lambda P, N, C, A: (C * .74, A)]
    return P_('skirt', n, p, bone, 1.0, 1.6, keep=True, mesh=lambda: S[0], extra=[P_('skirtin', n, ip, bone, 1.0, .5, tex=.5, keep=True, mesh=lambda: S[1], ao=.45)])
def shorts(b, col, zb=42.5, hem=None, side=None, paint=None, r=13.4, flare=0):
    n = INT(U(ell((0, 0, 60), (b.R + .6, b.R * b.sq, 10.5)), MIR(chain([(9.6 * b.w, 0, 60), (13.9, .3, 44)], [11, r + flare])), k=6), slab(2, zb, 72), k=1.2); p = paint or Paint(col, .2).fur(.05, 5)
    if hem: p.fill(slab(2, zb - 3, zb + 3.2), hem)
    if side: p.fill(INT(MIR(slab(1, -2.4, 2.4)), half((-1, 0, 0), -9), slab(2, zb, 80)) if False else INT(slab(1, -2.4, 2.4), Node(lambda P: 9 - np.abs(P[:, 0]), [-INF] * 3, [INF] * 3)), side)
    return P_('shorts', n, p, 'shorts', 1.0, 1.0)
def pants(b, col, r=(12.0, 10.4, 9.0), z1=24, paint=None): return P_('pants', INT(U(ell((0, 0, 60), (b.R + .4, b.R * b.sq, 10.5)), MIR(chain([(10.5, 0, 58), LEGP(40), LEGP(z1 + 3)], r)), k=6), slab(2, z1, 72), k=1.0), paint or Paint(col, .15).fur(.05, 5), 'leg', 1.0, 1.2)
def belt(b, z=66, col='#7a4a22', w=2.6, buckle=GOLD, em=None, emc=GOLD, bw=5.2, bh=4.4, bg=BK, out=0.0, gem=None):
    R = b.R + .6 + out; L = [P_('belt', tor((0, 0, z), R, 1.6, None, b.sq + .02, w / 1.6), Paint(col, .35), 'hips', .8, .8)]; yf = R * (b.sq + .02)
    if gem: L += gem_plate(gem[0], gem[1], (0, yf + 1.4, z), 6.4)
    elif buckle:
        p = Paint(buckle, .85).fill(box((0, yf + 2, z), (bw - 1.5, 6, bh - 1.5), .8), bg)
        if em: p.decal(emblem(em, bh * 1.7, emc), (0, yf + 2, z), (bh * 2.2, bh * 2.2), amin=.3)
        L.append(P_('buckle', box((0, yf + 1.2, z), (bw, 1.9, bh), 1.0), p, 'hips', .7, .8))
    return L
_gk = [0]
def gem_plate(frame, gem, c, s=6, d=(0, 1, 0), bone='hips', mirror=False):
    rz = -np.degrees(np.arctan2(d[0], d[1])); q = [(0, s), (s * .82, 0), (0, -s), (-s * .82, 0)]; a = prism(q, 1.5, c, (0, 0, rz), .5, .6); g = prism([(x * .62, z * .62) for x, z in q], 2.2, c, (0, 0, rz), .4, 1.4); _gk[0] += 1; k = _gk[0]
    return [P_(f'gf{k}', MIR(a) if mirror else a, Paint(frame, .85), bone, .7, .5), P_(f'gem{k}', MIR(g) if mirror else g, Paint(gem, .98).grad(2, c[2] - s * .6, c[2] + s * .6, gem, '#ffffff', .55), bone, .65, .4)]
def cape(col, trim=None, em=None, emc=WH, zb=26, w0=17, w1=36, fur=False, z0=97, lining=None, ew=30, bone='cape', ragged=0.0):
    H = z0 - zb; D = Body.D; Y0 = max(18.2, D + 3.2); G = 13 + max(D - 15, 0) * 1.25
    def f(P):
        u = np.clip((z0 - P[:, 2]) / H, 0, 1); hw = w0 + (w1 - w0) * u ** .8; x = P[:, 0]; y0 = -(Y0 + G * u ** 1.1) + 7.5 * (x / hw) ** 2 * (1 - .35 * u) + 1.5 * np.sin(x * .33) * u; zz = zb + ragged * np.abs(((x / 7) % 2) - 1) * 6; d = (np.abs(P[:, 1] - y0) - 1.15) * .86; return np.maximum(d, np.maximum(np.abs(x) - hw, np.maximum(P[:, 2] - z0, zz - P[:, 2])))
    n = Node(f, (-w1 - 1, -(Y0 + G + 5), zb - 1), (w1 + 1, -8, z0 + 1)); p = Paint(col, .2).fur(.07, 7)
    if trim: p.fill(Node(lambda P: np.minimum(P[:, 2] - zb - 4.0 - ragged * 3, (w0 + (w1 - w0) * np.clip((z0 - P[:, 2]) / H, 0, 1) ** .8) - np.abs(P[:, 0]) - 3.2), [-INF] * 3, [INF] * 3), trim, None if fur else .7, w=1.2 if fur else .12)
    if lining: c_ = hexc(lining); p.L.append(lambda P, N, C, A: (np.where((N[:, 1] > .1)[:, None], c_, C), A))
    if em: p.decal(emblem(em, ew, emc), (0, -28, zb + H * .46), (ew * 1.3, ew * 1.3), d=(0, -1, 0), depth=26)
    def pt(s, v):
        z = z0 + (zb - z0) * v; hw = w0 + (w1 - w0) * v ** .8; x = s * hw; z = np.where(v > .99, zb + ragged * np.abs(((x / 7) % 2) - 1) * 6, z); y = -(Y0 + G * v ** 1.1) + 7.5 * s * s * (1 - .35 * v) + 1.5 * np.sin(x * .33) * v + (1.1 * noise(np.c_[x, 0 * x, z].astype(f32), 4, 3) - .5 if fur else 0)
        dx = (15 * s * (1 - .35 * v)) / hw + .5 * np.cos(x * .33) * v; N = np.c_[dx, -np.ones(len(s)), np.full(len(s), .16)]; return np.c_[x, y, z], N / np.linalg.norm(N, axis=1, keepdims=True)
    S = sheet(pt, np.linspace(-1, 1, 19 if ragged == 0 else 25), np.linspace(0, 1, 9), False, .9, .5); ip = Paint(lining or p.base, .1); ip.L = [lambda P, N, C, A: (C * .78, A)]
    return [P_('cape', n, p, bone, 1.0, 1.5, keep=True, mesh=lambda: S[0], extra=[P_('capein', n, ip, bone, 1.0, .5, tex=.5, keep=True, mesh=lambda: S[1], ao=.45)])]
def collar_fur(b, col=WH, z=98, R=17, r=6.4): return P_('collar', FURRY(tor((0, 0, z), R * b.w, r, (-8, 0, 0), .86, .85), 1.8, 4), Paint(col).fur(.14, 2.6), 'hips', 1.2, 1.4)
def scarf(col, tails=True, z=100, R=13.5, r=5.2, em=None, knit=None, front=False, w=1.0):
    p = Paint(col, .15).fur(.10, 5)
    if knit: p.L.append(lambda P, N, C, A: (C * (1 + .12 * np.sin(ang(P) * 34))[:, None], A)); p.L.append(lambda P, N, C, A: (np.where((np.sin(ang(P) * 6) > .55)[:, None], hexc(knit), C), A))
    L = [P_('scarf', U(tor((0, 0, z), R * w, r, (-10, 0, 0), .92, .9), tor((0, 1.5, z - 5), (R + 1.4) * w, r * .82, (-16, 0, 0), .92, .9), k=1.5), p, 'hips', .95, 1.2)]
    if front: L.append(P_('scarffront', prism([(-13, 5), (13, 5), (0, -17)], 1.6, (0, 17, z - 7), (12, 0, 0), 1.0, 2.0), Paint(col, .15).fur(.08, 5) if not em else Paint(col, .15).decal(emblem(em[0], 8, em[1]), (0, 20, z - 9), (10.4, 10.4)), 'hips', .9, .6))
    if tails:
        tp = Paint(col, .15).fur(.10, 6)
        if em: tp.decal(emblem(em[0], 10, em[1]), (0, -52, z + 1), (13, 13), d=(0, 0, 1), up=(0, 1, 0), depth=16, amin=-.5) 
        if knit: tp.L.append(lambda P, N, C, A: (np.where((((P[:, 1] / 9) % 1) < .32)[:, None], hexc(knit), C), A))
        L.append(P_('scarftail', U(ribbon([(3, -14, z - 1), (9, -32, z + 3), (13, -52, z - 2), (22, -74, z + 5)], [4.5, 8.5, 9.5, 6.0], 1.3, (1, 0, -.6)), ribbon([(-2, -14, z - 2), (-3, -30, z - 4), (-7, -48, z - 9), (-5, -64, z - 7)], [4.2, 7.2, 8.2, 4.5], 1.3, (1, 0, .5))), tp, 'scarf', .95, 1.3, hide=.6))
    return L
def epaulettes(col=GOLD): return P_('epaul', U(MIR(XF(cyl((0, 0, 0), 8.2, 1.8, 1.2, sq=.95), (0, 0, 0), A(-1, 8.2), (0, 24, 0))), MIR(U(*[chain([np.array(A(-1, 7)) + np.array([np.cos(q) * 7.4, np.sin(q) * 7.6, -np.cos(q) * 3.0]), np.array(A(5, 7)) + np.array([np.cos(q) * 8.4, np.sin(q) * 8.4, -np.cos(q) * 3.4])], 1.5) for q in np.linspace(-1.9, 1.9, 9)]))), Paint(col, .7), 'armu', .8, 1.1)
def pauldrons(col, trim=GOLD, s=1.0, em=None, emc=WH, gem=None):
    c = np.array(A(1, 3)); n = INT(ell(c, (12.6 * s, 12.4 * s, 11 * s), (0, 18, 0)), plane(-.25, 0, -1, -(c[2] - 3.5) - .25 * c[0])); p = Paint(col, .75); e = ell(c, (12.6 * s, 12.4 * s, 11 * s), (0, 18, 0)); p.fill(MIR(plane(.25, 0, 1, c[2] - .3 + .25 * c[0])), trim, .85)
    if em: p.decal(emblem(em, 11, emc), tuple(c + np.array([9, 0, 7])), (14.3, 14.3), d=(.75, 0, .66), mirror=True, depth=9)
    L = [P_('pauldron', MIR(n), p, 'armu', .9, 1.2)]
    if gem: L += gem_plate(trim, gem, tuple(c + np.array([12.5 * s, 0, 2])), 5, (1, 0, 0), 'armu', True)
    return L
def chestplate(b, col, trim=GOLD, gem=None, t=3.0, z=(70, 98), lines=True):
    n = SUB(INT(OFF(b.T, t), slab(2, *z), k=1), ell((0, 3, 106), (13, 18, 12)), MIR(ell((29 * b.w, 0, 99), (12, 40, 16))), k=1); p = Paint(col, .8).fill(slab(2, z[0] - 1, z[0] + 2.6), trim, .85).line(ell((0, 3, 106), (14, 40, 13.4)), 2.2, trim, .85)
    if lines: p.line(slab(0, -.2, .2), .5, '#1a1a2a', k=.5).line(slab(2, 82, 82.3), .5, '#1a1a2a', k=.5)
    L = [P_('plate', n, p, 'hips', .95, 1.3)]
    if gem: L += gem_plate(trim, gem, (0, (b.R * b.sq) + 2.6, 86), 8)
    return L
def kneepads(col, trim=None): p = Paint(col, .7); (p.line(MIR(ell((14.6, 9, 36), (6.4, 20, 7))), 1.2, trim, .8) if trim else 0); return P_('knees', MIR(ell((14.5, 4.6, 36), (8.2, 6.2, 9.0))), p, 'shin', .85, .8)
def backpack(col=WH, trim='#3a6ae0', lights=None, z=82, straps=True, tanks=False, b=None):
    y = -(b.R * b.sq if b else 14) - 7
    if tanks: n = MIR(chain([(7.5, y, z - 12), (7.5, y, z + 12)], 7.4)); p = Paint(col, .85).fill(slab(2, z - 4, z), trim).fill(slab(2, z + 12, z + 30), SILV)
    else:
        n = box((0, y, z), (15, 7.2, 17), 4.5); p = Paint(col, .5).fill(slab(2, z + 7, z + 9.6), trim).line(box((0, y - 7, z - 5), (9, 5, 6.5), 2), 1.2, trim)
        if lights: p.decal(emblem(lights[0], 12, lights[1]), (0, y - 7, z - 5), (15.6, 15.6), d=(0, -1, 0), gloss=lights[2] if len(lights) > 2 else None)
    L = [P_('pack', n, p, 'hips', 1.0, 1.0)]
    if straps: L.append(P_('straps', INT(SHELL(OFF(b.T if b else torso(), 4.6), 1.3), MIR(slab(0, 9, 13.6)), slab(2, 66, 104)), Paint(trim, .3), 'hips', .9, .7))
    return L
def skirt(b, col, trim=GOLD, zb=44, wave=.10, flare=.034): return coat_skirt(b, col, trim, zb, 70, 0, flare, 1.3, 3.0, 0, 'skirt', wave)
def spacesuit(b, main=WH, acc='#2f6ae8', em=('star', '#ffd23a'), glove=None, boot_=None, pack=True, light='#3ad0ff'):
    R = Paint(main, .45); L = [top(b, main, 3.6, (58, 102), (10, 8), None, Paint(main, .45).fill(slab(2, 64, 66.6), acc).decal(emblem(em[0], 11, em[1]), (-8.5, 22, 91), (14.3, 14.3)).fill(box((6.5, 24, 82), (6.2, 12, 4.8), 1.2), '#26304a').fill(MIR(box((9.0, 24, 83.5), (1.2, 14, 1.2), .3)), light, GLOW).fill(box((5, 24, 79.6), (1.2, 14, 1.0), .3), '#ff5a4a', GLOW), 'top', 1.3)]
    ring = lambda ts, rule, rr: P_('rings' + rule, U(*[cuff(t - 1.6, t + 1.6, rr, 1.2) for t in ts]), Paint(acc, .6), rule, .8, .6)
    L += [sleeves(main, (10.4, 9.6, 9.4), UA + FA - 2, Paint(main, .45).line(MIR(XF(slab(2, -.2, .2), (0, 0, 0), A(UA), ARMROT)), .6, '#b8c0d4')), ring([9], 'armu', 11.0), cuffs(acc, UA + FA - 5, UA + FA, 10, .4), hands(glove or main, 1.06, .4), pants(b, main, (13.4, 11.4, 10.4), 22, Paint(main, .45).fill(slab(2, 37, 40), acc))]
    L += boots(boot_ or main, '#8a94ac', acc, 27, None, None, None, 1.4, None, .5, '#6a7288')
    L.append(P_('neckring', tor((0, 0, 103), 14.5, 3.0, None, .95, 1.0), Paint(acc, .7), 'hips', .8, .6))
    if pack: L += backpack(main, acc, (em[0], light, GLOW), b=b, straps=False)
    return L
def parka(b, main, fur=WH, trim=None, em=None, belt_=None, glove=None, bootc=None, zb=50, scarf_=None, pantsc=None):
    p = Paint(main, .15).fur(.07, 6).line(slab(0, -.2, .2), .9, trim or fur, k=.8)
    if em: p.decal(emblem(em[0], 13, em[1]), (0, -17, 86), (17, 17), d=(0, -1, 0)).decal(emblem(em[0], 9, em[1]), (9, 17, 88), (11.7, 11.7))
    L = [top(b, main, 3.4, (60, 100), (9, 8), None, p), coat_skirt(b, main, None, zb, 72, 0, .013, 1.6), P_('hemfur', FURRY(tor((0, 0, zb), (b.R + 2.4) * (1 + .013 * (72 - zb)), 3.6, None, b.sq + .02, 1.1), 1.4, 3.6), Paint(fur).fur(.14, 2.6), 'skirt', 1.1, 1.1), sleeves(main, (10.4, 9.6, 9.6)), cuffs(fur, UA + FA - 7, UA + FA, 9.8, .6, fur=True), hands(glove or main, 1.0, .3), pants(b, pantsc or '#2a3a6a')]
    L += boots(bootc or main, '#5a4632', fur, 30, None, em, fur, 1.6)
    if belt_: L += belt(b, 68, belt_, 2.6, GOLD, out=3.0)
    if scarf_: L += scarf(scarf_[0], True, 101, 14.5, 5.4, None, scarf_[1] if len(scarf_) > 1 else None)
    else: L.append(collar_fur(b, fur))
    return L
def royal(b, main, shirt='#fff4d8', trim=GOLD, gem='#ff2a3a', glove=None, bootc=None, capec=None, em=('crown', GOLD), erm=True, pantsc=None, skirt_=False):
    L = [top(b, main, 2.6, (62, 100), (10, 10), None, Paint(main, .4).line(slab(0, -.2, .2), 1.6, trim, .8).line(MIR(ell((0, 40, 84), (13, 60, 13))), 1.2, trim, .8).fur(.05, 5)), sleeves(main, (10.2, 9.4, 9.2)), cuffs(trim, line=main), hands(glove or WH, 1.0, .3)]
    L += [skirt(b, main, trim)] if skirt_ else [coat_skirt(b, main, trim, 46, 72, .5), pants(b, pantsc or shirt)]
    L += belt(b, 67, trim, 2.8, None, gem=(trim, gem), out=1.6) + boots(bootc or main, '#7a4a22', trim, 32, trim) + pauldrons(trim, main) + cape(capec or main, WH if erm else trim, em[0] if em else None, em[1] if em else WH, fur=False)
    if erm: L.append(collar_fur(b, WH))
    return L
