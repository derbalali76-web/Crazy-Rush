"""رسومات الوجوه والشعارات (cairo) -> صور RGBA تُسقط على النموذج. الإحداثيات بالسنتيمتر، الأصل في الوسط، z لأعلى."""
import math, numpy as np, cairocffi as cairo


class Cv:
    def __init__(s, w, h, ppc=12):
        s.w, s.h, s.p = w, h, ppc; s.W, s.H = int(w * ppc), int(h * ppc); s.sf = cairo.ImageSurface(cairo.FORMAT_ARGB32, s.W, s.H); c = s.c = cairo.Context(s.sf)
        c.translate(s.W / 2, s.H / 2); c.scale(ppc, -ppc); c.set_line_cap(cairo.LINE_CAP_ROUND); c.set_line_join(cairo.LINE_JOIN_ROUND)
    def img(s):
        a = np.frombuffer(bytes(s.sf.get_data()), np.uint8).reshape(s.H, s.sf.get_stride(), )[:, :s.W * 4].reshape(s.H, s.W, 4).astype(np.float32); al = a[..., 3:]; rgb = a[..., 2::-1] / np.maximum(al, 1) * 255
        # امتداد اللون تحت الحواف الشفافة كي لا تسودّ
        return np.dstack([np.clip(rgb, 0, 255), al[..., 0]]).astype(np.uint8)
    def col(s, h, a=1.0):
        h = h.lstrip('#'); s.c.set_source_rgba(*[int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], a); return s
    def ell(s, x, y, rx, ry, rot=0.0):
        c = s.c; c.save(); c.translate(x, y); c.rotate(math.radians(rot)); c.scale(rx, ry); c.new_sub_path(); c.arc(0, 0, 1, 0, 2 * math.pi); c.restore(); return s
    def poly(s, pts, close=True):
        s.c.new_sub_path()
        for p in pts: s.c.line_to(*p)
        if close: s.c.close_path()
        return s
    def smooth(s, pts, close=False):
        """منحنى Catmull-Rom."""
        P = [tuple(p) for p in pts]; n = len(P); g = (lambda i: P[i % n]) if close else (lambda i: P[min(max(i, 0), n - 1)]); s.c.new_sub_path(); s.c.move_to(*P[0])
        for i in range(n if close else n - 1):
            a, b, c, d = g(i - 1), g(i), g(i + 1), g(i + 2); s.c.curve_to(b[0] + (c[0] - a[0]) / 6, b[1] + (c[1] - a[1]) / 6, c[0] - (d[0] - b[0]) / 6, c[1] - (d[1] - b[1]) / 6, *c)
        if close: s.c.close_path()
        return s
    def fill(s, h, a=1.0, keep=False): s.col(h, a); (s.c.fill_preserve if keep else s.c.fill)(); return s
    def stroke(s, h, w, a=1.0, keep=False): s.col(h, a); s.c.set_line_width(w); (s.c.stroke_preserve if keep else s.c.stroke)(); return s
    def gfill(s, x0, y0, x1, y1, stops, keep=False, rad=None):
        g = cairo.LinearGradient(x0, y0, x1, y1) if rad is None else cairo.RadialGradient(x0, y0, rad[0], x1, y1, rad[1])
        for t, h, *a in stops: h = h.lstrip('#'); g.add_color_stop_rgba(t, *[int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], a[0] if a else 1)
        s.c.set_source(g); (s.c.fill_preserve if keep else s.c.fill)(); return s


def star_pts(x, y, r, k=.48, n=5, rot=0): return [(x + (r if i % 2 == 0 else r * k) * math.sin(i * math.pi / n + rot), y + (r if i % 2 == 0 else r * k) * math.cos(i * math.pi / n + rot)) for i in range(2 * n)]
BOLT = [(-.10, 1.0), (.50, 1.0), (.16, .22), (.62, .22), (-.42, -1.0), (-.06, -.10), (-.56, -.10)]


