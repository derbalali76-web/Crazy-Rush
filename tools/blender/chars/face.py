"""وجه حي: عينان كرويتان بجفون، حاجبان بارزان، وفم حقيقي بأسنان ولسان. كل جزء مربوط بعظمة وجه يحرّكها CharFace.gd في اللعبة.
الشبكة تُبنى والفم مفتوح (gap)، واللعبة تغلقه برفع الفك: لأن وزن الفك = شكل الفتحة نفسه، تنطبق الشفتان تمامًا على خط الابتسامة."""
import math
from wear import *
import base
W = base.FACE_W
INFO = {}          # ما تحتاجه اللعبة: مراكز العينين، مشوار الجفن، فتحة الفم


def surf(n, x, z, y1=75., y0=-10.):
    """أبعد y على سطح الشكل عند (x,z) من الأمام."""
    y = np.arange(y1, y0, -.25, dtype=f32); d = n(np.c_[np.full(len(y), x), y, np.full(len(y), z)].astype(f32)); i = np.argmax(d < 0); return float(y[i]) if d.min() < 0 else y0


class Mouth:
    """z مركز خط الشفة العليا، w نصف العرض، lift ارتفاع الزاويتين، gap الفتحة، skew ميل الابتسامة، back عمق التجويف."""
    def __init__(s, H, z, w, lift=2.6, gap=7.0, skew=0.0, x0=0.0, depth=11., pw=.62, yb=None, spread=.9, dip=0.0):
        s.H, s.z, s.w, s.lift, s.gap, s.skew, s.x0, s.pw, s.spread, s.dip = H, z, w, lift, gap, skew, x0, pw, spread, dip; s.y = surf(H, x0, z - gap * .5); s.yb = s.y - 30 if yb is None else yb; s.y0 = min(s.y, surf(H, x0 + w * .8, z)) - depth
    def u(s, x): q = (x - s.x0) / s.w; return s.z + s.lift * np.abs(q) ** 2 + s.skew * q - s.dip * np.exp(-(q / .22) ** 2)
    def prof(s, x, w=None): q = (x - s.x0) / (s.w if w is None else w); return np.clip(1 - q * q, 0, 1) ** s.pw
    def hole(s, grow=0.):
        def f(P):
            x, y, z = P.T; u = s.u(x); q = np.maximum(z - u - grow, u - s.gap * s.prof(x) - z - grow); return np.maximum(np.maximum(q * .8, s.y0 - y), np.abs(x - s.x0) - s.w - .2)
        return Node(f, (s.x0 - s.w - 1, s.y0 - 1, s.z - s.gap - 3), (s.x0 + s.w + 1, s.y + 12, s.z + s.lift + abs(s.skew) + 2))
    def jaw(s, P):
        x, y, z = P.T; d = s.u(x) - s.gap * .5 * s.prof(x) - z; xw = s.w + np.maximum(d, 0) * s.spread
        return np.where(d > 0, s.prof(x, xw) * ss(s.yb, s.yb + 14, y), 0)
    def corner(s, P):
        x, y, z = P.T; q = np.abs(x - s.x0); r2 = ((q - s.w) / (s.w * .55 + 1.5)) ** 2 + ((z - s.u(np.clip(x, s.x0 - s.w, s.x0 + s.w))) / 6.5) ** 2; return np.exp(-r2) * ss(s.y0 - 6, s.y0 + 4, y) * .9
    def parts(s, teeth=3.2, low=0.0, tongue='#ff5f6c', inside='#6a0f1c', buck=0, fangs=(), fangs_low=(), tcol='#ffffff', tw=.86):
        """أسنان عليا ثابتة، ولسان وأسنان سفلى تتبع الفك."""
        L = []; H = s.H
        def plate(top, h, ins, k, low_=False):
            def f(P):
                x, y, z = P.T; u = s.u(x) if not low_ else s.u(x) - s.gap * s.prof(x); a = (z - (u + 1.2)) if not low_ else (z - u - h); b = (u - h * (.45 + .55 * s.prof(x)) - z) if not low_ else (u - 1.4 - z)
                hd = H(P); return np.maximum(np.maximum(np.maximum(a, b), np.maximum(hd + ins, -hd - ins - 2.4)), np.abs(x - s.x0) - s.w * tw) * .85
            return Node(f, (s.x0 - s.w, s.y0, s.z - s.gap - 4), (s.x0 + s.w, s.y + 10, s.z + s.lift + 4))
        def tp():
            p = Paint(tcol, .75); n = 7; p.L.append(lambda P, N, C, A: (C * (1 - .30 * np.exp(-((((P[:, 0] - s.x0) / (2 * s.w / n) + .5) % 1 - .5) * (2 * s.w / n) / .16) ** 2))[:, None], A)); return p
        if teeth: L.append(P_('teethu', plate(True, teeth, 2.5, 1), tp(), 'head', .55, .55, 1.2, hide=.8))
        if buck: L.append(P_('buck', MIR(box((buck * .54, surf(H, 0, s.z) - 1.2, s.z - buck * .55), (buck * .50, 1.0, buck * .85), .9)), Paint(tcol, .75), 'head', .5, .4, 1.2))
        if low: L.append(P_('teethl', plate(False, low, 2.6, 1, True), tp(), 'jaw', .55, .4, 1.0, hide=.8))
        if fangs: L.append(P_('fangsu', U(*[spike((s.x0 + x, surf(H, s.x0 + x, s.u(np.array([s.x0 + x]))[0] + 1.5) - 1.4, s.u(np.array([s.x0 + x]))[0] + 1.0), (s.x0 + x, surf(H, s.x0 + x, s.u(np.array([s.x0 + x]))[0] + 1.5) - 1.0, s.u(np.array([s.x0 + x]))[0] - l), r, n=4) for x, l, r in fangs]), Paint(tcol, .75), 'head', .6, .5, hide=.8))
        if tongue: L.append(P_('tongue', U(ell((s.x0, s.y0 + 1.0, s.z - s.gap * .98), (s.w * .54, 6.4, s.gap * .28 + 1.0)), k=1), Paint(tongue, .55).line(slab(0, s.x0 - .1, s.x0 + .1), .5, '#d83a4c', k=.6), 'jaw', .7, .4, .8, hide=2.5))
        return L
    def cut(s, p, inside='#6a0f1c', lip='#9a3a2c', lw=.55):
        """يلون جوف الفم في نسيج الرأس وحد الشفتين."""
        h = s.hole(.15); c, lc = hexc(inside), hexc(lip); dk = hexc('#2a050c')
        def f(P, N, C, A):
            m = cov(h(P), .25); dep = np.clip((surf_y(P) - P[:, 1]) / 7, 0, 1)[:, None]; g = c + (dk - c) * dep; rim = np.exp(-(np.maximum(h(P), 0) / lw) ** 2)[:, None] * (P[:, 1] > s.y0 + 2)[:, None] * .75; C = C + (lc - C) * rim; return C + (g - C) * m * (dep > .10), A + (.62 - A) * (m * (dep > .10))[:, 0]
        def surf_y(P): return np.full(len(P), s.y) - .012 * (P[:, 0] - s.x0) ** 2
        p.L.append(f); return p


