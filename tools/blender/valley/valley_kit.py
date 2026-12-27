"""عناصر وادي الشلالات المجسمة (كلها منمذجة هنا، بلا ملفات خارجية). ألوان رأسية + تظليل محيطي مخبوز. الأمتار، Z لأعلى، الواجهة -Y.
لون الرأس A: 1 ثابت، أقل من ذلك = يتمايل بالريح.  التشغيل: python3 valley_kit.py [اسم...]"""
import bpy, bmesh, numpy as np, math, sys, os
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/valley"); R = np.random.default_rng(5)
def hx(h): return np.array([(int(h[i:i + 2], 16) / 255) ** 1.55 for i in (0, 2, 4)])
mix = lambda a, b, t: a + (b - a) * t
BARK, BARK_D, BARK_L = hx("8a5a34"), hx("56341f"), hx("b07a48"); LEAF_D, LEAF, LEAF_L = hx("3a8026"), hx("6cb42f"), hx("b4dc48"); PINE_D, PINE, PINE_L = hx("174f38"), hx("257a48"), hx("55a852")
ROCK_D, ROCK, ROCK_L = hx("4e5058"), hx("85868c"), hx("b9b5ab"); MOSS_D, MOSS, MOSS_L = hx("3f7a24"), hx("6bab2f"), hx("a6d044")
WOOD_D, WOOD, WOOD_L = hx("6b3f22"), hx("a3672f"), hx("cf9350"); ROPE = hx("c9a262"); STONE = hx("a09a8c")
class M:
    """شبكة تراكمية: رؤوس، أوجه، ألوان (r,g,b,a) لكل رأس"""
    def __init__(s): s.v, s.f, s.c = [], [], []
    def add(s, v, f, c, a=1.):
        o = len(s.v); v = np.asarray(v, float); c = np.asarray(c, float)
        if c.ndim == 1: c = np.repeat(c[None, :3], len(v), 0)
        s.v += v.tolist(); s.f += [[i + o for i in q] for q in f]; s.c += np.c_[c[:, :3], np.broadcast_to(a, len(v))].tolist(); return s
def bm_arrays(bm): bm.verts.ensure_lookup_table(); bm.verts.index_update(); return np.array([v.co[:] for v in bm.verts]), [[v.index for v in f.verts] for f in bm.faces], np.array([f.normal[:] for f in bm.faces])
def grad(v, lo, mid, hi, z0=None, z1=None, j=.06):
    z = v[:, 2]; z0 = z.min() if z0 is None else z0; z1 = z.max() if z1 is None else z1; t = np.clip((z - z0) / max(z1 - z0, 1e-6), 0, 1)[:, None]
    c = np.where(t < .5, mix(lo, mid, t * 2), mix(mid, hi, t * 2 - 1)); return c * (1 + R.uniform(-j, j, len(v))[:, None])
def tube(m, pts, rad, n=8, col=(BARK_D, BARK, BARK_L), a=1., rough=.10, flare=None, cap=True):
    global R
    if LO:   # نسخة بعيدة: نفس تسلسل العشوائية كي تتطابق مواضع التاج مع النسخة القريبة
        R0 = R; R0.uniform(size=2 * len(pts) * n); R = np.random.default_rng(1); n = max(4, n // 2)
        try: return _tube(m, pts, rad, n, col, a, rough, flare, cap)
        finally: R = R0
    return _tube(m, pts, rad, n, col, a, rough, flare, cap)
LO = False
def _tube(m, pts, rad, n, col, a, rough, flare, cap):
    pts = np.array(pts, float); K = len(pts); V = []; up = np.array([0, 0, 1.]); prev = None
    for i in range(K):
        d = pts[min(i + 1, K - 1)] - pts[max(i - 1, 0)]; d /= np.linalg.norm(d); u = np.cross(d, up if abs(d[2]) < .9 else [1, 0, 0]) if prev is None else prev - d * (prev @ d); u /= np.linalg.norm(u); prev = u; w = np.cross(d, u)
        for k in range(n):
            t = 2 * math.pi * k / n; r = rad[i] * (1 + rough * math.sin(3 * t + i) + rough * R.uniform(-.5, .5))
            if flare and i < 2: r *= 1 + flare * (1 - i / 2) * max(0, math.cos(5 * t / 2 * 2)) 
            V.append(pts[i] + (u * math.cos(t) + w * math.sin(t)) * r)
    F = [[i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k] for i in range(K - 1) for k in range(n)]
    if cap: F += [list(range(n))[::-1], [(K - 1) * n + k for k in range(n)]]
    V = np.array(V); t = np.array([math.sin(3 * 2 * math.pi * (i % n) / n + i // n) for i in range(len(V))])[:, None] * .5 + .5; c = mix(col[0], col[2], t) * .5 + col[1] * .5
    m.add(V, F, c * (1 + R.uniform(-.1, .1, len(V))[:, None]), a); return m
def blob(m, ctr, r, sub=2, squash=(1, 1, .85), amp=.16, fr=1.6, col=(LEAF_D, LEAF, LEAF_L), a=1., seed=0, dark=1.):
    if LO: sub = 1
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1); v, f, _ = bm_arrays(bm); bm.free(); nrm = v.copy()
    d = np.array([noise.noise(Vector(p * fr) + Vector((seed * 7.3, seed * 3.1, seed))) for p in v]); v = v * (1 + amp * d * 2)[:, None] * r * np.array(squash) + np.array(ctr)
    m.add(v, f, grad(v, *col) * dark, a); return v, nrm
def leaves(m, ctr, r, n, size, squash=(1, 1, .85), col=(LEAF_D, LEAF, LEAF_L), a=.7, zlo=-.55, seed=0):
    """أوراق حقيقية (معيّن مطوي، مثلثان) تغطي الكتلة كالقرميد: بلا شفافية"""
    g = (1 + 5 ** .5) / 2
    if LO: n = int(n * .24); size *= 1.75
    for i in range(n):
        z = 1 - (i + .5) / n * (1 - zlo); t = 2 * math.pi * i / g + seed; q = math.sqrt(max(0, 1 - z * z)); d = np.array([q * math.cos(t), q * math.sin(t), z]); d += R.normal(0, .06, 3); d /= np.linalg.norm(d)
        p = np.array(ctr) + d * r * np.array(squash) * R.uniform(.93, 1.06); down = np.array([0, 0, -1.]) - d * -d[2]; down = down / (np.linalg.norm(down) + 1e-6) if abs(d[2]) < .97 else np.array([math.cos(t), math.sin(t), 0]); side = np.cross(d, down)
        ax = down * .75 + d * .55 + side * R.uniform(-.5, .5); ax /= np.linalg.norm(ax); side = np.cross(ax, d); side /= np.linalg.norm(side); s = size * R.uniform(.75, 1.25); up = np.cross(side, ax)
        V = [p - ax * s * .25, p + ax * s * .35 + side * s * .42 - up * s * .06, p + ax * s * 1.0 - up * s * .10, p + ax * s * .35 - side * s * .42 - up * s * .06]
        h = np.clip((d[2] + .5) / 1.5, 0, 1) + R.uniform(-.18, .18); b = mix(col[0], col[1], min(h * 2, 1)) if h < .5 else mix(col[1], col[2], min(h * 2 - 1, 1)); m.add(V, [[0, 1, 2, 3]], np.array([b * .72, b, b * 1.18, b]), a)
def rock(m, ctr, size, seed=0, cuts=9, bevel=.10, moss=.0, yaw=0., top=None, col=(ROCK_D, ROCK, ROCK_L), seg=1):
    """كتلة محدبة مشذبة بمستويات عشوائية بحواف ناعمة؛ moss = نسبة غطاء الطحلب للأوجه العلوية"""
    r = np.random.default_rng(seed + 100); bm = bmesh.new(); bmesh.ops.create_cube(bm, size=2)
    for _ in range(cuts):
        n = r.normal(size=3); n[2] = abs(n[2]) * .7 - .1; n /= np.linalg.norm(n); d = r.uniform(.80, 1.08) * (abs(n).sum() ** .55); g = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=n * d, plane_no=n, clear_outer=True)
        e = [x for x in g["geom_cut"] if isinstance(x, bmesh.types.BMEdge)]
        if e: bmesh.ops.contextual_create(bm, geom=e)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.06); bmesh.ops.dissolve_limit(bm, angle_limit=.12, verts=bm.verts, edges=bm.edges)
    S = np.array(size) / 2
    for v in bm.verts: v.co = Vector(np.array(v.co) * S)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel * float(min(size)), segments=seg, profile=.6, affect="EDGES", clamp_overlap=True); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    v, f, _ = bm_arrays(bm); bm.normal_update(); nv = np.array([q.normal[:] for q in bm.verts]); bm.free(); c = grad(v, *col, j=.05); edge = .9 + .25 * np.clip(nv[:, 2], -.6, 1)
    c = c * edge[:, None]
    if moss: k = np.clip((nv[:, 2] - .55 + (moss - .5)) * 4 + r.uniform(-.3, .3, len(v)), 0, 1)[:, None]; c = mix(c, mix(MOSS, MOSS_L, r.uniform(0, 1, len(v))[:, None]), k)
    cs, sn = math.cos(yaw), math.sin(yaw); v = v @ np.array([[cs, sn, 0], [-sn, cs, 0], [0, 0, 1]]) + np.array(ctr); m.add(v, f, c); return v
