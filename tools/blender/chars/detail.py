"""تفاصيل السطح المرسومة في النسيج: طيّات القماش، خصل الشعر والفرو، حراشف، تجاعيد الجلد والخياطة. كل نوع = ارتفاع h(P) بالسنتيمتر، ويُحسب منه ضوء مائل من أعلى اليسار."""
import numpy as np
from engine import noise, hexc, f32
HD = -5.0
L0 = np.array([.52, .14, .84], f32); L0 /= np.linalg.norm(L0)
AN = np.radians(23); AD = np.array([np.sin(AN), 0, -np.cos(AN)], f32); SH = np.array([22.5, 0, 94.], f32); UA = FA = 21.
ss = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))
g = lambda x, c, w: np.exp(-((x - c) / w) ** 2)
def fold(ph, p=1.6): return (.5 + .5 * np.sin(ph)) ** p          # قمم ناعمة وقيعان ضيقة
def warp(P, s=8, seed=3): return noise(P, s, seed) * 6.28
def crumple(P, s=9, seed=5): return 1 - np.abs(2 * noise(P, s, seed) - 1)
def ang(P): return np.arctan2(P[:, 0], P[:, 1])


def h_sleeve(P):
    Q = np.c_[np.abs(P[:, 0]), P[:, 1:]].astype(f32) - SH; t = Q @ AD; w = warp(P, 7); e = .55 * g(t, UA, 6.5) + .5 * g(t, UA + FA - 9, 5) + .35 * g(t, 5, 5) + .10
    return 1.5 * e * fold(t * 1.05 + w * .55 + Q[:, 1] * .16) + .55 * crumple(P)
def h_leg(P):
    x, y, z = P.T; w = warp(P, 7); e = .60 * g(z, 37, 7) + .45 * g(z, 54, 6) + .55 * g(z, 28, 3.6) + .10; return 1.5 * e * fold(z * .98 + w * .6 + np.abs(np.abs(x) - 14) * .18 - y * .10) + .55 * crumple(P)
def h_top(P):
    x, y, z = P.T; a = ang(P); w = warp(P, 9); pl = g(z, 66, 8) * fold(a * 11 + w * .5 + z * .06); ax = np.abs(x); d = g(ax, 15, 6) * g(z, 87, 9) * fold((z * .75 - ax * .8) * 1.15 + w * .45); return 1.1 * pl + 1.2 * d + .60 * crumple(P, 10)
def h_skirt(P):
    a = ang(P); w = warp(P, 14); return (1.0 + 3.2 * ss(74, 50, P[:, 2])) * fold(a * 10 + w * .34, 1.3) + .5 * crumple(P, 9)
def h_shorts(P):
    x, y, z = P.T; w = warp(P, 7); return 1.1 * g(z, 57, 6) * fold((z + np.abs(x) * .5) * 1.1 + w * .5) + .9 * g(z, 47, 5) * fold(np.arctan2(np.abs(x) - 14, y) * 6 + w * .3) + .30 * crumple(P)
def h_cape(P):
    x, y, z = P.T; w = warp(P * np.array([1, 1, .35], f32), 9); return 1.9 * ss(97, 62, z) * fold(x * .46 + w * .36 + 1.2, 1.3) + .8 * ss(80, 95, z) * fold(x * 1.1 + w * .3) + .25 * crumple(P, 11)
def h_scarf(P): return 1.0 * fold(P[:, 2] * 1.15 + ang(P) * 2.0 + warp(P, 8) * .5) + .25 * crumple(P, 6)
def h_ribbon(P): return 1.0 * fold((P[:, 0] + P[:, 2] * .35) * .95 + warp(P * np.array([1, .3, 1], f32), 8) * .4, 1.3) + .22 * crumple(P, 8)
def h_hood(P):
    x, y, z = P.T; w = warp(P, 9); return 1.2 * g(z, 114, 9) * fold(ang(P) * 13 + w * .5) + 1.0 * g(y, -14, 13) * fold(z * .75 + np.abs(x) * .3 + w * .5) + .6 * crumple(P, 11)