def eyeball(ex, ey, ez, r, yaw=0.): return ell((ex, ey, ez), r, (0, 0, -yaw))


def eyes(H, p, ex=15., ez=143., r=(10., 6.4, 12.), sink=2.4, iris=('#4a200c', '#c06a22'), lid='#f9b37c', line='#1a0f14', ang=.30, open_=.50, lash=False, gaze=.10, irx=.64, brow_=None, rim=.75, yaw=20.0, white='#ffffff', lidp=None):
    """يضيف العينين والجفنين والحاجبين. brow_=(لون، بداية س، طول، ارتفاع، نزول نحو الأنف، سماكة). يعدل نسيج الرأس p بحد داكن حول العين."""
    sy = surf(H, ex, ez); ey = sy - sink; E = eyeball(ex, ey, ez, r, yaw); sn, cs = math.sin(math.radians(yaw)), math.cos(math.radians(yaw)); L = []; rx, ry, rz = r
    fk = math.sqrt(max(1 - (sink / ry) ** 2, .1)); lc = hexc(line)
    def rimf(P, N, C, A):          # حد داكن رقيق حول العين، أثقل من الأعلى
        u_ = (np.abs(P[:, 0]) - ex) * cs - (P[:, 1] - ey) * sn; q = np.hypot(u_ / (rx * fk + rim), (P[:, 2] - ez) / np.where(P[:, 2] < ez, rz * fk * .90, rz * fk + rim)); m = np.clip((1.0 - q) * rx * 3 + .5, 0, 1) * (P[:, 1] > ey - 8); return C + (lc - C) * m[:, None], A
    p.L.append(rimf)
    v = Cv(2 * rx + 6, 2 * rz + 6, 16); gx = -gaze * rx; ix, iy = rx * irx, rz * irx * .98; v.ell(0, 0, rx + 3, rz + 3).gfill(0, rz, 0, -rz, [(0, '#b9c2de'), (.42, white), (1, white)])
    im = []
    for sd in (1, -1):
        v = Cv(2 * rx + 6, 2 * rz + 6, 16); v.poly([(-40, -40), (40, -40), (40, 40), (-40, 40)]).gfill(0, rz, 0, -rz, [(0, '#aeb8d8'), (.45, white), (1, white)])
        x = gx * sd; y = -rz * .04; v.ell(x, y, ix * 1.02, iy * 1.02).fill(line); v.ell(x, y, ix * .93, iy * .93).gfill(0, y + iy, 0, y - iy, [(0, iris[0]), (.42, iris[0]), (1, iris[1])])
        for k in range(26):          # ألياف القزحية
            a = k * 2 * math.pi / 26; v.poly([(x + math.cos(a) * ix * .52, y + math.sin(a) * iy * .52), (x + math.cos(a) * ix * .88, y + math.sin(a) * iy * .88)], False).stroke(iris[1], .22, .45)
        v.ell(x, y - iy * .46, ix * .60, iy * .36).gfill(x, y - iy * .5, x, y - iy * .5, [(0, iris[1], 1), (1, iris[1], 0)], rad=(0, ix * .64)); v.ell(x, y + iy * .03, ix * .50, iy * .52).fill('#08050a')
        v.ell(x - ix * .30, y + iy * .40, ix * .30, iy * .27).fill('#ffffff'); v.ell(x + ix * .36, y - iy * .42, ix * .14, iy * .13).fill('#ffffff', .95); im.append(v.img())
    ep = Paint(white, .95)
    for sd, i in ((1, im[0]), (-1, im[1])): ep.decal(i, (sd * ex, ey, ez), (2 * rx + 6, 2 * rz + 6), d=(sd * sn, cs, 0), amin=.0, depth=ry + 3)
    shade = ell((ex, ey, ez + rz * 1.05), (rx * 1.3, 30, rz * .62)); ep.fill(MIR(shade), '#5a5a86', w=5.0) if False else None
    L.append(P_('eyes', MIR(E), ep, 'eye', .7, 1.8, 2.3, hide=2.2))
    # الجفن العلوي: قشرة فوق الكرة، حافتها خط رموش سميك
    sl = lambda x: ez + rz * (open_ + ang * (x - ex) / rx)
    sh = OFF(E, 1.35); edge = Node(lambda P: sl(P[:, 0]) - P[:, 2], [-INF] * 3, [INF] * 3); node = MIR(INT(sh, edge, k=.5)); lp = lidp or Paint(lid, .2); lp.fill(MIR(Node(lambda P: -edge(P) - 2.0, [-INF] * 3, [INF] * 3)), line, .8, w=.35); L.append(P_('lids', node, lp, 'head', .75, 1.0, 1.0, hide=2.0))
    # جفن الرمش: قشرة كاملة أمام العين تُطوى إلى الأعلى بمقياس العظمة وتُفرد عند الرمش أو نصف الإغماض
    bp = Paint(lid if lidp is None else lidp.base, .2).fill(MIR(half((0, 0, 1), ez - rz * .80 + 1.5)), line, .8, w=.3); L.append(P_('blink', MIR(INT(OFF(E, .95), half((0, 0, -1), -(ez - rz * .80)), Node(lambda P: ey - ry * .25 - P[:, 1], [-INF] * 3, [INF] * 3))), bp, 'lidtip', .7, 1.5, .6, keep=True))
    INFO['eye'] = [ex, ey, ez]; INFO['r'] = list(r); W['lid'] = lambda P: np.clip(1 - (P[:, 2] - sl(np.abs(P[:, 0])) - 2.3) / (rz * 1.0 - rz * open_), 0, 1) ** .8
    if lash:
        q = []
        for k, (dx, dz, l) in enumerate(((.80, .10, 5.0), (.96, -.12, 4.6), (1.0, -.40, 3.4))):
            x = ex + rx * dx; z = min(sl(np.array([x]))[0], ez + rz * .8) + dz * 6 - .5; y = ey + ry * .52 - k * 1.4; q.append(spike((x - 1.0, y, z), (x + l * .85, y - .8, z + l * (.75 - k * .22)), 1.25, (0, 0, -.8), n=5, tip=.2))
        L.append(P_('lash', MIR(U(*q, k=.5)), Paint(line, .8), 'head', .5, .35, .5, hide=.8))
    if brow_:
        col, x0, ln, z0, drop, th = brow_; pts = []
        for t, dz in ((0, -drop), (.33, .10), (.68, 1.0), (1.0, .1)): x = x0 + ln * t; z = z0 + dz; pts.append((x, surf(H, x, z) + th * .16, z))
        L.append(P_('brows', MIR(curve(pts, [th * .55, th * .62, th * .5, th * .10], 12, ((0, 1, 0), .72))), Paint(col, .3).fur(.10, 2.2, (1, 0, 0)), 'brow', .6, .7, .8, hide=2.0)); INFO['brow'] = [x0 + ln * .4, pts[1][1], z0]
    return L




def animal(H, p, m, e, brow_, lid, teeth=2.4, tongue='#ff5f6c', w=3.0, h=.8, low=0, **mp):
    """رأس حيوان كامل بفم وعينين. m: معاملات Mouth، e: معاملات eyes."""
    M = Mouth(H, **m); W['m'] = M; INFO.update(gap=M.gap); M.cut(p, lip=mp.pop('lip', '#5a2410')); E = eyes(H, p, lid=lid, brow_=brow_, **e)
    return [P_('head', SUB(H, M.hole(), k=1.2), p, 'face', h, w)] + E + M.parts(teeth, low, tongue, **mp)


def hinge(y, z, deg):
    """فك مستقل يدور حول مفصل (ديناصور، ذئب، منقار): deg زاوية الإغلاق التام من الوضع المبني."""
    INFO['hinge'] = [y, z, deg]
