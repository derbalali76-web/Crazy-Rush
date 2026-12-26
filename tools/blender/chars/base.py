"""الهيكل المشترك (مفاصل + أوزان) وقطع الجسم المشتركة بين الشخصيات."""
import numpy as np
from engine import *
from art import *

# ---- المفاصل (سم). L = الجانب -x (الوجه نحو +y)
AN = np.radians(23); AD = np.array([np.sin(AN), 0, -np.cos(AN)]); SH = np.array([22.5, 0, 94.]); UA, FA = 21.0, 21.0
EL, WR = SH + AD * UA, SH + AD * (UA + FA)
HDZ = -5.0           # الرأس جالس على الكتفين
CH = {'tail': ('hips', [(0, -15, 62), (0, -34, 56), (0, -54, 62), (0, -70, 84)]), 'hair': ('head', [(0, -30, 150 + HDZ), (0, -50, 146 + HDZ), (0, -70, 140 + HDZ), (0, -90, 132 + HDZ)]),
      'scarf': ('hips', [(0, -16, 98), (0, -34, 97), (0, -54, 95), (0, -74, 94)]), 'cape': ('hips', [(0, -17, 97), (0, -22, 78), (0, -27, 58), (0, -33, 34)])}
BONES = {'root': (None, (0, 0, 0), (0, 0, 10)), 'hips': ('root', (0, 0, 60), (0, 0, 98)), 'head': ('hips', (0, 0, 102), (0, 0, 171))}
for s, d in (('L', -1), ('R', 1)):
    m = np.array([d, 1, 1])
    BONES['arm.' + s] = ('hips', tuple(SH * m), tuple(EL * m)); BONES['forearm.' + s] = ('arm.' + s, tuple(EL * m), tuple(WR * m))
    BONES['thigh.' + s] = ('hips', (13. * d, 0, 58), (14.5 * d, 0, 34)); BONES['shin.' + s] = ('thigh.' + s, (14.5 * d, 0, 34), (15. * d, 0, 9))
    BONES['ear.' + s] = ('head', (22. * d, 0, 166 + HDZ), (32. * d, 0, 200 + HDZ)); BONES['wing.' + s] = ('hips', (7. * d, -15, 88), (50. * d, -24, 104))
for g, (par, pts) in CH.items():
    for i in range(3): BONES[f'{g}.{i + 1}'] = (par if i == 0 else f'{g}.{i}', pts[i], pts[i + 1])
BONES['jaw'] = ('head', (0, 6, 126 + HDZ), (0, 26, 120 + HDZ))
for s, d in (('L', -1), ('R', 1)):          # عظام الوجه: مواضعها هنا شكلية، والمركز الحقيقي لكل شخصية في FaceData.gd
    for n, x, z in (('lip', 9, 127), ('eye', 15, 143), ('lid', 15, 150), ('brow', 15, 158)): BONES[f'{n}.{s}'] = ('head', (x * d, 26, z + HDZ), (x * d, 34, z + HDZ))
NAMES = list(BONES); IX = {n: i for i, n in enumerate(NAMES)}
ss = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))