def grasscap(m, ctr, w, d, h=.5, seed=0, drip=.7, n=18):
    """قبعة عشب تتدلى فوق حافة الصخر"""
    r = np.random.default_rng(seed); ang = np.linspace(0, 2 * math.pi, n, endpoint=False); e = np.array([[np.sign(math.cos(t)) * abs(math.cos(t)) ** .45 * w / 2, np.sign(math.sin(t)) * abs(math.sin(t)) ** .45 * d / 2] for t in ang]) * (1 + r.uniform(-.05, .08, n))[:, None]
    c0 = np.array(ctr); V = [np.r_[0, 0, h]]; C = [MOSS_L]
    for k, (s, z) in enumerate(((.62, h * .95), (.93, h * .55), (1.03, .0), (1.0, None))):
        for i in range(n): V.append(np.r_[e[i] * s, (z if z is not None else -drip * (r.uniform(.3, 1.) if i % 2 else r.uniform(.0, .35)))]); C.append([MOSS_L, MOSS_L * .9 + MOSS * .1, MOSS, MOSS_D][k])
    F = [[0, 1 + i, 1 + (i + 1) % n] for i in range(n)] + [[1 + k * n + i, 1 + (k + 1) * n + i, 1 + (k + 1) * n + (i + 1) % n, 1 + k * n + (i + 1) % n] for k in range(3) for i in range(n)]
    m.add(np.array(V) + c0, F, np.array(C) * (1 + r.uniform(-.08, .08, len(C))[:, None]))
def box(m, c, s, col, yaw=0., pitch=0., roll=0., bev=.06, grain=True):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts: v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2]))
    if bev: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bev * min(s) * 2, segments=1, affect="EDGES")
    v, f, _ = bm_arrays(bm); bm.free(); T = np.array(Matrix.Rotation(yaw, 3, "Z") @ Matrix.Rotation(pitch, 3, "X") @ Matrix.Rotation(roll, 3, "Y")); k = R.uniform(.88, 1.12)
    m.add(v @ T.T + np.array(c), f, np.array(col) * k * (1 + R.uniform(-.07, .07, len(v))[:, None]) if grain else np.array(col)); return m
def lathe(m, prof, n, col, ctr=(0, 0, 0), a=1.):
    V = []; C = []
    for (r, z), c in zip(prof, col):
        for k in range(n): t = 2 * math.pi * k / n; V.append([r * math.cos(t), r * math.sin(t), z]); C.append(c)
    K = len(prof); F = [[i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k] for i in range(K - 1) for k in range(n)]; m.add(np.array(V) + np.array(ctr), F, np.array(C), a)
# ================================================================ الأشجار
def tree(seed, H=13., rt=.95, lean=.8, clumps=9, spread=4.6, leaf=.95, per=58):
    global R; R = np.random.default_rng(seed); m = M(); ph = R.uniform(0, 6.28); top = H * .62
    P = [[lean * math.sin(z / top * 2.2 + ph) * z / top, lean * .7 * math.cos(z / top * 1.8 + ph) * z / top, z - .3] for z in np.linspace(0, top, 7)]; rad = [rt * (1.55 if i == 0 else 1.08 if i == 1 else 1 - .085 * i) for i in range(7)]
    tube(m, P, rad, 9, rough=.10)
    for k in range(6):   # جذور
        t = ph + k * 1.047 + R.uniform(-.25, .25); d = np.array([math.cos(t), math.sin(t), 0]); L = R.uniform(1.6, 2.5) * rt; tube(m, [d * rt * .5 + [0, 0, 1.5 * rt], d * rt * 1.25 + [0, 0, .62 * rt], d * (rt + L * .6) + [0, 0, .18], d * (rt + L) + [0, 0, -.25]], [rt * .52, rt * .42, rt * .27, rt * .1], 5, cap=False)
    E = np.array(P[-1]); C = []
    for k in range(clumps):
        t = ph + k * 2.4; q = 0 if k == 0 else spread * (.55 + .45 * (k % 3) / 2); z = H - 2.2 if k == 0 else top + R.uniform(-.6, 2.4) + (1.4 if k % 3 == 0 else 0); c = np.array([E[0] + q * math.cos(t), E[1] + q * math.sin(t), z]); r = R.uniform(2.1, 2.9) * (1.15 if k == 0 else 1) * spread / 4.6; C.append((c, r))
        if 0 < k < 7: s = np.array(P[4 if k % 2 else 5]); tube(m, [s, mix(s, c, .5) + [0, 0, .3], c], [rt * .38, rt * .26, rt * .12], 5, cap=False)
    for i, (c, r) in enumerate(C): blob(m, c, r * .93, 2, (1.12, 1.12, .78), .13, 1.5, (LEAF_D * .55, LEAF_D * .9, LEAF * .85), .75, seed + i); leaves(m, c, r, int(per * 1.35), leaf * 1.12, (1.12, 1.12, .80), a=.72, seed=i)
    for c, r in C[1:6]: hang(m, c + [R.uniform(-.5, .5) * r, R.uniform(-.5, .5) * r, -r * .55], R.uniform(1.4, 3.0))
    for i in (1, 3): p, q = C[i][0] - [0, 0, C[i][1] * .6], C[i + 1][0] - [0, 0, C[i + 1][1] * .6]; tube(m, [p, mix(p, q, .25) - [0, 0, 1.3], mix(p, q, .5) - [0, 0, 1.8], mix(p, q, .75) - [0, 0, 1.3], q], [.045] * 5, 4, (MOSS_D,) * 3, .7, cap=False)
    return m
def giant_tree():
    """الشجرة العملاقة في قلب اللولب: جذع مجوّف بنوافذ مضيئة، فطر رفّي، وتاج واسع فوق الطريق"""
    global R; R = np.random.default_rng(40); m = M(); Z = [0, 2, 5, 10, 17, 25, 33, 40]; rr = [9.2, 7.6, 6.6, 6.0, 5.6, 5.2, 4.8, 4.0]
    n = 26; V = []; C = []
    for z, r in zip(Z, rr):
        for k in range(n): t = 6.2832 * k / n; q = r * (1 + .11 * math.sin(t * 6 + z * .06) + .07 * math.sin(t * 11 + z * .1) + (.16 * math.cos(t * 5) if z < 3 else 0)); V.append([q * math.cos(t), q * math.sin(t), z - .6]); g = .5 + .5 * math.sin(t * 6 + z * .06); C.append(list(mix(BARK_D, BARK_L, .15 + .75 * g)))
    F = [[i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k] for i in range(len(Z) - 1) for k in range(n)]; m.add(V, F, np.array(C))
    for k in range(9): t = k * .698 + .2; d = np.array([math.cos(t), math.sin(t), 0]); L = R.uniform(4, 7); tube(m, [d * 5.5 + [0, 0, 5.5], d * 8.3 + [0, 0, 2.4], d * (9 + L * .5) + [0, 0, .7], d * (9 + L) + [0, 0, -.7]], [1.7, 1.5, 1.0, .4], 7, cap=False)
    glow = hx("ffcf6a")
    for k, (t, z) in enumerate([(.4, 8), (1.6, 13), (2.9, 9), (3.9, 16), (5.2, 12), (.9, 21), (2.3, 24), (4.6, 23), (5.8, 19)]):   # نوافذ مستديرة
        q = 5.9 if z < 14 else 5.45; d = np.array([math.cos(t), math.sin(t), 0]); s = np.array([-math.sin(t), math.cos(t), 0]); u = np.array([0, 0, 1.]); o = d * (q + .55) + u * z
        for rad, dz, col in ((1.25, 0, WOOD), (.95, .10, glow * 1.5)): m.add([o + d * dz] + [o + d * dz + (s * math.cos(a) + u * math.sin(a) * 1.15) * rad for a in np.linspace(0, 6.2832, 13)[:-1]], [[0, 1 + i, 1 + (i + 1) % 12] for i in range(12)], col)
        box(m, o + d * .16, [.10, .12, 2.1], WOOD_D, yaw=t); box(m, o + d * .16, [.10, 1.8, .12], WOOD_D, yaw=t)
    for k in range(10): t = R.uniform(0, 6.28); z = R.uniform(4, 27); q = 6.0 - z * .03; s = R.uniform(.9, 1.7); lathe(m, [(.01, -.15 * s), (.9 * s, -.05 * s), (1.0 * s, .12 * s), (.6 * s, .42 * s), (.01, .5 * s)], 9, [hx("f0dcb8") * .7, hx("f0dcb8"), hx("e07b2a"), hx("f09a3c"), hx("f7b050")], [q * math.cos(t), q * math.sin(t), z])
    B = []
    for k in range(11):
        t = k * 2.4; q = 0 if k == 0 else (9 + 9 * ((k * 7) % 5) / 4); z = 50 if k == 0 else 41 + (k * 5 % 4) * 2.2; c = np.array([q * math.cos(t), q * math.sin(t), z]); r = 9.5 if k == 0 else 7.2 - .1 * k; B.append((c, r)); s = np.array([0, 0, 34. + (k % 3) * 2])
        if k: tube(m, [s, mix(s, c, .5) + [0, 0, 1.2], c - [0, 0, 1]], [1.6, 1.1, .5], 6, cap=False)
    for i, (c, r) in enumerate(B): blob(m, c, r * .93, 2, (1.15, 1.15, .62), .13, 1.2, (LEAF_D * .55, LEAF_D * .9, LEAF * .85), .75, 60 + i); leaves(m, c, r, 120, 2.3, (1.15, 1.15, .66), a=.72, seed=i)
    for i in range(34): c, r = B[R.integers(1, len(B))]; a = R.uniform(0, 6.28); hang(m, c + [math.cos(a) * r * .7, math.sin(a) * r * .7, -r * .42], R.uniform(3, 8))
    return m
