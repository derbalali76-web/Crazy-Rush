"""عناصر حلبة «الغابة» المجسمة (منمذجة هنا، مستوحاة من صورتها في شاشة المسارات): فطر وردي عملاق مضيء، أدغال فيروزية، جسور وفوانيس.
التشغيل: python3 forest_kit.py [اسم...]"""
import sys, os, math, numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../valley"))
import valley_kit as K
from valley_kit import M, hx, mix, box, tube, blob, rock, lathe, post, leaves
K.OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/forest"); rs = np.random.default_rng
G0, G1, G2 = hx("0f5a4a"), hx("22945a"), hx("86d860"); B = (hx("4a2f2a"), hx("7d5238"), hx("b07e50")); WD = (hx("5a3420"), hx("96602f"), hx("cc9450")); STN = (hx("3c4a58"), hx("66788a"), hx("98aab4"))
PK = (hx("a01c78"), hx("ee3fa4"), hx("ff8ed0")); BL = (hx("1c5ab4"), hx("35b0e8"), hx("9af0ff")); CR = (hx("9a74a8"), hx("d9bcdc"), hx("fff2fa")); GO = hx("ffcf5a")
def cap(m, c, R, H, col, gill, seed=0, spots=11, n=20):
    """قبعة فطر: حافة ملفوفة، خياشيم مضيئة تحتها، ونقاط فاتحة"""
    c = np.array(c, float); prof = [(.16 * R, -.02 * H), (.62 * R, .02 * H), (.95 * R, -.10 * H), (1.03 * R, .04 * H), (1.0 * R, .20 * H), (.86 * R, .50 * H), (.60 * R, .79 * H), (.30 * R, .96 * H), (.01, 1.0 * H)]
    lathe(m, prof, n, [gill * .8, gill * 1.25, gill, col[0], col[1] * .9, col[1], col[1] * 1.1, mix(col[1], col[2], .5), mix(col[1], col[2], .6)], c)
    for k in range(24 if n > 12 else 0): t = k * 6.2832 / 24; d = np.array([math.cos(t), math.sin(t), 0]); s = np.array([-d[1], d[0], 0]) * .035 * R; m.add([c + d * .2 * R - s + [0, 0, -.03 * H], c + d * .2 * R + s + [0, 0, -.03 * H], c + d * .92 * R + s + [0, 0, -.12 * H], c + d * .92 * R - s + [0, 0, -.12 * H]], [[3, 2, 1, 0], [0, 1, 2, 3]], gill * 1.5)
    q = rs(seed)
    for k in range(spots):
        t = k * 2.4 + q.uniform(-.2, .2); u = .20 + .62 * ((k + .5) / spots) ** .7; r = np.interp(u, [.0, .30, .60, .86, 1.0], [0.01, .30, .60, .86, 1.0]) * R; z = np.interp(r / R, [0, .30, .60, .86, 1.0], [1, .96, .79, .50, .20]) * H
        nn = np.array([math.cos(t) * r / R * 1.1, math.sin(t) * r / R * 1.1, .75]); nn /= np.linalg.norm(nn); p = c + [r * math.cos(t), r * math.sin(t), z]; a = np.cross(nn, [0, 0, 1.]) if abs(nn[2]) < .99 else np.array([1., 0, 0]); a /= np.linalg.norm(a); b = np.cross(nn, a); rr = R * q.uniform(.07, .14)
        m.add([p + nn * .05 * R] + [p + (a * math.cos(w) + b * math.sin(w)) * rr - nn * .01 * R for w in np.linspace(0, 6.2832, 10)[:-1]], [[0, 1 + (i + 1) % 9, 1 + i][::-1] for i in range(9)] + [[0, 1 + (i + 1) % 9, 1 + i] for i in range(9)], CR[2])
def stalk(m, P, r): tube(m, P, r, 12, CR, rough=.04, cap=False)
def shroom_g(seed, H=9., R=4.6, col=PK, k=2, n=20):
    m = M(); K.R = rs(seed); q = rs(seed)
    for i in range(k):
        s = 1. if i == 0 else q.uniform(.34, .5); t = i * 2.5 + seed; o = np.array([math.cos(t), math.sin(t), 0]) * (0 if i == 0 else R * .62); b = q.uniform(-.5, .5)
        P = [o + [0, 0, -.6], o + [b * .3 * s, 0, H * .3 * s], o + [b * s, 0, H * .7 * s], o + [b * 1.2 * s, 0, H * s]]; stalk(m, P, [R * .27 * s, R * .19 * s, R * .15 * s, R * .19 * s]); cap(m, P[-1], R * s, R * .72 * s, col, mix(col[2], CR[2], .4), seed + i, (12 if i == 0 else 7) if n > 12 else 4, n if i == 0 else 11)
        lathe(m, [(R * .2 * s, 0), (R * .34 * s, -.12 * s), (R * .30 * s, -.3 * s)], 12, [CR[1], CR[0], CR[0]], P[2])
    return m