FACE_W = {}
def weightfn(rule, P):
    n = len(P); x, y, z = P.T; L = x < 0; W = {}
    def both(b, w): W[b + '.L'] = np.where(L, w, 0); W[b + '.R'] = np.where(L, 0, w)
    Q = np.c_[np.abs(x), y, z]; t = (Q - SH) @ AD
    if rule in ('hips', 'head', 'jaw'): W[rule] = np.ones(n)
    elif rule == 'face':
        P0 = (P - np.array([0, 0, HDZ], f32)).astype(f32)
        j, c = (FACE_W['m'].jaw(P0), FACE_W['m'].corner(P0)) if FACE_W.get('m') else (np.zeros(n), np.zeros(n)); W['jaw'] = j * (1 - c); both('lip', c); W['head'] = 1 - W['jaw'] - c
    elif rule in ('eye', 'brow'): both(rule, np.ones(n))
    elif rule == 'lidtip': both('lid', np.ones(n))
    elif rule == 'lid': w = FACE_W['lid']((P - np.array([0, 0, HDZ], f32)).astype(f32)); both('lid', w); W['head'] = 1 - w
    elif rule == 'arm': f = ss(UA - 6, UA + 6, t); both('forearm', f); both('arm', 1 - f)
    elif rule == 'sleeve':          # كم متصل بالجذع
        f = ss(UA - 6, UA + 6, t); a = ss(-6, 7, t); both('forearm', f); both('arm', (1 - f) * a); W['hips'] = (1 - f) * (1 - a)
    elif rule in ('forearm', 'shin', 'thigh', 'armu'): both({'armu': 'arm'}.get(rule, rule), np.ones(n))
    elif rule == 'leg': k = 1 - ss(28, 41, z); h = ss(52, 66, z); both('shin', k); both('thigh', (1 - k) * (1 - h)); W['hips'] = (1 - k) * h
    elif rule == 'shorts': h = ss(50, 64, z); k = .5 + .5 * ss(0, 7, np.abs(x)); q = 1 - h; W['thigh.L'] = np.where(L, q * k, q * (1 - k)); W['thigh.R'] = np.where(L, q * (1 - k), q * k); W['hips'] = h
    elif rule == 'skirt': h = ss(50, 67, z); k = .5 + .5 * ss(0, 7, np.abs(x)); q = (1 - h) * .92; W['thigh.L'] = np.where(L, q * k, q * (1 - k)); W['thigh.R'] = np.where(L, q * (1 - k), q * k); W['hips'] = 1 - q
    elif rule == 'ear': f = ss(158 + HDZ, 178 + HDZ, z); both('ear', f); W['head'] = 1 - f
    elif rule == 'earall': both('ear', np.ones(n))
    elif rule == 'wing': f = ss(8, 22, np.abs(x)); both('wing', f); W['hips'] = 1 - f
    elif rule in CH:
        q = CH[rule][1]; c = z if rule == 'cape' else y; sg = -1; k = 2 if rule == 'cape' else 1
        s2 = ss(q[1][k] + 7, q[1][k] - 7, c) if False else 1 - ss(q[1][k] - 7, q[1][k] + 7, c); s3 = 1 - ss(q[2][k] - 7, q[2][k] + 7, c)
        W[rule + '.3'] = s3; W[rule + '.2'] = s2 * (1 - s3); W[rule + '.1'] = (1 - s2) * (1 - s3)
        if rule in ('cape',): a = 1 - ss(90, 98, z); 
        else: a = 1 - ss(q[0][1] - 1, q[0][1] + 7, y)
        for b in list(W): W[b] = W[b] * a
        W[CH[rule][0]] = 1 - a
    else: raise KeyError(rule)
    M = np.zeros((n, len(NAMES)), f32)
    for b, w in W.items(): M[:, IX[b]] += w
    top = np.argsort(-M, 1)[:, :4]; w = np.take_along_axis(M, top, 1); w[w < .012] = 0; w /= w.sum(1, keepdims=True); return top, w


# ---- مواضع مساعدة
def A(t, out=0, fwd=0):          # نقطة على الذراع اليمنى (+x) على بعد t من الكتف؛ out للخارج
    p = SH + AD * t + np.array([np.cos(AN), 0, np.sin(AN)]) * out; return (p[0], p[1] + fwd, p[2])
ARMROT = (0, -np.degrees(AN), 0)
FC = A(UA + FA + 8.5)            # مركز القبضة
def LEGP(z): return (13 + (58 - z) / 49 * 2, 0, z)


def torso(w=1.0, d=.82, waist=14.0, chest=16.5, hip=15.5, top=93, k=1.0):
    return U(chain([(0, 0, 63), (0, 0, 76), (0, 0, top - 6)], [hip * w, waist * w, chest * w], flat=((0, 1, 0), d)), MIR(ell((16.5 * w, 0, top - 1), (8 * w, 8, 7.5))), ell((0, 0, 101), (8.5, 8, 9)), k=8)


def arm_shape(r0=6.6, r1=5.6, r2=5.4, end=UA + FA + 2): return MIR(chain([A(1), A(UA), A(end)], [r0, r1, r2]))