def pole(): m = M(); tube(m, [[0, 0, 0], [0, 0, .5], [0, 0, 1]], [1.05, 1, .95], 8, (WOOD_D, WOOD, WOOD), rough=.03); return m
# ================================================================ أدوات السباق (كرتونية أصلية)
def ball_(m, c, r, col, sub=2, sq=(1, 1, 1), a=1.): return blob(m, c, r, sub, sq, 0., 1., col, a)
def giftbox():
    m = M(); a, b = hx("2f8fe8"), hx("7cc8ff"); y = hx("ffd23a"); box(m, [0, 0, 0], [1.25, 1.25, 1.05], a, bev=.16, grain=False); box(m, [0, 0, .60], [1.42, 1.42, .30], b, bev=.12, grain=False)
    for s in ((.30, 1.46, 1.38), (1.46, .30, 1.38)): box(m, [0, 0, .10], list(s), y, bev=.05, grain=False)
    for sg in (-1, 1): tube(m, [[0, 0, .78], [sg * .28, 0, 1.12], [sg * .52, 0, 1.02], [sg * .40, 0, .80], [0, 0, .78]], [.10, .13, .13, .11, .08], 7, (y * .8, y, y * 1.1), rough=0)
    for sg in (-1, 1): star(m, [sg * .74, 0, -.02], .36, sg)
    return m
def coconut():
    global R; R = np.random.default_rng(2); m = M(); br = hx("8a5a34"); ball_(m, [0, 0, 0], .62, (br * .55, br, br * 1.25), 3, (1, 1, 1.08))
    for k in range(46): t = R.uniform(0, 6.28); z = R.uniform(-.9, .9); q = math.sqrt(1 - z * z); d = np.array([q * math.cos(t), q * math.sin(t), z]); tube(m, [d * .60, d * .70 + [0, 0, .05]], [.022, .006], 3, (br * 1.3,) * 3, cap=False)
    for t in (0, 2.09, 4.19): ball_(m, [.17 * math.cos(t), -.57, .20 + .17 * math.sin(t)], .085, (hx("2a1810"),) * 3, 1)
    return m
def bee():
    m = M(); y, k, w = hx("ffc928"), hx("2a2018"), hx("eaf6ff")
    prof = [(.01, -.42), (.16, -.34), (.27, -.18), (.30, 0), (.26, .16), (.17, .27)]; V0 = len(m.v); lathe(m, prof, 12, [k, y, k, y, k, y]); v = np.array(m.v); v = np.stack([v[:, 0], v[:, 2], v[:, 1]], 1); m.v = v.tolist(); m.f = [f[::-1] for f in m.f]
    ball_(m, [0, .40, .03], .21, (y * .8, y, y * 1.1), 2)
    for s in (-1, 1): ball_(m, [s * .11, .56, .09], .075, (w, w, w), 1); ball_(m, [s * .12, .62, .09], .04, (k, k, k), 1); tube(m, [[s * .08, .46, .2], [s * .16, .56, .40]], [.02, .035], 4, (k, k, k)); ball_(m, [s * .34, -.02, .30], .30, (w, w, w), 1, (1, .55, .12))
    return m
def wballoon():
    m = M(); b = hx("3fb4ff") * 1.7; lathe(m, [(.01, .62), (.30, .56), (.52, .34), (.60, .04), (.50, -.28), (.28, -.52), (.10, -.66), (.17, -.76), (.01, -.74)], 16, [b * 1.5, b * 1.4, b * 1.2, b, b * .85, b * .7, b * .6, b * .7, b * .6]); ball_(m, [-.24, -.40, .28], .11, (np.ones(3),) * 3, 1, (1, .4, 1.5)); return m
def stormcloud():
    m = M(); c = (hx("5a6688"), hx("8f9cc0"), hx("c6d0ea"))
    for p, r in (([0, 0, 0], .62), ([-.62, 0, -.08], .44), ([.62, .02, -.06], .47), ([-.28, .1, .32], .42), ([.32, -.05, .30], .40)): ball_(m, p, r, c, 2, (1.1, .85, .85))
    z = hx("ffe14a"); P = [(.10, -.35), (-.22, -.95), (.02, -.95), (-.12, -1.55), (.34, -.80), (.10, -.80), (.30, -.35)]
    for y, sg in ((-.10, 1), (.10, -1)): m.add([[x, y, q] for x, q in P], [[0, 1, 2, 5, 6][::sg], [2, 3, 4, 5][::sg]], z * 1.1)
    return m
def chili():
    m = M(); r = hx("e8261c"); g = hx("3f9a35"); tube(m, [[.34, 0, .62], [.30, 0, .30], [.16, 0, -.05], [-.10, 0, -.36], [-.42, 0, -.55], [-.66, 0, -.55]], [.20, .27, .26, .20, .11, .02], 12, (r * .8, r, r * 1.35), rough=0); ball_(m, [.35, 0, .64], .22, (g * .8, g, g * 1.2), 2, (1, 1, .5)); tube(m, [[.35, 0, .68], [.38, 0, .86], [.52, 0, .98]], [.07, .06, .05], 6, (g, g, g), rough=0); return m
def gum():
    m = M(); g = hx("ff6fb4"); lathe(m, [(1.0, 0), (.94, .10), (.62, .17), (.01, .20)], 20, [g * .62, g * .95, g, g * 1.1]); v = np.array(m.v); t = np.arctan2(v[:, 1], v[:, 0]); k = 1 + .17 * np.sin(t * 5) + .09 * np.sin(t * 3 + 1); v[:, 0] *= k; v[:, 1] *= k; m.v = v.tolist()
    for x, y, r in ((.15, .10, .40), (-.42, -.30, .22), (.45, -.38, .15)): ball_(m, [x, y, .16], r, (g * .85, g * 1.1, np.minimum(g * 1.5 + .12, 1)), 2, (1, 1, .85))
    for a, h in ((.6, .5), (2.7, .42), (4.4, .46)): d = np.array([math.cos(a), math.sin(a), 0]); tube(m, [d * .80 + [0, 0, .06], d * .62 + [0, 0, h * .6], d * .34 + [0, 0, h]], [.09, .045, .08], 7, (g * .9, g, g * 1.15), rough=0)
    return m
def bmush():
    m = M(); w, c = hx("fff0d8"), hx("ff3f6e"); lathe(m, [(.01, 0), (.40, 0), (.36, .16), (.33, .34)], 14, [w * .7, w * .75, w * .95, w])
    lathe(m, [(.30, .34), (.86, .30), (1.0, .40), (.97, .56), (.74, .80), (.38, .95), (.01, .99)], 20, [w * .6, w * .85, c * .75, c, c * 1.1, c * 1.2, c * 1.25])
    for a, e, r in ((0, .0, .20), (.5, .62, .17), (1.7, .60, .20), (2.9, .64, .16), (4.1, .60, .19), (5.3, .63, .15)): z = .97 if e == 0 else .74; ball_(m, [e * 1.12 * math.cos(a), e * 1.12 * math.sin(a), z], r, (w, w, np.ones(3)), 1, (1, 1, .45))
    return m
def melon():
    m = M(); n = 24; a, b = hx("2f9a35"), hx("9be04a"); K = 13; V = []; C = []
    for i in range(K):
        t = math.pi * i / (K - 1); r = .64 * max(math.sin(t), .01); x = -.74 * math.cos(t)
        for k in range(n): q = 2 * math.pi * k / n; V.append([x, r * math.cos(q), r * math.sin(q)]); C.append(a * .8 if (k + (i % 2) * .5) % 4 < 2 else b)
    m.add(np.array(V), [[i * n + k, (i + 1) * n + k, (i + 1) * n + (k + 1) % n, i * n + (k + 1) % n][::-1] for i in range(K - 1) for k in range(n)], np.array(C))
    g = hx("5a8a30"); tube(m, [[.70, 0, 0], [.86, 0, .06], [.93, 0, .20]], [.06, .045, .04], 6, (g, g, g), rough=0); return m
def tyre():
    m = M(); n = 28; k, h = hx("3a3f52"), hx("ffc428"); prof = [(.40, -.20), (.60, -.25), (.76, -.17), (.80, 0), (.76, .17), (.60, .25), (.40, .20), (.40, -.20)]
    lathe(m, prof, n, [h, k * 1.5, k, k * .7, k, k * 1.5, h, h])
    for i in range(14): t = 2 * math.pi * i / 14; box(m, [.79 * math.cos(t), .79 * math.sin(t), 0], [.10, .13, .34], k * 1.2, yaw=t, bev=.05, grain=False)
    v = np.array(m.v); m.v = np.stack([v[:, 2], v[:, 1], -v[:, 0]], 1).tolist(); return m      # المحور أفقي: يتدحرج إلى الأمام
def twister():
    m = M(); a, b = hx("c8762a"), hx("fff6dc"); n = 13
    for k in range(7):      # حلقات متراصة تتسع إلى أعلى وكل واحدة مائلة ومنزاحة
        u = k / 6; r = .17 + .78 * u ** 1.25; w = .10 + .10 * u; z = .10 + 1.75 * u; V = []; C = []; ox, oy = .10 * math.sin(k * 1.9), .10 * math.cos(k * 1.9)
        for i in range(n):
            t = 2 * math.pi * i / n
            for q in range(6): e = 2 * math.pi * q / 6; R_ = r + w * .9 * math.cos(e); zz = w * 1.15 * math.sin(e) + r * .22 * math.cos(t + k * 1.3); V.append([ox + R_ * math.cos(t), oy + R_ * math.sin(t), z + zz]); C.append(mix(a, b, .5 + .5 * math.sin(t * 2 + k * 1.1)) * (.92 + .16 * u))
        m.add(np.array(V), [[i * 6 + q, ((i + 1) % n) * 6 + q, ((i + 1) % n) * 6 + (q + 1) % 6, i * 6 + (q + 1) % 6] for i in range(n) for q in range(6)], np.array(C))
    lathe(m, [(.08, 0), (.26, .55), (.50, 1.15), (.86, 1.82), (.01, 1.72)], 14, [a * .6, a * .7, a * .8, a * .9, a * .55])
    for k in range(7): t = k * .9; ball_(m, [.46 * math.cos(t), .46 * math.sin(t), .08], .19, (a * .9, b, b), 2, (1, 1, .6))
    return m