def bounce():
    """القبعة القافزة: سطحها عند z=0"""
    m = M(); K.R = rs(3); R = 2.55; H = 1.05; stalk(m, [[.3, .2, -18.], [.2, 0, -9.], [0, 0, -3.], [0, 0, -H - .02]], [1.1, .8, .55, .75]); cap(m, [0, 0, -H], R, H, (hx("c4581a"), hx("ff9a2e"), hx("ffe07a")), hx("fff0a0"), 5, 9, 22)
    lathe(m, [(R * 1.00, -.52), (R * 1.07, -.62), (R * 1.0, -.74)], 22, [hx("fff6c0")] * 3, [0, 0, -.12]); return m
def tree(seed, H=20., rt=1.3):
    """شجرة أدغال: جذع بجذور داعمة، لبلاب، وتاج من كتل ورق عريضة"""
    m = M(); K.R = rs(seed); q = rs(seed); b = q.uniform(-1., 1.); P = [np.array([b * math.sin(z / H * 2.2), .5 * math.sin(z * .3 + seed), z]) for z in np.linspace(-.8, H * .8, 7)]; tube(m, P, [rt * 1.5, rt * 1.05, rt * .9, rt * .8, rt * .7, rt * .6, rt * .4], 10, B, rough=.12)
    for k in range(6): t = k * 1.05 + q.uniform(-.2, .2); d = np.array([math.cos(t), math.sin(t), 0]); L = q.uniform(1.6, 2.8) * rt; tube(m, [d * rt * .7 + [0, 0, 2.4 * rt], d * rt * 1.4 + [0, 0, .9 * rt], d * (rt + L) + [0, 0, -.4]], [rt * .34, rt * .34, rt * .16], 6, B, cap=False)
    for k in range(7):
        t = k * 2.4 + seed; z = H * (.62 + .36 * (k / 6)); r = (3.6 - 1.5 * k / 6) * rt; c = P[-1] * [1, 1, 0] + np.array([math.cos(t) * r, math.sin(t) * r, z]); s = q.uniform(2.3, 3.2) * (1.15 - .3 * k / 6) * rt ** .5
        tube(m, [P[4], (P[4] + c) * .5 + [0, 0, .4], c], [rt * .28, rt * .2, .08], 5, B, cap=False); blob(m, c, s, 2, (1.2, 1.2, .62), .14, 1.3, (G0, G1, G2), .92, seed + k); leaves(m, c, s * 1.02, 34, .85, (1.2, 1.2, .62), (G0, G1, G2), .8, -.3, seed + k)
    for k in range(5): t = q.uniform(0, 6.28); r = q.uniform(1.5, 3.2) * rt; p = np.array([math.cos(t) * r, math.sin(t) * r, H * .66]); vine_(m, p, q.uniform(3, 6), seed + k)
    return m
def vine_(m, p, L, seed, rr=.05):
    q = rs(seed); n = 6; P = [np.array(p) + [q.uniform(-.12, .12) * i, q.uniform(-.12, .12) * i, -L * i / n] for i in range(n + 1)]; tube(m, P, [rr] * (n + 1), 4, (G0, G1 * .8, G1), rough=0)
    for i in range(1, n + 1):
        for j in range(2): t = q.uniform(0, 6.28); lf(m, P[i], t, .42, .30, .5, n=2)
def lf(m, p, t, L, w, dr, c=(G0, G1, G2), a=.85, n=5):
    """ورقة عريضة منحنية"""
    d = np.array([math.cos(t), math.sin(t), 0]); s = np.array([-d[1], d[0], 0]); V = []; C = []; A = []
    for k in range(n + 1): u = k / n; o = np.array(p) + d * L * u + [0, 0, L * (dr * u - (dr + .75) * u * u * .8)]; ww = w * math.sin(math.pi * min(.06 + u * .96, 1)) ** .8; V += [o - s * ww + [0, 0, ww * .3], o, o + s * ww + [0, 0, ww * .3]]; g = mix(c[0], c[2], .25 + .6 * u); C += [g, g * 1.3, g]; A += [1 - (1 - a) * u] * 3
    F = [[k * 3 + j, k * 3 + j + 1, k * 3 + j + 4, k * 3 + j + 3] for k in range(n) for j in range(2)]; m.add(V, F + [f[::-1] for f in F], np.array(C), np.array(A))