def taper(v, pts, w, col, n=26):
    """ضربة فرشاة: سمك متغير w=[..] على المنحنى pts."""
    P = np.array(pts, float); q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); out = []
    for i in range(len(P) - 1):
        a, b, c, d = q[i:i + 4]
        for t in np.linspace(0, 1, n, endpoint=(i == len(P) - 2)): out.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    Q = np.array(out); T = np.gradient(Q, axis=0); T /= np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-6); N = np.c_[-T[:, 1], T[:, 0]]; W = np.interp(np.linspace(0, len(w) - 1, len(Q)), range(len(w)), w)[:, None] / 2
    v.poly(list(map(tuple, Q + N * W)) + list(map(tuple, (Q - N * W)[::-1]))).fill(col)


def eye(v, x, y, w, h, iris=('#5a2a10', '#c8722a'), side=1, tilt=6, ang=.30, look=(0, 0), line='#1a0f14', lash=False, lidw=1.9, white='#ffffff', shade='#c9d2ea', irx=.62, brow=None, lower=.35):
    """عين كرتونية بأسلوب الصور: بياض واسع، قزحية كبيرة متدرجة، لمعتان، وجفن علوي سميك مائل بحدّة نحو الأنف. side=+1 للعين على +x."""
    c = v.c; c.save(); c.translate(x, y); c.scale(side, 1)      # محليًا: الأنف عند -x
    def shape():      # حدود العين: بيضاوي مقطوع أعلاه بميل
        pts = []
        for k in range(48):
            t = 2 * math.pi * k / 48; px, py = math.cos(t) * w / 2, math.sin(t) * h / 2; r = math.radians(-tilt); px, py = px * math.cos(r) - py * math.sin(r), px * math.sin(r) + py * math.cos(r)
            lim = h * (.36 - ang * .5) + (px / w) * h * ang * 1.1; pts.append((px, min(py, lim) if py > 0 else py))
        return pts
    pts = shape(); v.poly(pts); c.save(); c.clip_preserve(); v.gfill(0, h * .5, 0, -h * .5, [(0, shade), (.45, white), (1, white)])
    ix, iy = look[0] * side - w * .055, look[1] - h * .03; rx, ry = w * irx / 2 * 1.02, h * irx / 2 * 1.10
    v.ell(ix, iy, rx, ry).fill(line); v.ell(ix, iy, rx * .92, ry * .93).gfill(0, iy + ry, 0, iy - ry, [(0, iris[0]), (.45, iris[0]), (1, iris[1])])
    v.ell(ix, iy - ry * .45, rx * .60, ry * .38).gfill(ix, iy - ry * .5, ix, iy - ry * .5, [(0, iris[1], .95), (1, iris[1], 0)], rad=(0, rx * .62))
    v.ell(ix, iy + ry * .04, rx * .50, ry * .54).fill('#0b0608')
    v.ell(ix + side * -rx * .34, iy + ry * .42, rx * .32, ry * .28).fill('#ffffff'); v.ell(ix + side * rx * .36, iy - ry * .42, rx * .15, ry * .14).fill('#ffffff', .9)
    v.poly([(-w, h), (w, h), (w, h * .30 + h * .02), (-w, h * .02)]).gfill(0, h * .5, 0, 0, [(0, '#2a2040', .35), (1, '#2a2040', 0)])
    c.restore(); c.new_path()
    v.poly(pts).stroke(line, .42)
    top = [p for p in pts if p[1] > h * .02]; top.sort(key=lambda p: p[0]); n = len(top)
    if n > 3:
        a = [top[0], top[n // 4], top[n // 2], top[3 * n // 4], top[-1]]; taper(v, a, [lidw * .55, lidw, lidw * 1.05, lidw * 1.1, lidw * .5], line)
        if lash:
            e = top[-1]
            for k, (dx, dy) in enumerate(((3.0, 2.6), (3.4, .9), (2.6, 4.0))): taper(v, [(e[0] - .8 - k * .5, e[1] + k * .5), (e[0] + dx * .55, e[1] + dy * .45), (e[0] + dx, e[1] + dy)], [1.4, 1.0, .1], line)
    c.restore()


def brow(v, x, y, w, col, side=1, drop=3.2, th=2.6, arch=1.0, inner=1.0):
    c = v.c; c.save(); c.translate(x, y); c.scale(side, 1)
    taper(v, [(-w * .5, -drop), (-w * .12, drop * .05 + arch * .3), (w * .22, arch), (w * .52, arch * .1)], [th * inner, th * 1.05, th * .85, .15], col); c.restore()


def teeth_smile(v, x, y, w, h, side=1, line='#3a1210', lift=1.6):
    """ابتسامة واثقة مائلة بأسنان."""
    c = v.c; c.save(); c.translate(x, y); c.scale(side, 1)
    up = [(-w / 2, 0), (-w * .2, -h * .12), (w * .2, h * .02), (w / 2, lift)]; lo = [(w * .36, -h * .55 + lift * .3), (0, -h), (-w * .36, -h * .62)]
    v.smooth(up + lo, close=True); c.save(); c.clip_preserve(); v.fill('#ffffff'); v.poly([(-w, -h * .62), (w, -h * .52), (w, -2 * h), (-w, -2 * h)]).fill('#d8dcec', .55)
    for k in range(-3, 4): v.poly([(k * w / 7, h), (k * w / 7 + .1, -2 * h)], close=False).stroke('#9aa0b8', .16, .55)
    c.restore(); c.new_path(); v.smooth(up + lo, close=True).stroke(line, .62); taper(v, [(w * .47, lift * .55), (w * .54, lift + .9), (w * .50, lift + 2.0)], [.5, .7, .1], line); c.restore()


def open_smile(v, x, y, w, h, line='#4a1016', tongue='#ff6a72', inside='#8a1a26', teeth=True, lower=False, buck=0):
    c = v.c; c.save(); c.translate(x, y)
    P = [(-w / 2, h * .10), (-w * .25, -.02 * h), (0, -.06 * h), (w * .25, -.02 * h), (w / 2, h * .10), (w * .36, -h * .52), (0, -h * .92), (-w * .36, -h * .52)]
    v.smooth(P, close=True); c.save(); c.clip_preserve(); v.fill(inside); v.ell(0, -h * .92, w * .27, h * .40).gfill(0, -h * .5, 0, -h, [(0, tongue), (1, '#e04a5a')])
    if teeth: v.smooth([(-w * .44, h * .2), (-w * .40, -h * .17), (0, -h * .27), (w * .40, -h * .17), (w * .44, h * .2)]).fill('#ffffff')
    if buck:
        for s in (-1, 1): v.ell(s * buck * .52, -h * .16, buck * .50, buck * .72).fill('#ffffff')
    c.restore(); c.new_path(); v.smooth(P, close=True).stroke(line, .55)
    if buck: v.poly([(0, -.02 * h), (0, -h * .16 - buck * .55)], close=False).stroke('#b0a8b8', .18)
    for s in (-1, 1): taper(v, [(s * w * .47, h * .02), (s * w * .54, h * .16), (s * w * .52, h * .28)], [.4, .6, .1], line)
    c.restore()


def emblem(kind, size=10, fg='#ffd23a', edge=None, ew=.7, bg=None, ppc=20):
    v = Cv(size * 1.3, size * 1.3, ppc); r = size / 2
    P = {'star': star_pts(0, 0, r), 'star4': star_pts(0, 0, r, .36, 4), 'star6': star_pts(0, 0, r, .55, 6), 'bolt': [(a * r, b * r) for a, b in BOLT]}.get(kind)
    if bg: v.ell(0, 0, r * 1.15, r * 1.15).fill(bg)
    if P is not None:
        v.poly(P)
        if edge: v.stroke(edge, ew * 2, keep=True)
        v.fill(fg)
    elif kind == 'snow':
        for k in range(6):
            a = k * math.pi / 3; d = (math.sin(a), math.cos(a)); n = (-d[1], d[0]); v.poly([(0, 0), (d[0] * r, d[1] * r)], False).stroke(fg, r * .15)
            for t, l in ((.45, .30), (.72, .22)):
                for s in (-1, 1): v.poly([(d[0] * r * t, d[1] * r * t), (d[0] * r * (t + l) + s * n[0] * r * l, d[1] * r * (t + l) + s * n[1] * r * l)], False).stroke(fg, r * .11)
    elif kind == 'skull':
        for s in (-1, 1):
            v.poly([(-s * r * .95, -r * .75), (s * r * .95, -r * .05)], False).stroke(fg, r * .20)
            for q in ((-.95, -.75), (.95, -.05)):
                for o in ((-.10, .10), (.08, -.12)): v.ell(s * r * q[0] + o[0] * r, r * q[1] + o[1] * r, r * .15, r * .15).fill(fg)
        v.ell(0, r * .32, r * .62, r * .58).fill(fg); v.poly([(-r * .34, -r * .02), (r * .34, -r * .02), (r * .28, -r * .42), (-r * .28, -r * .42)]).fill(fg)
        for s in (-1, 1): v.ell(s * r * .25, r * .24, r * .17, r * .19).fill('#15151f')
        v.poly([(0, r * .06), (-r * .07, -r * .08), (r * .07, -r * .08)]).fill('#15151f')
        for k in (-1, 0, 1): v.poly([(k * r * .15, -r * .20), (k * r * .15, -r * .42)], False).stroke('#15151f', r * .05)
    elif kind == 'carrot':
        for a in (-.5, 0, .5): v.ell(math.sin(a) * r * .3, r * .72, r * .13, r * .32, -math.degrees(a)).fill('#4ac23a')
        v.smooth([(-r * .36, r * .42), (0, r * .55), (r * .36, r * .42), (r * .14, -r * .45), (0, -r), (-r * .14, -r * .45)], True).fill('#ff8a1e')
        for k in (.2, -.1, -.4): v.poly([(-r * .2, r * k), (r * .02, r * k - .1)], False).stroke('#d8600a', r * .06)
    elif kind == 'bunny':
        for s in (-1, 1): v.ell(s * r * .28, r * .62, r * .17, r * .44, -s * 8).fill(fg)
        v.ell(0, -r * .15, r * .62, r * .52).fill(fg)
        for s in (-1, 1): v.ell(s * r * .24, -r * .08, r * .08, r * .11).fill('#2a1a24')
        v.ell(0, -r * .28, r * .07, r * .05).fill('#ff6aa0')
    elif kind == 'swirl':
        for s in (-1, 1): v.smooth([(s * r * .95, -r * .1), (s * r * .6, r * .42), (s * r * .1, r * .3), (s * r * .12, -r * .12), (s * r * .42, -r * .1), (s * r * .40, r * .1)]).stroke(fg, r * .15)
    elif kind == 'crown': v.poly([(-r * .8, -r * .5), (-r * .9, r * .5), (-r * .4, 0), (0, r * .75), (r * .4, 0), (r * .9, r * .5), (r * .8, -r * .5)]).fill(fg)
    elif kind == 'anchor':
        v.poly([(0, r * .55), (0, -r * .8)], False).stroke(fg, r * .18); v.ell(0, r * .72, r * .16, r * .16).stroke(fg, r * .12); v.poly([(-r * .4, r * .3), (r * .4, r * .3)], False).stroke(fg, r * .15); v.smooth([(-r * .75, -r * .2), (-r * .5, -r * .7), (0, -r * .85), (r * .5, -r * .7), (r * .75, -r * .2)]).stroke(fg, r * .17)
    elif kind == 'gem': v.poly([(0, r), (r * .8, r * .2), (0, -r), (-r * .8, r * .2)]).gfill(-r, r, r, -r, [(0, '#ffffff'), (.35, fg), (1, edge or fg)])
    elif kind == 'flame': v.smooth([(0, r), (r * .45, r * .25), (r * .6, -r * .4), (0, -r * .95), (-r * .6, -r * .4), (-r * .25, r * .1)], True).fill(fg); v.smooth([(0, r * .2), (r * .28, -r * .35), (0, -r * .75), (-r * .28, -r * .35)], True).fill(edge or '#ffe06a')
    elif kind == 'paw':
        v.ell(0, -r * .25, r * .48, r * .40).fill(fg)
        for x, y in ((-.55, .20), (-.20, .55), (.20, .55), (.55, .20)): v.ell(x * r, y * r, r * .17, r * .22).fill(fg)
    elif kind == 'planet': v.ell(0, 0, r * .55, r * .55).fill(fg); v.ell(0, 0, r * .95, r * .28, 20).stroke(edge or '#ffffff', r * .11)
    return v.img()