def h_cone(P): z = P[:, 2]; w = warp(P, 9); return 1.7 * ss(166, 178, z) * fold(z * .62 - P[:, 1] * .25 + ang(P) * .8 + w * .45, 1.3) + .3 * crumple(P, 9)
def h_felt(P): return .6 * crumple(P, 10) + .16 * noise(P, 1.5, 7)
def h_plain(P): return .55 * crumple(P, 9)
def h_leather(P):
    x, y, z = P.T; w = warp(P, 6); return .9 * g(z, 21, 5) * ss(-6, 4, y) * fold(z * 1.75 + np.abs(np.abs(x) - 15) * .25 + w * .4) + .5 * g(y, 11, 3.4) * ss(8, 13, z) * fold(y * 2.3 + w * .3) + .12 * crumple(P, 6)
def h_grain(P): return .16 * crumple(P, 5) + .06 * noise(P, 1.2, 4)
def _pol(P, c, R):
    q = P - np.array(c, f32); r = np.hypot(q[:, 0], q[:, 2]) + 1e-3; return q, r, q[:, 0] / r * R, q[:, 2] / r * R
def tuft(s): s = s % 1.0; return ss(0, .30, s) * (1 - ss(.30, 1.0, s))          # حافة خصلة ناعمة ثم انحدار
def h_furhead(P):          # الفرو ينساب من الأنف إلى الخلف
    q, r, u, v = _pol(P, (0, 0, 138 + HD), 26); m = ss(7, 19, r); y = q[:, 1]; S = np.c_[u, v, y * .16].astype(f32); st = noise(S, 2.0, 2); row = -y / 8.5 + 1.6 * noise(np.c_[u, v, y * .02].astype(f32), 5.5, 9); 
    return m * (1.0 * st + 1.0 * tuft(row))
def h_fur(P): return .85 * noise(P, 2.8, 2) + .30 * noise(P, 1.4, 6)
def furdir(d, sc=2.2, amp=.85, row=9.0, ra=.6):
    d = np.array(d, f32); d /= np.linalg.norm(d)
    def f(P):
        t = P @ d; Q = (P - t[:, None] * d * .86).astype(f32); return amp * noise(Q, sc, 2) + ra * 1.6 * tuft(-t / row + 1.5 * noise((P - t[:, None] * d).astype(f32), 6, 9))
    return f
def h_hair(P):
    q = P - np.array([0, -4, 146 + HD], f32); r = np.linalg.norm(q, axis=1, keepdims=True) + 1e-3; n = q / r * 34; return 1.6 * noise(n.astype(f32), 3.4, 1) + .5 * noise(n.astype(f32), 1.7, 8)
def h_scales(P):
    a = noise(P, 4.2, 12); return .95 * ss(.36, .62, a) + .12 * noise(P, 1.6, 3)
def h_feather(P):
    q = P - np.array([0, -14, 92], f32); a = np.arctan2(q[:, 2], np.abs(q[:, 0]) + 2); return .55 * noise(np.c_[a * 34, np.abs(q[:, 0]) * .10, q[:, 1] * .3].astype(f32), 2.2, 4) + .30 * fold(a * 26)

KIND = {}
def _k(f, amt, *names):
    for n in names: KIND[n] = (f, amt)
_k(h_sleeve, 1.0, 'sleeves'); _k(h_leg, 1.0, 'pants'); _k(h_top, 1.0, 'top', 'capelet', 'scol'); _k(h_skirt, 1.0, 'skirt', 'skirtin'); _k(h_shorts, 1.0, 'shorts'); _k(h_cape, 1.0, 'cape', 'capein'); _k(h_scarf, 1.0, 'scarf', 'hoodb')
_k(h_ribbon, 1.0, 'scarftail', 'tails', 'bandtails', 'sashtails', 'sash', 'scarffront', 'knotk'); _k(h_hood, 1.0, 'hood'); _k(h_cone, 1.0, 'hatcone'); _k(h_felt, 1.0, 'hatbrim', 'hatdome', 'sailor', 'roll', 'wetcap'); _k(h_plain, 1.0, 'cap', 'band', 'hatband', 'straps', 'pack', 'socks', 'ankle', 'ankw', 'cufft', 'puff')
_k(h_leather, 1.0, 'shoes'); _k(h_grain, 1.0, 'gloves', 'belt', 'bag', 'bagstrap', 'bagstrapb', 'cuffs', 'tongue')
_k(h_fur, .9, 'collar', 'bootfur', 'hemfur', 'furring', 'flaps', 'pom', 'hoodrim', 'cuffur', 'bearskin', 'whood'); _k(h_hair, 1.0, 'hair', 'mane', 'plume', 'dmane'); _k(furdir((0, .94, .35), 2.6, .95, 14, .25), 1.0, 'hairback', 'pony'); _k(h_feather, 1.0, 'wings', 'bootwing', 'feather')
_k(h_furhead, .9, 'tufts', 'ftuft')
FURRY = {'fox': 1.0, 'bibo': .75, 'arthur': .95, 'kung': .55, 'batboot': .45}