def plant(seed, n=9, L=1.9, c=(G0, G1, G2)):
    m = M(); q = rs(seed)
    for k in range(n): lf(m, [0, 0, .05], k * 2.4 + q.uniform(-.3, .3), L * q.uniform(.7, 1.1), L * .24, q.uniform(1.0, 2.1), c, .75)
    return m
def flower(seed, col):
    m = M(); q = rs(seed)
    for k in range(6): lf(m, [0, 0, .05], k * 1.05 + .4, 1.5, .28, 1.1, (G0, G1, G2), .8)
    for r, L, dr in ((0, 1.35, 1.7), (.35, 1.1, 2.6), (.7, .8, 4.)):
        for k in range(6): lf(m, [0, 0, .25 + r * .4], k * 1.047 + r * 3, L, .24, dr, col, .8)
    blob(m, [0, 0, .95], .22, 1, (1, 1, 1.4), 0., 1., (GO * .7, GO, GO * 1.2)); return m
def boat():
    """قارب ورقة: مقدمة مرفوعة وعرق وسطي، سطحه عند z=0.16، المقدمة نحو −Y"""
    m = M(); n = 12; V = []; C = []; w0 = .98; L = 1.75
    for k in range(n + 1):
        u = k / n; y = L * (1 - 2 * u); w = w0 * math.sin(math.pi * (.05 + .93 * u)) ** .62 * (1 - .12 * u); up = .55 * max(0, (u - .62) / .38) ** 2 + .22 * max(0, (.25 - u) / .25) ** 2
        for j, f in enumerate((-1, -.72, 0, .72, 1)): V.append([w * f, y, .14 + up + (.36 if abs(f) == 1 else .02 if abs(f) > .5 else .05)]); g = mix(G1, G2, .35 + .45 * u); C.append(g * (1.25 if j == 2 else .8 if j in (0, 4) else 1.))
    F = [[k * 5 + j, k * 5 + j + 1, k * 5 + j + 6, k * 5 + j + 5] for k in range(n) for j in range(4)]; m.add(V, F, np.array(C)); m.add([[a, b, c - .10] for a, b, c in V], [f[::-1] for f in F], np.array(C) * .7)
    tube(m, [[0, L * .95, .3], [0, L * 1.18, .55], [.12, L * 1.36, 1.0]], [.07, .055, .04], 6, (G1, G2, G2), rough=0); return m
def ring(span=7.3, H=7.0, depth=1.3, seed=2):
    """قوس نفق حجري بلبلاب ومصباحين فيروزيين (الأصل على الأرض)"""
    m = M(); q = rs(seed); n = 13
    for i in range(n): a = math.pi * (i + .5) / n; r = 1.; x = -math.cos(a) * (span + .5); z = 1.2 + math.sin(a) * (H - .4); rock(m, [x, 0, z], [1.9, depth, 1.55], seed * 9 + i, 5, .07, .22, -0., col=STN); 
    for sg in (-1, 1): rock(m, [sg * (span + .5), 0, .4], [2., depth * 1.1, 2.4], 50 + sg, 5, .07, .2, 0, col=STN)
    for k in range(7): a = q.uniform(.5, 2.6); vine_(m, [-math.cos(a) * (span - .3), -.6 * depth, 1.2 + math.sin(a) * (H - 1.3)], q.uniform(.8, 1.8), k)
    for k in range(9): a = q.uniform(.2, 2.9); lf(m, [-math.cos(a) * (span - .1), -.62 * depth, 1.4 + math.sin(a) * (H - .8)], q.uniform(3.6, 5.8), .9, .3, .6, n=3)
    return m
def root():
    """جذر عملاق يتقوس فوق الطريق"""
    m = M(); K.R = rs(9)
    for o, r, h in ((-.5, .62, 8.2), (.5, .45, 7.4), (0, .34, 9.0)): P = [[math.cos(a) * 9.2 * (1 + .03 * o), o + .5 * math.sin(a * 5 + o), h * math.sin(a) - .7] for a in np.linspace(0, math.pi, 13)]; tube(m, P, [r * (1.5 - .8 * math.sin(a)) for a in np.linspace(0, math.pi, 13)], 8, B, rough=.12)
    q = rs(4)
    for k in range(9): a = q.uniform(.5, 2.6); vine_(m, [math.cos(a) * 9, q.uniform(-.4, .4), 8. * math.sin(a) - .7], q.uniform(1., 2.2) , k)
    for k in range(5): a = q.uniform(.5, 2.6); cap(m, [math.cos(a) * 9, .2, 8.6 * math.sin(a) - .5], .5, .35, PK, PK[2], k, 5, 10)
    return m