def fist(s=1.0, fingers=True, thumb=True):
    """قبضة مغلقة بأصابع واضحة (الجهة اليمنى)، بإحداثيات محلية ثم تُدار مع الذراع."""
    n = [ell((0, 0, -.5), (7.0, 8.2, 7.6))]
    if fingers:
        for y in (-5.8, -2.0, 1.8, 5.5): n.append(chain([(4.2, y, -3.2), (4.0, y, -7.4), (-1.2, y, -8.6), (-4.6, y, -5.0)], [2.45, 2.65, 2.5, 2.1]))
    if thumb: n.append(chain([(1.0, 7.0, 3.5), (-2.6, 9.4, -1.5), (-6.2, 7.0, -4.2)], [2.7, 2.9, 2.5]))
    return MIR(XF(U(*n, k=.7), (0, 0, 0), FC, ARMROT, s))


def cuff(t0, t1, r, rr=1.2, flare=0.0):
    c = (np.array(A(t0)) + np.array(A(t1))) / 2; return MIR(cyl(c, r + flare, abs(t1 - t0) / 2, rr, (0, -np.degrees(AN), 0), R1=r))


def boxing_glove(s=1.0):
    n = U(ell((0, 1, -4), (10.5, 11.5, 11.5)), ell((1.5, 0, -10), (9.5, 11.5, 8)), k=5); th = U(ell((-6.0, 10.0, -3), (4.6, 4.6, 8), (14, 0, -20)), k=1)
    return MIR(XF(U(n, th, k=2.0), (0, 0, 0), np.array(FC) + AD * 1.5, ARMROT, s))


def sneaker(high=26, s=1.0):
    """حذاء رياضي كبير: (الجزء العلوي، النعل، الرباط)."""
    cx = 15.5
    up = U(chain([(cx, -7, 12), (cx, 5, 12.5), (cx + .6, 17, 10.5)], [10.2, 10.6, 10.8]), chain([(cx, -5.5, 14), (cx - .3, -4, high)], [9.2, 8.4]), k=6)
    up = INT(up, slab(2, 5.0, high + 1.5), k=1.0)
    so = INT(chain([(cx, -8.5, 3), (cx, 5, 3), (cx + .8, 19, 4)], [11.4, 12.2, 12.9]), slab(2, 0.2, 7.6), k=1.4)
    lc = U(*[curve([(cx - 6.5 + i * .4, 9.5 - i * 4.6, 17.2 + i * 2.6), (cx, 11.8 - i * 4.4, 20.6 + i * 2.9), (cx + 6.5 - i * .4, 9.5 - i * 4.6, 17.2 + i * 2.6)], [1.25, 1.45, 1.25], 6) for i in range(3)])
    tg = box((cx, 3.2, 25), (4.2, 2.0, 6.2), 1.8, (-32, 0, 0))
    return MIR(up), MIR(so), MIR(lc), MIR(tg)


def boot(high=34, flare=1.5, toe=1.0):
    cx = 15.2; up = U(chain([(cx, -6, 11), (cx, 6, 11.5), (cx + .5, 17 * toe, 10)], [9.8, 10.3, 10.2]), chain([(cx, -4, 14), (cx - .3, -2.5, high)], [8.6, 8.4 + flare]), k=6); up = INT(up, slab(2, 4.0, high + 1), k=1.0)
    so = INT(chain([(cx, -7.5, 3), (cx, 5, 3), (cx + .6, 18.5 * toe, 3.5)], [10.8, 11.6, 11.9]), slab(2, 0.2, 6.2), k=1.2); return MIR(up), MIR(so)


def sole_paint(c='#ffffff', tread='#c9cfdf', edge=None):
    p = Paint(c, .2); t = hexc(tread)
    def f(P, N, C, A):
        m = (N[:, 2] < -.6); s = (np.abs(((P[:, 1] + .35 * np.abs(np.abs(P[:, 0]) - 15.5)) % 5.0) - 2.5) < .75) & (np.abs(np.abs(P[:, 0]) - 15.6) < 9.0); C = C.copy(); C[m & s] = t; return C, A
    p.L.append(f)
    if edge: p.line(half((0, 0, 1), 5.0), 1.1, edge)
    return p