def kind(cid, p):
    if cid == 'robo' and p.name not in ('cape', 'capein', 'plume', 'pack'): return None
    if cid in FURRY:
        a = FURRY[cid]
        if p.name == 'head': return h_furhead, a
        if p.name in ('jaw',): return h_furhead, a * .6
        if p.name == 'tail': return (furdir((0, -.80, .60), 2.4, .95, 11, .8), a) if cid == 'fox' else (h_fur, .9)
        if p.name in ('ears', 'earm', 'earf', 'pears', 'wears', 'whears', 'hears'): return furdir((.2, -.2, .95), 2.2, .5, 9, .25), a
        if p.name in ('arms', 'hands'): return furdir((.39, 0, -.92), 2.2, .6, 9, .3) if False else h_fur, a * .55
        if p.name in ('legs', 'torso'): return furdir((0, 0, -1), 2.2, .55, 9, .35), a * .8
    if cid == 'dino' and p.name in ('head', 'torso', 'arms', 'legs', 'tail', 'hands'): return h_scales, 1.0
    return KIND.get(p.name)


def stitch(P, C, d, along, k=.5, per=1.9):
    m = np.clip(1.4 - np.abs(d) / .22, 0, 1) * np.clip((.36 - np.abs((along / per) % 1 - .5)) * 8, 0, 1); lum = (C * np.array([.3, .59, .11], f32)).sum(1, keepdims=True)
    t = np.where(lum > .55, C * .62, C + (1 - C) * .55); return C + (t - C) * (m * k)[:, None]


def apply(cid, p, P, N, C, A):
    K = kind(cid, p)
    if K is None: return C
    f, amt = K; Lt = L0 - (N @ L0)[:, None] * N; e = .35; h0 = f(P); dl = -(f((P + e * Lt).astype(f32)) - h0) / e * amt
    mask = np.clip((A - .47) / .03, 0, 1)          # لا شيء على المشع
    if p.name in ('head', 'jaw') : mask = mask * np.clip((A - .80) / .06, 0, 1)          # العينان والفم مرسومة بلمعة
    dl = np.clip(dl, -.55, .55) * mask; cav = np.clip((h0.mean() - h0) / (h0.std() + 1e-3) * .5, 0, 1) * mask * min(1, amt)
    lum = (C * np.array([.3, .59, .11], f32)).sum(1, keepdims=True); shade = np.clip(lum + (C - lum) * 1.22, 0, 1) * np.array([.52, .46, .60], f32); s = (np.clip(-dl, 0, 1) * 1.15 + cav * .13)[:, None] * (1 - .5 * ss(.62, .92, lum) * (K[0] in (h_leg, h_sleeve, h_top, h_shorts))); C = C + (shade - C) * np.clip(s, 0, .75)
    C = C + (1 - C) * (np.clip(dl, 0, 1) * .42)[:, None] * (.35 + .65 * lum)
    x, y, z = P.T; ax = np.abs(x)
    if p.name == 'shoes' and cid != 'robo': C = stitch(P, C, z - 10.2 - .02 * np.abs(y), np.arctan2(y - 4, (ax - 15.4) * 1.5) * 12, .55)
    if p.name == 'belt': C = stitch(P, C, np.abs((z - z.mean())) - 1.7, ang(P) * 17, .5, 1.7)
    if p.name in ('bag', 'pack'): C = stitch(P, C, np.minimum(np.abs(z - z.max() + 2.2), np.abs(z - z.min() - 2.2)), x + y, .5)
    if p.name == 'pants': C = stitch(P, C, y + 1.0, z, .35)
    if p.name == 'cape': C = C
    return C