def house():
    """بيت فطر بباب ونوافذ مضيئة"""
    m = M(); K.R = rs(5); lathe(m, [(2.3, -.4), (2.1, .5), (1.75, 2.2), (1.7, 3.4)], 18, [CR[0], CR[1], CR[1], CR[0]]); cap(m, [0, 0, 3.1], 3.7, 2.9, PK, mix(PK[2], CR[2], .4), 8, 13, 24)
    def at(t, z, r): d = np.array([math.cos(t), math.sin(t), 0]); return d * r + [0, 0, z], d
    p, d = at(-math.pi / 2, .95, 2.02); box(m, p, [1.15, .2, 2.0], WD[0]); box(m, p + d * .08, [.9, .2, 1.75], WD[2])
    for t, z in ((-2.55, 1.9), (-.55, 1.9), (1.2, 1.9), (2.6, 1.7)):
        p, d = at(t, z, 1.86); s = np.array([-d[1], d[0], 0]); u = np.array([0, 0, 1.])
        for rr, dz, c in ((.55, .02, WD[0]), (.42, .07, GO * 1.6)): m.add([p + d * dz] + [p + d * dz + (s * math.cos(a) + u * math.sin(a)) * rr for a in np.linspace(0, 6.2832, 13)[:-1]], [[0, 1 + i, 1 + (i + 1) % 12] for i in range(12)], c)
    tube(m, [[1.6, .3, 5.0], [1.8, .3, 6.6]], [.34, .30], 8, STN); return m
def sign():
    m = M(); K.R = rs(6); post(m, [0, 0, -.4], 3.8, .2, WD); 
    for sg, z, c in ((-1, 2.9, hx("2f86e8")), (1, 2.15, hx("ff7a1e"))):
        V = [[0, .3], [1.5, .3], [1.5, .52], [2.2, 0], [1.5, -.52], [1.5, -.3], [0, -.3]]
        for q, y, cc in ((1.0, -.24, WD[1]), (.78, -.30, c)): W = [[sg * ((x - .9) * q + .9 - .15), y, z + v * q] for x, v in V]; m.add(W + [[a, b + .1, e] for a, b, e in W], [list(range(7))[::sg], [13, 12, 11, 10, 9, 8, 7][::sg]] + [[i, (i + 1) % 7, 7 + (i + 1) % 7, 7 + i][::-sg] for i in range(7)], cc)
    return m
def hvine(): m = M(); vine_(m, [0, 0, 0], 9.5, 7, .09); vine_(m, [.05, 0, 0], 8.6, 9, .06); return m
def whirl():
    m = M(); n = 40
    for arm in range(3):
        V = []; C = []
        for k in range(n + 1): u = k / n; a = arm * 2.094 + u * 5.2; r = 1.75 * (1 - u * .86); w = .16 * (1 - u) + .05; d = np.array([math.cos(a), math.sin(a), 0]); V += [d * (r - w) + [0, 0, .05 - .22 * u], d * (r + w) + [0, 0, .06 - .22 * u]]; C += [hx("d8fbff"), hx("8fe4f6")]
        F = [[k * 2, k * 2 + 1, k * 2 + 3, k * 2 + 2] for k in range(n)]; m.add(V, F + [f[::-1] for f in F], np.array(C))
    return m
KIT = {"f_shroom_a": (lambda: shroom_g(1), 40), "f_shroom_b": (lambda: shroom_g(2, 6., 3.2, PK, 3), 40), "f_shroom_c": (lambda: shroom_g(4, 12., 3.4, BL, 2), 40), "f_shroom_d": (lambda: shroom_g(6, 1.5, .85, PK, 3, 11), 40), "f_shroom_e": (lambda: shroom_g(8, 1.3, .7, BL, 3, 11), 40), "f_cap": (bounce, 40),
 "f_tree_a": (lambda: tree(1), 50), "f_tree_b": (lambda: tree(5, 25., 1.6), 50), "f_plant_a": (lambda: plant(1), 60), "f_plant_b": (lambda: plant(2, 7, 2.7), 60), "f_flower_a": (lambda: flower(1, PK), 60), "f_flower_b": (lambda: flower(2, (hx("6a2cc0"), hx("a85cff"), hx("e0b0ff"))), 60),
 "f_boat": (boat, 60), "f_ring": (ring, 34), "f_root": (root, 45), "f_house": (house, 40), "f_sign": (sign, 34), "f_hvine": (hvine, 60), "f_whirl": (whirl, 60)}
if __name__ == "__main__":
    os.makedirs(K.OUT, exist_ok=True)
    for n in sys.argv[1:] or list(KIT): f, an = KIT[n]; K.export(n, f(), an, 2.6, 0 if n in ("f_whirl", "f_boat", "f_cap") else .45)