def ashpuff():
    m = M(); c = (hx("4a4048"), hx("8a7c80"), hx("c8bcb8")); e = hx("ff7a2a")
    for p, r in (([0, 0, 0], .55), ([-.48, .05, -.05], .38), ([.48, 0, .02], .40), ([-.18, .1, .40], .38), ([.26, -.05, .36], .34), ([0, -.1, -.36], .36)): ball_(m, p, r, c, 2, (1, .9, .9))
    for x, y, z in ((-.3, -.46, .1), (.32, -.42, -.12), (.05, -.55, .28), (.55, -.3, .22), (-.55, -.25, -.16)): ball_(m, [x, y, z], .07, (e, e, e * 1.3), 1)
    return m
def icepatch():
    m = M(); a, w = hx("8fdcff"), np.ones(3); lathe(m, [(1.12, 0), (1.0, .07), (.80, .09), (.01, .09)], 22, [a * .75, w, a * 1.05, a * 1.25]); v = np.array(m.v); t = np.arctan2(v[:, 1], v[:, 0]); k = 1 + .10 * np.sin(t * 3 + .5) + .07 * np.sin(t * 7); v[:, 0] *= k; v[:, 1] *= k; m.v = v.tolist()
    for x, y, L, r in ((-.3, .1, .8, .7), (.15, -.25, .55, .7), (.42, .28, .40, .7)): box(m, [x, y, .10], [.07, L, .02], w, yaw=-r, bev=.02, grain=False)
    return m
def pine(seed, H=11., tiers=6, rb=2.9):
    global R; R = np.random.default_rng(seed); m = M(); tube(m, [[0, 0, -.3], [0, 0, H * .4], [0, 0, H * .8]], [.42, .30, .12], 7)
    for k in range(tiers):
        u = k / (tiers - 1); z = 1.6 + (H - 3.0) * u; r = rb * (1 - .78 * u) ; h = 2.5 * (1 - .35 * u); n = 13 - k; ph = R.uniform(0, 6)
        V = [[0, 0, z + h]]; C = [PINE_L]; 
        for i in range(n * 2):
            t = ph + math.pi * i / n; tip = i % 2 == 0; q = r * (R.uniform(.98, 1.14) if tip else .66); V.append([q * math.cos(t), q * math.sin(t), z + (-.38 if tip else .28) * (1 - .3 * u) + R.uniform(-.1, .1)]); C.append(PINE_L * .95 if tip else PINE * .8)
        for i in range(n * 2): t = ph + math.pi * i / n; q = r * .42; V.append([q * math.cos(t), q * math.sin(t), z + h * .42]); C.append(PINE)
        N = n * 2; F = [[0, 1 + N + i, 1 + N + (i + 1) % N] for i in range(N)] + [[1 + N + i, 1 + i, 1 + (i + 1) % N, 1 + N + (i + 1) % N] for i in range(N)]; V.append([0, 0, z + .35]); C.append(PINE_D * .5); F += [[len(V) - 1, 1 + (i + 1) % N, 1 + i] for i in range(N)]
        m.add(np.array(V), F, np.array(C) * (1 + R.uniform(-.08, .08, len(C))[:, None]), .85)
    return m
def bush(seed, r=1.0, flowers=None):
    global R; R = np.random.default_rng(seed); m = M()
    for i, (x, y, q) in enumerate(((0, 0, 1), (.85, .15, .72), (-.8, -.1, .78), (.1, .75, .6), (-.1, -.75, .66))): c = np.array([x * r, y * r, q * r * .55]); blob(m, c, q * r * .92, 1, (1, 1, .85), .1, 1.5, (LEAF_D * .5, LEAF_D * .85, LEAF * .8), .9, seed + i); leaves(m, c, q * r, 34 if i == 0 else 22, .42 * r, (1, 1, .88), a=.88, zlo=-.35, seed=i)
    if flowers is not None:
        for i in range(13): t = i * 2.4; z = R.uniform(.35, .98); q = math.sqrt(1 - z * z) * 1.45 * r; bloom(m, [q * math.cos(t), q * math.sin(t), z * r * 1.35 + .12], .17 * r, flowers, a=.88)
    return m
def bloom(m, p, s, col, a=.9, n=5):
    p = np.array(p); t0 = R.uniform(0, 6); tilt = R.normal(0, .3, 2); V = [p + [0, 0, s * .15]]; C = [hx("ffd84a")]
    for i in range(n * 2): t = t0 + math.pi * i / n; q = s * (1 if i % 2 == 0 else .45); d = np.array([math.cos(t) * q, math.sin(t) * q, 0]); d[2] = d[0] * tilt[0] + d[1] * tilt[1] + s * .1; V.append(p + d); C.append(col if i % 2 == 0 else col * .75)
    m.add(V, [[0, 1 + i, 1 + (i + 1) % (2 * n)] for i in range(2 * n)], np.array(C), a)
def fern(seed, s=1.0, n=9):
    global R; R = np.random.default_rng(seed); m = M()
    for k in range(n):
        t = 6.283 * k / n + R.uniform(-.2, .2); L = s * R.uniform(1.1, 1.5); d = np.array([math.cos(t), math.sin(t), 0]); sd = np.array([-d[1], d[0], 0]); K = 7; pts = [d * L * u + np.array([0, 0, s * (1.25 * u - 1.15 * u * u) * R.uniform(.95, 1.05) + .05]) for u in np.linspace(0, 1, K)]
        for i in range(1, K):
            u = i / (K - 1); w = s * .34 * math.sin(math.pi * min(u * .85 + .12, 1)) ; p = pts[i]; b = pts[i - 1]; f = (p - b); c1 = mix(LEAF_D, LEAF_L, u) * R.uniform(.9, 1.1)
            for q in (1, -1): m.add([b, p, p + sd * q * w + f * .75 - [0, 0, w * .30], b + sd * q * w * .35 + f * .1], [[0, 1, 2, 3][::q]], np.array([c1 * .62, c1 * .8, c1 * 1.12, c1 * .8]), .8)
    return m
def grass(seed, n=16, h=.55, flowers=()):
    global R; R = np.random.default_rng(seed); m = M()
    for i in range(n):
        p = np.r_[R.normal(0, .26, 2), -.03]; t = R.uniform(0, 6.28); d = np.array([math.cos(t), math.sin(t), 0]); w = d[[1, 0, 2]] * [1, -1, 1] * .055; H = h * R.uniform(.6, 1.2); b = d * H * .45; c = mix(MOSS_D, MOSS, R.uniform(0, 1)); m.add([p - w, p + w, p + w * .7 + b * .35 + [0, 0, H * .6], p - w * .7 + b * .35 + [0, 0, H * .6], p + b + [0, 0, H]], [[0, 1, 2, 3], [3, 2, 4]], np.array([c * .6, c * .6, c, c, MOSS_L]), .7)
    for i, col in enumerate(flowers): p = np.r_[R.normal(0, .34, 2), R.uniform(.28, .55)]; m.add([p * [1, 1, 0] - [.012, 0, 0], p * [1, 1, 0] + [.012, 0, 0], p], [[0, 1, 2]], MOSS_D, .8); bloom(m, p, R.uniform(.11, .16), col, .7)
    return m
def patch(seed, cols, n=9):
    """بقعة زهور كبيرة بأوراق عريضة"""
    global R; R = np.random.default_rng(seed); m = M()
    for k, (x, y, q) in enumerate(((0, 0, .62), (.75, .25, .45), (-.6, -.3, .48))): c = np.array([x, y, q * .35]); blob(m, c, q * .8, 1, (1.1, 1.1, .75), .1, 1.5, (LEAF_D * .5, LEAF_D * .9, LEAF), .85, seed + k); leaves(m, c, q, 16, .36, (1.1, 1.1, .8), a=.8, zlo=-.2, seed=seed + k)
    for i in range(n + 4): t = R.uniform(0, 6.28); u = R.uniform(.1, .95); q = (((0, 0, .62), (.75, .25, .45), (-.6, -.3, .48))[i % 3]); bloom(m, [q[0] + math.cos(t) * u * q[2] * 1.15, q[1] + math.sin(t) * u * q[2] * 1.15, q[2] * (.35 + 1.02 * math.sqrt(1 - u * u * .8))], R.uniform(.17, .25), cols[i % len(cols)], .8)
    return m
def shroom(seed, big=1.6, k=3):
    global R; R = np.random.default_rng(seed); m = M(); red, wh, cr = hx("d8341f"), hx("fff3df"), hx("f0dcb8")
    for i in range(k):
        s = big * (1 if i == 0 else R.uniform(.38, .62)); t = i * 2.3 + seed; c = np.array([0, 0, 0]) if i == 0 else np.array([math.cos(t) * big * .62, math.sin(t) * big * .62, 0]); lathe(m, [(.20 * s, -.1), (.17 * s, .3 * s), (.13 * s, .62 * s), (.16 * s, .72 * s)], 9, [cr * .7, cr, wh, cr * .8], c)
        prof = [(.10 * s, .68 * s), (.52 * s, .60 * s), (.60 * s, .66 * s), (.55 * s, .83 * s), (.38 * s, 1.0 * s), (.17 * s, 1.09 * s), (.01, 1.12 * s)]; lathe(m, prof, 14, [cr * .55, cr * .8, red * .75, red, red * 1.12, red * 1.2, red * 1.25], c)
        for j, (tt, zz) in enumerate([(0, .86), (1.3, .90), (2.5, .85), (3.7, .92), (5.0, .87), (.7, 1.02), (3.0, 1.03)]):
            q = np.interp(zz, [.83, 1.0, 1.09], [.555, .39, .17]) * s; p = c + [q * math.cos(tt), q * math.sin(tt), zz * s]; nn = np.array([math.cos(tt) * (1.1 - zz) * 2.6, math.sin(tt) * (1.1 - zz) * 2.6, .6]); nn /= np.linalg.norm(nn); u = np.cross(nn, [0, 0, 1]); u /= np.linalg.norm(u); w = np.cross(nn, u); rr = s * (.085 if zz < 1 else .055); m.add([p + nn * .035 * s] + [p + nn * .008 * s + (u * math.cos(a) + w * math.sin(a)) * rr for a in np.linspace(0, 6.283, 7)[:-1]], [[0, 1 + q2, 1 + (q2 + 1) % 6] for q2 in range(6)], wh)
    return m