def shoe_paint(col, toe=None, star=None, starcol='#ffffff', trim=None, heel=None, kind='star', panel=None):
    p = Paint(col, .35)
    if panel: p.fill(INT(slab(1, -3, 9), slab(2, 0, 19)), panel)
    if toe: p.fill(half((0, -1, .18), -15.6), toe, w=.1).line(half((0, -1, .18), -15.6), .5, '#00000030'[:7], k=.25)
    if heel: p.fill(half((0, 1, 0), -11.5), heel)
    if trim: p.fill(slab(2, 25, 60), trim)
    if star: p.decal(emblem(kind, 11, starcol), (25, -2.5, 14.5), (14.3, 14.3), d=(1, 0, .12), mirror=True, depth=9); p.decal(emblem(kind, 8, starcol), (6, -2.5, 14.5), (10, 10), d=(-1, 0, .12), mirror=True, depth=9)
    return p


# ---- رؤوس
HC = np.array([0, 0, 143.])
def kid_head(jaw=1.0): return U(ell((0, 0, 145), (36, 33, 32)), ell((0, 5, 127), (26 * jaw, 25, 17)), ell((0, 33.2, 134.5), (2.8, 3.2, 2.4)), k=12)
def kid_ears(): return MIR(SUB(ell((36.5, -3, 137), (5.2, 4.4, 8.4), (0, 0, -16)), ell((40.5, .5, 137), (3.0, 2.6, 5.2), (0, 0, -16)), k=1.0))
def kid_skin(sk, blush='#ff8a6a'):
    p = Paint(sk, .18).grad(2, 108, 122, '#e08a50', sk, .30)
    if blush:
        for s in (-1, 1): p.fill(ell((s * 25, 26, 131), (7, 9, 4.5)), blush, w=3.0) if False else p.L.append((lambda s: (lambda P, N, C, A: (C + (hexc(blush) - C) * (np.exp(-(((P[:, 0] - s * 23) / 7) ** 2 + ((P[:, 2] - 130) / 4.5) ** 2)) * (P[:, 1] > 8) * .42)[:, None], A)))(s))
    return p
FACE = ((0, 0, 140), 40, 36, 2.5)          # منطقة الوجه: كثافة نسيج أعلى
def face_decal(p, img, z=140, y=22, gl=.72, depth=30): return p.decal(img, (0, y, z), (img.shape[1] / 12, img.shape[0] / 12), amin=.05, depth=depth, gloss=gl)


def hair_spikes(rows, c=(0, -2, 146), r=(37.5, 35.5, 34.5)):
    """rows: (سمت بالدرجات 0=أمام +90=يمين، ارتفاع، طول، نصف قطر، (dx,dy,dz) ميل إضافي)."""
    c, r = np.array(c), np.array(r); out = []
    for az, el, ln, rad, (bx, by, bz) in rows:
        a, e = np.radians(az), np.radians(el); n = np.array([np.sin(a) * np.cos(e), np.cos(a) * np.cos(e), np.sin(e)]); p = c + n * r; d = n + np.array([bx, by, bz]); d /= np.linalg.norm(d); out.append(spike(p - n * rad * .8, p + d * ln, rad, bend=n * rad * .55, n=8))
    return out


def headband(z=153, R=37.6, y0=-.5, w=4.2, sq=.93, tilt=-5):
    """عصابة ملتصقة بالجمجمة نفسها (لا حلقة تطفو حولها)."""
    sk = ell((0, 0, 145), (36 + R - 35.0, 33 + R - 35.0, 32 + R - 35.0)); n = np.array([0, -np.sin(np.radians(tilt)), np.cos(np.radians(tilt))], f32)
    return INT(sk, Node(lambda P: np.abs((P - np.array([0, y0, z], f32)) @ n) - w, [-INF] * 3, [INF] * 3), k=1.6)


def ribbon(pts, w, t=1.0, ax=(1, 0, 0)): return curve(pts, w, 14, flat=(ax, t / max(w)))