# ================================================================ الصخور
def boulder(seed, s=(2.4, 2.0, 1.8), moss=.55, extra=2):
    m = M(); r = np.random.default_rng(seed); rock(m, [0, 0, s[2] * .36], s, seed, 10, .09, moss, r.uniform(0, 6))
    for i in range(extra): t = r.uniform(0, 6.28); k = r.uniform(.35, .55); rock(m, [math.cos(t) * s[0] * .55, math.sin(t) * s[1] * .6, s[2] * k * .3], np.array(s) * k, seed + 9 + i, 8, .10, moss, r.uniform(0, 6))
    return m
def cliff(seed, W=8., H=9., D=4.5, cols=4, cap=True):
    """جرف من أعمدة صخرية متراصة متفاوتة، بقمة عشبية"""
    m = M(); r = np.random.default_rng(seed); w = W / cols
    for i in range(cols):
        x = -W / 2 + w * (i + .5) + r.uniform(-.15, .15); y = r.uniform(-.5, .5); z = -1.5; h_top = H * r.uniform(.86, 1.02); j = 0
        while z < h_top - .4:
            h = min(r.uniform(2.2, 4.2), h_top - z); h = h_top - z if h_top - z - h < 1.2 else h; rock(m, [x + r.uniform(-.12, .12), y + r.uniform(-.22, .22) + .12 * j, z + h / 2], [w * 1.24, D * r.uniform(.9, 1.05), h * 1.10], seed * 31 + i * 7 + j, 7, .055, .35 if z + h < h_top - .3 else .8, r.uniform(-.09, .09)); z += h; j += 1
        if cap: grasscap(m, [x, y + .1, h_top + .02], w * 1.36, D * 1.12, .42, seed * 5 + i, .9, 14)
    return m
def cliff_ivy(seed, W=8., H=9.5, D=4.5, cols=3):
    """جرف بكتل كبيرة ولبلاب متدلٍّ وشجيرات على الرفوف"""
    global R; m = cliff(seed, W, H, D, cols); R = np.random.default_rng(seed + 77)
    for i in range(6): x = R.uniform(-W * .45, W * .45); hang(m, [x, -D * .56, H * R.uniform(.80, .97)], R.uniform(1.6, 3.6))
    for i in range(3): x, z = R.uniform(-W * .4, W * .4), H * R.uniform(.25, .7); c = np.array([x, -D * .52, z]); blob(m, c, .55, 1, (1.2, .8, .8), .1, 1.5, (LEAF_D * .6, LEAF_D, LEAF), .9, seed + i); leaves(m, c, .62, 20, .34, (1.2, .8, .8), a=.88, zlo=-.3, seed=i)
    return m
def balloon(a, b):
    """منطاد هواء ساخن ملوّن"""
    m = M(); n = 16; prof = [(.55, 0), (1.6, 1.3), (2.9, 3.0), (3.35, 4.6), (3.0, 6.1), (1.9, 7.2), (.01, 7.7)]
    for k in range(n):
        t0, t1 = 6.2832 * k / n, 6.2832 * (k + 1) / n; c = a if (k // 2) % 2 else b; V = [[r * math.cos(t), r * math.sin(t), z + 2.0] for r, z in prof for t in (t0, t1)]; m.add(V, [[i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2] for i in range(len(prof) - 1)], c)
    box(m, [0, 0, .45], [1.0, 1.0, .8], WOOD_L, bev=.1); [tube(m, [[sx * .42, sy * .42, .8], [sx * .5, sy * .5, 2.1]], [.03, .03], 4, (ROPE,) * 3) for sx in (-1, 1) for sy in (-1, 1)]; return m
# ================================================================ خشب وحبال
def planks(m, x0, x1, z, y0, y1, n, col=WOOD):
    for i in range(n): x = mix(x0, x1, (i + .5) / n); box(m, [x, (y0 + y1) / 2, z], [(x1 - x0) / n * .93, y1 - y0, .12], col, bev=.10)
def rope(m, a, b, sag, r=.055, n=7, k=5, col=(ROPE * .6, ROPE, ROPE * 1.2)):
    a, b = np.array(a, float), np.array(b, float); tube(m, [mix(a, b, u) - np.array([0, 0, sag * 4 * u * (1 - u)]) for u in np.linspace(0, 1, n)], [r] * n, k, col, rough=.12, cap=False)
def coil(m, c, r, k=3, rr=.055):
    for i in range(k): lathe(m, [(r, -rr), (r + rr * 1.3, 0), (r, rr)], 9, [ROPE * .6, ROPE * 1.1, ROPE * .7], [c[0], c[1], c[2] + i * rr * 1.9])
def post(m, c, h, r=.20, col=(WOOD_D, WOOD, WOOD_L)): c = np.array(c, float); tube(m, [c, c + [0, 0, h * .5], c + [0, 0, h]], [r * 1.08, r, r * .96], 8, col, rough=.05); lathe(m, [(r * .97, 0), (r * .7, .06), (.01, .07)], 8, [WOOD_L * .9, WOOD_L * 1.15, WOOD_L], c + [0, 0, h])
def crate():
    global R; R = np.random.default_rng(3); m = M(); s = 1.3; box(m, [0, 0, .65], [1.16, 1.16, 1.16], WOOD * .62, bev=0)
    for ax in range(3):
        for sg in (1, -1):
            for i in range(3):   # ألواح كل وجه
                c = [0, 0, .65]; o = [k for k in range(3) if k != ax]; c[ax] += sg * .60; c[o[0]] += (i - 1) * .37; d = [0, 0, 0]; d[ax] = .07; d[o[0]] = .345; d[o[1]] = 1.12; box(m, c, d, WOOD_L * .92, bev=.10)
    for x in (-1, 1):
        for y in (-1, 1): box(m, [x * .60, y * .60, .65], [.17, .17, 1.32], WOOD, bev=.12); 
        for z in (.07, 1.23): box(m, [x * .60, 0, z], [.17, 1.06, .17], WOOD, bev=.12); box(m, [0, x * .60, z], [1.06, .17, .17], WOOD, bev=.12)
        box(m, [0, x * .635, .65], [1.35, .06, .17], WOOD * 1.08, roll=x * .78, bev=.1); box(m, [x * .635, 0, .65], [.06, 1.35, .17], WOOD * 1.08, pitch=x * .78, bev=.1)
    return m
def logob():
    """جذع عائق بطول 4 م (يُمط على x)، قطره 0.9"""
    global R; R = np.random.default_rng(9); m = M(); xs = np.linspace(-2, 2, 9); tube(m, [[x, 0, .44] for x in xs], [.47, .45, .44, .46, .44, .45, .44, .46, .48], 11, rough=.05, cap=False)
    for sg in (1, -1): V = [[sg * 2.0, 0, .44]] + [[sg * (2.0 + (.02 if q < .45 else 0)), q * math.cos(t), .44 + q * math.sin(t)] for q in (.16, .33, .47) for t in np.linspace(0, 6.283, 12)[:-1]]; C = [WOOD_L * 1.2] + [WOOD_L * k for k in (.85, 1.15, .55) for _ in range(11)]; m.add(V, [[0, 1 + i, 1 + (i + 1) % 11][::sg] for i in range(11)] + [[1 + k * 11 + i, 1 + (k + 1) * 11 + i, 1 + (k + 1) * 11 + (i + 1) % 11, 1 + k * 11 + (i + 1) % 11][::sg] for k in range(2) for i in range(11)], np.array(C))
    for i in range(7): x = R.uniform(-1.6, 1.6); blob(m, [x, R.uniform(-.12, .12), .86], R.uniform(.22, .40), 1, (1.5, .9, .32), .2, 2, (MOSS_D, MOSS, MOSS_L), 1, i)
    tube(m, [[.9, -.2, .7], [1.05, -.45, 1.0]], [.15, .11], 6); shroomlet(m, [-1.2, -.42, .55], .22); shroomlet(m, [-1.0, -.45, .42], .16); return m
def shroomlet(m, c, s): lathe(m, [(.01, .1 * s), (.9 * s, 0), (.95 * s, .25 * s), (.5 * s, .7 * s), (.01, .8 * s)], 8, [hx("f0dcb8") * .7, hx("f0dcb8"), hx("e07b2a"), hx("f09a3c"), hx("f7b050")], c)
def barrel():
    """برميل متأرجح: يتدلى بحبلين من الأصل إلى -L (يُوضع مركزه عند طول الذراع)"""
    global R; R = np.random.default_rng(4); m = M(); n = 14; iron = hx("5b616b")
    for k in range(n):
        t = 2 * math.pi * k / n; V = []; 
        for x, r in ((-.95, .62), (-.45, .80), (0, .86), (.45, .80), (.95, .62)): 
            for q in (-.47, .47): a = t + q * 2 * math.pi / n * .94; V.append([x, r * math.cos(a), r * math.sin(a)])
        c = WOOD_L * R.uniform(.72, 1.0); m.add(V, [[i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2] for i in range(4)], c)
    for x, r in ((-.68, .755), (.68, .755)): V = [[x + dx, (r + .03) * math.cos(t), (r + .03) * math.sin(t)] for dx in (-.10, .10) for t in np.linspace(0, 6.283, 19)[:-1]]; m.add(V, [[i, (i + 1) % 18, 18 + (i + 1) % 18, 18 + i] for i in range(18)], iron)
    for sg in (1, -1): V = [[sg * .90, 0, 0]] + [[sg * .90, .62 * math.cos(t), .62 * math.sin(t)] for t in np.linspace(0, 6.283, 15)[:-1]]; m.add(V, [[0, 1 + i, 1 + (i + 1) % 14][::sg] for i in range(14)], WOOD * .8); star(m, [sg * .97, 0, 0], .42, sg)
    m2 = M(); T = np.array(Matrix.Rotation(math.pi / 2, 3, "Z")); m2.add(np.array(m.v) @ T.T, m.f, np.array(m.c)[:, :3]); rope(m2, [0, -.62, .55], [0, -.10, 5.2], 0, .07); rope(m2, [0, .62, .55], [0, .10, 5.2], 0, .07); return m2
def star(m, c, s, sg): V = [np.array(c) + [sg * .05, 0, 0]] + [np.array(c) + [0, s * (1 if i % 2 == 0 else .45) * math.sin(math.pi * i / 5), s * (1 if i % 2 == 0 else .45) * math.cos(math.pi * i / 5)] for i in range(10)]; m.add(V, [[0, 1 + i, 1 + (i + 1) % 10][::-sg] for i in range(10)], np.array([hx("fff0a0")] + [hx("ffc928")] * 10))
def ball(): m = M(); rock(m, [0, 0, 0], [2.15, 2.15, 2.15], 3, 22, .07, .0, 0, col=(ROCK_D, ROCK, ROCK_L)); v = np.array(m.v); v = v / np.linalg.norm(v, axis=1)[:, None] * (.30 * np.linalg.norm(v, axis=1) + .70 * 1.0)[:, None]; m.v = v.tolist(); c = np.array(m.c); k = np.array([noise.noise(Vector(p * 1.7)) for p in v]) > .12; c[k, :3] = MOSS * .95; m.c = c.tolist(); return m
def gate(span=6.8, H=6.2, seed=1, checker=True, vines=True):
    """بوابة جذوع مع راية ولبلاب؛ واجهتها -Y"""
    global R; R = np.random.default_rng(seed); m = M()
    for sg in (-1, 1): post(m, [sg * span, 0, -.4], H + .6, .46); post(m, [sg * (span + .75), .25, -.4], H * .72, .34); coil(m, [sg * span, 0, 1.0], .48, 4, .07); coil(m, [sg * span, 0, H - 1.1], .47, 4, .07); rock(m, [sg * (span + .2), -.5, .25], [1.5, 1.2, .9], seed + sg + 3, 8, .1, .7); vine(m, [sg * span, 0], H, .50, seed + sg)
    tube(m, [[x, 0, H + .28 * math.cos(x / span * 1.4)] for x in np.linspace(-span - 1.0, span + 1.0, 7)], [.40] * 7, 9, (WOOD_D, WOOD, WOOD_L), rough=.05)
    if checker:
        nx, nz, x0, h = 18, 3, span - .55, .46; tube(m, [[-span, 0, H - 2.05], [0, 0, H - 2.15], [span, 0, H - 2.05]], [.14] * 3, 6, (WOOD_D, WOOD, WOOD_L))
        for i in range(nx):
            for j in range(nz):
                a, b = mix(-x0, x0, i / nx), mix(-x0, x0, (i + 1) / nx); z = H - .45 - j * h; c = hx("f7f5ee") if (i + j) % 2 else hx("23252c")
                for y, f in ((-.10, [0, 1, 2, 3]), (.10, [3, 2, 1, 0])): m.add([[a, y, z - h], [b, y, z - h], [b, y, z], [a, y, z]], [f], c)
        for sg in (-1, 1): flag(m, [sg * (span + .1), -.1, H + .4], sg)
    if vines:
        for i in range(9 if not checker else 5): x = mix(-span * .9, span * .9, (i + .5) / (9 if not checker else 5)); L = R.uniform(.5, 1.3) if not checker else .5; hang(m, [x, -.36, H + .1], L)
    return m
def flag(m, p, sg, col=None, s=1.):
    p = np.array(p, float); tube(m, [p, p + [sg * .3 * s, 0, 1.9 * s]], [.06, .045], 5, (WOOD_D, WOOD, WOOD_L)); t = p + [sg * .29 * s, 0, 1.85 * s]; n = 6; V = []; C = []
    for i in range(n + 1):
        for j in range(5): V.append(t + [sg * i * .26 * s, .12 * math.sin(i * 1.1) * s, -j * .22 * s - .02 * i * s])
    k = 0
    for i in range(n):
        for j in range(4): c = (hx("f7f5ee") if (i + j) % 2 else hx("23252c")) if col is None else col * (1 if j % 2 else .9); q = [V[i * 5 + j], V[(i + 1) * 5 + j], V[(i + 1) * 5 + j + 1], V[i * 5 + j + 1]]; m.add(q, [[0, 1, 2, 3]], c, .8); m.add(q, [[3, 2, 1, 0]], c * .9, .8)
def vine(m, xy, H, r, seed):
    q = np.random.default_rng(abs(seed) + 50); ph = q.uniform(0, 6)
    for i in range(20): u = i / 19; t = ph + u * 9; p = np.array([xy[0] + r * math.cos(t), xy[1] + r * math.sin(t), .3 + u * (H - .6)]); leaf(m, p, np.array([math.cos(t), math.sin(t), .2]), q.uniform(.26, .42))
def leaf(m, p, n, s, c=None):
    n = n / np.linalg.norm(n); d = np.array([R.uniform(-.6, .6), R.uniform(-.6, .6), -1.]); d -= n * (d @ n); d /= np.linalg.norm(d); w = np.cross(n, d); c = mix(LEAF, LEAF_L, R.uniform(0, 1)) if c is None else c; q = [p, p + d * s * .45 + w * s * .42 + n * s * .15, p + d * s + n * s * .2, p + d * s * .45 - w * s * .42 + n * s * .15]; m.add(q, [[0, 1, 2, 3]], np.array([c * .7, c, c * 1.1, c]), .9); m.add(q, [[3, 2, 1, 0]], c * .6, .9)
def hang(m, p, L):
    if LO: return
    p = np.array(p, float); k = int(L / .22) + 1; tube(m, [p, p - [0, 0, L]], [.03, .02], 4, (MOSS_D,) * 3, .6, cap=False)
    for i in range(k * 2): t = R.uniform(0, 6.28); leaf(m, p - [0, 0, L * (i + .5) / (k * 2)], np.array([math.cos(t), math.sin(t), .1]), R.uniform(.2, .32))
def lowbeam():
    """عائق انزلاق بعرض 4 م: جذع أفقي مرتفع مع لبلاب متدلٍّ حتى ~1 م"""
    global R; R = np.random.default_rng(12); m = M()
    for sg in (-1, 1): post(m, [sg * 1.92, 0, -.2], 3.1, .20); coil(m, [sg * 1.92, 0, 2.2], .21, 3); vine(m, [sg * 1.92, 0], 2.9, .23, 5 + sg)
    for z in (2.45, 1.55): tube(m, [[-2.05, 0, z], [0, 0, z - .06], [2.05, 0, z]], [.21, .20, .21], 8, (WOOD_D, WOOD, WOOD_L), rough=.05)
    for i in range(9): hang(m, [mix(-1.7, 1.7, i / 8), -.2, 1.62], R.uniform(.38, .55)); 
    for i in range(6): hang(m, [mix(-1.5, 1.5, i / 5), -.2, 2.5], .6)
    return m
def gantry(span=7.2, H=6.6):
    m = M(); global R; R = np.random.default_rng(2)
    for sg in (-1, 1): post(m, [sg * span, 0, -.4], H + .7, .36); tube(m, [[sg * span, 0, H - 1.9], [sg * (span - 1.8), 0, H]], [.17, .16], 6, (WOOD_D, WOOD, WOOD_L)); coil(m, [sg * span, 0, H - .3], .38, 3, .07)
    tube(m, [[x, 0, H] for x in np.linspace(-span - .6, span + .6, 5)], [.30] * 5, 9, (WOOD_D, WOOD, WOOD_L), rough=.05)
    for x in (-3, 3): coil2(m, [x, 0, H], .32)
    return m
def coil2(m, c, r):
    for i in range(3): V = [[c[0] + (i - 1) * .11 + dx, c[1] + q * math.cos(t), c[2] + q * math.sin(t)] for dx, q in ((-.05, r), (0, r + .06), (.05, r)) for t in np.linspace(0, 6.283, 10)[:-1]]; m.add(V, [[k * 9 + j, k * 9 + (j + 1) % 9, (k + 1) * 9 + (j + 1) % 9, (k + 1) * 9 + j] for k in range(2) for j in range(9)], ROPE)
def lamp():
    global R; R = np.random.default_rng(8); m = M(); post(m, [0, 0, -.3], 4.0, .17); tube(m, [[0, 0, 3.3], [.55, 0, 3.75], [1.25, 0, 3.7]], [.12, .11, .09], 6, (WOOD_D, WOOD, WOOD_L)); rope(m, [1.12, 0, 3.7], [1.12, 0, 3.35], 0, .03, 2, 4); c = [1.12, 0, 2.62]; ir = hx("4a3b30"); g = hx("ffcf6a")
    lathe(m, [(.20, 0), (.27, .06), (.27, .1)], 6, [ir] * 3, c); lathe(m, [(.21, .1), (.25, .35), (.21, .58)], 6, [g * 1.0, g * 1.3, g], c, 1.0); lathe(m, [(.33, .56), (.30, .64), (.10, .80), (.01, .84)], 6, [ir, ir * 1.4, ir, ir], c)
    for k in range(6): t = k * 1.047; box(m, [c[0] + .24 * math.cos(t), .24 * math.sin(t), c[2] + .33], [.035, .035, .5], ir, bev=0)
    rock(m, [0, 0, .05], [.9, .8, .5], 6, 7, .1, .7); return m
def fence(L=4.0):
    global R; R = np.random.default_rng(6); m = M(); post(m, [-L / 2, 0, -.3], 1.45, .15)
    for z in (.42, .86): tube(m, [[-L / 2 - .1, 0, z], [0, 0, z + R.uniform(-.05, .05)], [L / 2 + .1, 0, z]], [.095, .085, .095], 6, (WOOD_D, WOOD, WOOD_L), rough=.08)
    return m
def ropeside(L=4.0):
    """جانب الجسر: عمود + حبلان متدليان حتى العمود التالي (على x)"""
    global R; R = np.random.default_rng(6); m = M(); post(m, [-L / 2, 0, -1.2], 2.75, .21); coil(m, [-L / 2, 0, 1.0], .22, 3); rope(m, [-L / 2, 0, 1.2], [L / 2, 0, 1.2], .34, .065, 8, 5); rope(m, [-L / 2, 0, .6], [L / 2, 0, .6], .22, .05, 7, 5)
    return m
def plank(): m = M(); global R; R = np.random.default_rng(1); box(m, [0, 0, -.07], [1, .92, .14], [1, 1, 1], bev=.12, grain=False); return m
def pad():
    m = M(); bl, wh = hx("1f7fe8"), hx("d8f6ff"); box(m, [0, 0, .06], [3.2, 2.6, .14], hx("0c3f9c"), bev=.2, grain=False); box(m, [0, 0, .125], [2.9, 2.3, .06], bl, bev=.1, grain=False)
    for k in range(3): y = .75 - k * .72; V = [[-1.0, y + .45, .165], [0, y - .25, .165], [1.0, y + .45, .165], [1.0, y + .12, .165], [0, y - .58, .165], [-1.0, y + .12, .165]]; m.add(V, [[0, 5, 4, 1], [1, 4, 3, 2]], wh)
    return m
def disc(r=5.6):
    """منصة جذوع دائرية على النهر"""
    global R; R = np.random.default_rng(14); m = M(); lathe(m, [(r * .9, -1.0), (r, -.5), (r, -.02), (r * .97, .0)], 26, [BARK_D, BARK, BARK_L, WOOD_L * .8]); V = [[0, 0, .03]]; C = [WOOD_L * 1.1]; K = [.12, .3, .5, .7, .88, .97]
    for i, q in enumerate(K):
        for t in np.linspace(0, 6.283, 27)[:-1]: V.append([q * r * math.cos(t), q * r * math.sin(t), .02]); C.append(WOOD_L * (1.08 if i % 2 else .82))
    m.add(V, [[0, 1 + i, 1 + (i + 1) % 26] for i in range(26)] + [[1 + k * 26 + i, 1 + (k + 1) * 26 + i, 1 + (k + 1) * 26 + (i + 1) % 26, 1 + k * 26 + (i + 1) % 26] for k in range(5) for i in range(26)], np.array(C)); return m
def lily(seed=1, r=1.6):
    global R; R = np.random.default_rng(seed); m = M()
    for k in range(3): q = r * (1, .6, .45)[k]; c = np.array([[0, 0, 0], [r * 1.4, .5, 0], [-r * .9, r * 1.1, 0]][k], float); T = np.linspace(.35, 5.95, 15); V = [c + [0, 0, .04]] + [c + [q * math.cos(t), q * math.sin(t), .10] for t in T]; m.add(V, [[0, i, i + 1] for i in range(1, 15)], np.array([LEAF_L] + [LEAF] * 15)); 
    bloom(m, [r * .2, .1, .3], .42, hx("ff9fd0"), 1, 7); return m
def ruin_col(seed, H=5.5, broken=False):
    m = M(); global R; R = np.random.default_rng(seed); n = 10; box(m, [0, 0, .2], [1.9, 1.9, .7], STONE * .8, bev=.12); z = .5; k = 0
    while z < H: h = 1.05; lathe(m, [(.62, 0), (.68, .06), (.68, h - .06), (.62, h)], n, [STONE * .55, STONE, STONE * 1.1, STONE * .6], [R.uniform(-.04, .04), R.uniform(-.04, .04), z]); z += h; k += 1
    if not broken: box(m, [0, 0, z + .25], [1.9, 1.9, .5], STONE * .95, bev=.12)
    else: rock(m, [.05, 0, z + .15], [1.2, 1.2, .7], seed, 8, .08, .8, col=(STONE * .6, STONE, STONE * 1.15))
    vine(m, [0, 0], z, .72, seed); return m
def ruin_arch(span=7.6, H=7.0):
    m = M(); global R; R = np.random.default_rng(21); sc = (STONE * .6, STONE, STONE * 1.18)
    for sg in (-1, 1):
        z = -.4; k = 0
        while z < H - 1: h = R.uniform(1.0, 1.4); rock(m, [sg * span + R.uniform(-.08, .08), 0, z + h / 2], [2.0 - .03 * k, 2.0, h * 1.03], 40 + k * 2 + sg, 5, .06, .3, R.uniform(-.05, .05), col=sc); z += h; k += 1
        vine(m, [sg * span, 0], H - .5, 1.12, 31 + sg)
    n = 11
    for i in range(n): t = math.pi * (i + .5) / n; r = span; rock(m, [r * math.cos(t), 0, H - .8 + r * .42 * math.sin(t)], [2.25, 1.9, 1.5], 60 + i, 5, .06, .55, 0, col=sc)
    v = np.array(m.v); m.v = v.tolist()
    for i in range(7): x = mix(-4.5, 4.5, i / 6); hang(m, [x, -.9, H - .8 + span * .42 * math.sqrt(max(0, 1 - (x / span) ** 2)) - .75], R.uniform(.7, 1.6))
    return m
def banner(): m = M(); global R; R = np.random.default_rng(3); post(m, [0, 0, -.3], 6.0, .13); red = hx("d5281f"); go = hx("ffc93a"); tube(m, [[-.1, 0, 5.3], [1.5, 0, 5.3]], [.06, .06], 5, (WOOD_D, WOOD, WOOD_L)); V = [[.15, 0, 5.25], [1.35, 0, 5.25], [1.35, .06, 3.2], [.75, .02, 2.6], [.15, .06, 3.2]]; [m.add(np.array(V) + [0, y, 0], [f], red, .85) for y, f in ((-.02, [0, 1, 2, 3, 4][::-1]), (.02, [0, 1, 2, 3, 4]))]; [(lambda c, sg: m.add([np.array(c) + [0, sg * .01, 0]] + [np.array(c) + [.38 * (1 if i % 2 == 0 else .45) * math.sin(math.pi * i / 5), 0, .38 * (1 if i % 2 == 0 else .45) * math.cos(math.pi * i / 5)] for i in range(10)], [[0, 1 + i, 1 + (i + 1) % 10][::sg] for i in range(10)], go, .85))([.75, sg * -.04, 4.35], sg) for sg in (1, -1)]; return m
def tent():
    m = M(); global R; R = np.random.default_rng(3); n = 12; a, b = hx("f4e6c4"), hx("e2452f"); H, r, w = 4.6, 2.7, 1.9
    for i in range(n):
        t0, t1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n; c = a if i % 2 else b; e = lambda t, q, z: [q * math.cos(t), q * math.sin(t), z]; m.add([e(t0, r * 1.12, w - .1), e(t1, r * 1.12, w - .1), e(t1, r * .45, w + 1.2), e(t0, r * .45, w + 1.2), [0, 0, H]], [[0, 1, 2, 3], [3, 2, 4]], np.array([c * .8, c * .8, c, c, c * 1.1])); m.add([e(t0, r * 1.12, w - .1), e(t1, r * 1.12, w - .1), e((t0 + t1) / 2, r * 1.14, w - .55)], [[0, 2, 1]], c * .85); m.add([e(t0, r, -.1), e(t1, r, -.1), e(t1, r, w), e(t0, r, w)], [[0, 1, 2, 3]], (a if i % 2 == 0 else b) * (.75 if i not in (8, 9) else .12))
    flag(m, [0, 0, H - .2], 1, hx("3f8fe8"), .7); return m
def arrow(sg=1):
    """لافتة منعطف خشبية بأسهم"""
    m = M(); global R; R = np.random.default_rng(2); [post(m, [x, .08, -.3], 2.6, .10) for x in (-.9, .9)]; box(m, [0, 0, 1.75], [2.7, .14, 1.15], hx("d5281f"), bev=.12, grain=False); box(m, [0, .02, 1.75], [2.95, .10, 1.4], WOOD, bev=.12)
    for k in range(3):
        x = (k - 1) * .78; V = np.array([[-.28, -.085, .40], [.02, -.085, .40], [.36, -.085, 0], [.02, -.085, -.40], [-.28, -.085, -.40], [.06, -.085, 0]]) * [sg, 1, 1] + [x, 0, 1.75]; f = [[0, 5, 2, 1], [5, 4, 3, 2]]; m.add(V, f if sg > 0 else [q[::-1] for q in f], hx("fff6e6"))
    return m
def mesa(seed, W=46., H=34.):
    """هضبة بعيدة: أعمدة صخرية ضخمة بقمة عشبية وأشجار مبسطة"""
    m = M(); global R; R = np.random.default_rng(seed); r = np.random.default_rng(seed); n = 9; rc = (hx("6d7d8c"), hx("93a2ac"), hx("bcc3bd"))
    for i in range(n):
        t = 6.28 * i / n; q = W * .33 * r.uniform(.75, 1.1); h = H * r.uniform(.62, 1.05); w = W * r.uniform(.36, .46); c = [q * math.cos(t), q * math.sin(t) * .6, h / 2 - 6]; rock(m, c, [w, w * .8, h + 12], seed * 9 + i, 6, .05, 0, r.uniform(-.3, .3), col=rc); grasscap(m, [c[0], c[1], h - .3], w * 1.05, w * .85, 2.2, seed + i, 4.5, 12)
        for k in range(3): x, y = c[0] + r.uniform(-.3, .3) * w, c[1] + r.uniform(-.3, .3) * w * .8; s = r.uniform(3.5, 6); lathe(m, [(s * .42, h + 1), (s * .28, h + 1 + s * .5), (.01, h + 1 + s * 1.5)], 6, [PINE_D * 1.3, PINE * 1.2, PINE_L], [x, y, 0])
    return m
def castle():
    m = M(); a, b = hx("d9cdb8"), hx("d9563f"); T = [(0, 0, 8, 30), (-13, 2, 5.5, 20), (12, -2, 5.8, 23), (-6, -9, 4.2, 15), (7, -10, 4.0, 17)]
    for x, y, r, h in T: lathe(m, [(r, -6), (r * .95, h), (r * 1.15, h + .6), (r * 1.15, h + 2.4)], 10, [a * .7, a, a * 1.05, a * 1.1], [x, y, 0]); lathe(m, [(r * 1.3, h + 2.3), (r * .5, h + 2.3 + r * 1.7), (.01, h + 2.3 + r * 2.9)], 10, [b * .8, b, b * 1.15], [x, y, 0])
    box(m, [0, -3, 6], [28, 14, 16], a * .92, bev=.03); return m
def cloud(seed):
    m = M(); r = np.random.default_rng(seed); w = np.array([1, 1, 1.]); n = 7
    for i in range(n): x = (i - n / 2) * 3.6 + r.uniform(-1, 1); q = r.uniform(3.2, 5.2) * (1 - .55 * abs(i - n / 2 + .5) / (n / 2)); blob(m, [x, r.uniform(-1.5, 1.5), q * .35], q, 2, (1.2, 1, .72), .10, 1.2, (hx("b9d3ee"), hx("eaf4ff"), w), 1, seed + i)
    return m
def foam():
    m = M(); r = np.random.default_rng(1)
    for i in range(9): blob(m, [(i - 4) * 1.05 + r.uniform(-.3, .3), r.uniform(-.5, .5), r.uniform(0, .35)], r.uniform(.6, 1.05), 1, (1.15, 1, .7), .15, 1.5, (hx("a5e3f5"), hx("e4faff"), np.ones(3)), 1, i)
    return m
# ================================================================ خبز وتصدير
def ao(v, f, rays=26, dist=2.6, k=.62):
    T = BVHTree.FromPolygons([Vector(p) for p in v], f); g = (1 + 5 ** .5) / 2; D = []
    for i in range(rays): z = 1 - 2 * (i + .5) / rays; q = math.sqrt(1 - z * z); D.append((q * math.cos(6.283 * i / g), q * math.sin(6.283 * i / g), z))
    me = bpy.data.meshes.new("t"); me.from_pydata(v, [], f); me.update(); N = np.array([x.normal[:] for x in me.vertices]); bpy.data.meshes.remove(me); D = np.array(D); o = np.ones(len(v)); v = np.array(v)
    for i in range(len(v)):
        d = D[(D @ N[i]) > .15]; h = 0
        for q in d:
            r = T.ray_cast(Vector(v[i] + N[i] * .04), Vector(q), dist)
            if r[0] is not None: h += 1 - r[3] / dist
        o[i] = 1 - k * h / max(len(d), 1) * 1.5
    return np.clip(o, .28, 1)
def export(n, m, angle=38, aod=2.6, aok=.62, smooth=True):
    bpy.ops.wm.read_factory_settings(use_empty=True); c = np.array(m.c); a = ao(m.v, m.f, dist=aod, k=aok) if aok else np.ones(len(m.v)); c[:, :3] = np.clip(c[:, :3] * a[:, None], 0, 1.0)
    me = bpy.data.meshes.new(n); me.from_pydata(m.v, [], m.f); at = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); at.data.foreach_set("color", c.ravel()); me.color_attributes.active_color = at; me.polygons.foreach_set("use_smooth", [smooth] * len(me.polygons)); 
    if smooth: me.set_sharp_from_angle(angle=math.radians(angle))
    me.materials.append(bpy.data.materials.new("Valley")); o = bpy.data.objects.new(n, me); bpy.context.scene.collection.objects.link(o); o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{n}.glb", export_format="GLB", use_selection=True, export_yup=True, export_vertex_color="ACTIVE", export_active_vertex_color_when_no_material=True, export_materials="NONE", export_animations=False, export_texcoords=False)
    print(f"{n:12s} tris={sum(len(q) - 2 for q in m.f):5d} {os.path.getsize(f'{OUT}/{n}.glb') // 1024} KB", flush=True)
F_ = [hx("b05be0"), hx("ffffff"), hx("ffd53a"), hx("ff7fb5"), hx("6aa8ff")]
KIT = {"tree_a": lambda: (tree(1), 70), "tree_b": lambda: (tree(2, 15, 1.15, 1.2, 10, 5.4, 1.05, 56), 70), "tree_c": lambda: (tree(3, 8.5, .55, .5, 6, 2.9, .72, 46), 70), "pine_a": lambda: (pine(1), 50), "pine_b": lambda: (pine(2, 14, 7, 3.4), 50),
       "bush_a": lambda: (bush(1), 70), "bush_b": lambda: (bush(2, 1.15, F_[3]), 70), "bush_c": lambda: (bush(4, .9, F_[1]), 70), "fern_a": lambda: (fern(1), 80), "fern_b": lambda: (fern(2, 1.35, 11), 80), "grass_a": lambda: (grass(1), 80), "grass_b": lambda: (grass(2, 11, .5, F_[:2] * 3), 80), "grass_c": lambda: (grass(3, 11, .5, [F_[2], F_[3], F_[4]] * 2), 80),
       "flowers_a": lambda: (patch(31, [F_[0], F_[3], F_[0]]), 80), "flowers_b": lambda: (patch(32, [F_[1], F_[2], F_[1]]), 80), "flowers_c": lambda: (patch(33, [F_[3], F_[4], F_[1]]), 80),
       "shroom_a": lambda: (shroom(1), 50), "shroom_b": lambda: (shroom(2, 2.7, 4), 50), "rock_a": lambda: (boulder(1), 34), "rock_b": lambda: (boulder(2, (3.4, 2.8, 2.6)), 34), "rock_c": lambda: (boulder(3, (1.5, 1.3, 1.0), .7, 3), 34), "rock_d": lambda: (boulder(6, (2.6, 2.4, 3.8), .5, 3), 34),
       "cliff_a": lambda: (cliff(1), 34), "cliff_b": lambda: (cliff(2, 8, 12.5, 4.8, 4), 34), "cliff_c": lambda: (cliff(3, 8, 6.0, 4.4, 3), 34), "cliff_d": lambda: (cliff_ivy(11, 8, 9.2, 4.6, 3), 34), "cliff_e": lambda: (cliff_ivy(12, 8, 11.0, 4.4, 4), 34), "wall_b": lambda: (cliff(17, 8, 5.4, 3.4, 5, False), 34), "rock_e": lambda: (boulder(21, (3.0, 2.0, 1.4), .8, 4), 34), "rock_f": lambda: (boulder(23, (2.0, 2.2, 2.9), .6, 2), 34),
       "tree_d": lambda: (tree(8, 14, 1.05, 2.0, 9, 5.0, 1.0, 58), 70), "balloon_a": lambda: (balloon(hx("e8402f"), hx("ffd23a")), 60), "balloon_b": lambda: (balloon(hx("2f8fe8"), hx("ffffff")), 60),
       "giant_tree": lambda: (giant_tree(), 60), "pole": lambda: (pole(), 60),
       "giftbox": lambda: (giftbox(), 40), "coconut": lambda: (coconut(), 60), "bee": lambda: (bee(), 60), "wballoon": lambda: (wballoon(), 60), "stormcloud": lambda: (stormcloud(), 60), "chili": lambda: (chili(), 60), "gum": lambda: (gum(), 60), "bmush": lambda: (bmush(), 50), "melon": lambda: (melon(), 60), "tyre": lambda: (tyre(), 40), "twister": lambda: (twister(), 60), "ashpuff": lambda: (ashpuff(), 60), "icepatch": lambda: (icepatch(), 40),
       "wall_a": lambda: (cliff(7, 8, 5.4, 3.4, 4, False), 34),
       "crate": lambda: (crate(), 30), "log": lambda: (logob(), 45), "barrel": lambda: (barrel(), 40), "ball": lambda: (ball(), 34), "gate": lambda: (gate(), 45), "lowbeam": lambda: (lowbeam(), 45), "gantry": lambda: (gantry(), 45), "lamp": lambda: (lamp(), 40), "fence": lambda: (fence(), 45), "ropeside": lambda: (ropeside(), 45), "plank": lambda: (plank(), 30), "pad": lambda: (pad(), 30),
       "disc": lambda: (disc(), 40), "lily": lambda: (lily(), 60), "ruin_col": lambda: (ruin_col(1), 40), "ruin_colb": lambda: (ruin_col(2, 3.0, True), 40), "ruin_arch": lambda: (ruin_arch(), 34), "banner": lambda: (banner(), 40), "tent": lambda: (tent(), 30), "arrow_r": lambda: (arrow(1), 30), "arrow_l": lambda: (arrow(-1), 30), "mesa_a": lambda: (mesa(1), 40), "mesa_b": lambda: (mesa(2, 60, 26), 40), "castle": lambda: (castle(), 40), "cloud_a": lambda: (cloud(1), 180), "cloud_b": lambda: (cloud(2), 180), "foam": lambda: (foam(), 180)}
if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for n in sys.argv[1:] or list(KIT) + [q + "_lo" for q in KIT if q[:4] in ("tree", "pine")]: LO = n.endswith("_lo"); m, an = KIT[n[:-3] if LO else n](); export(n, m, an, 9. if n.startswith(("mesa", "castle")) else 2.6, 0 if n.startswith(("pole", "cloud", "foam", "plank", "pad")) else (.42 if n.startswith(("grass", "fern")) else .62))
