"""حبيبات الآثار وأيقوناتها (cairo) -> assets/ui/trails"""
import cairocffi as C, math, numpy as np, cv2, io
from PIL import Image, ImageFilter
OUT = 'assets/ui/trails/'
def surf(n): s = C.ImageSurface(C.FORMAT_ARGB32, n, n); return s, C.Context(s)
def img(s):
    a = np.frombuffer(bytes(s.get_data()), np.uint8).reshape(s.get_height(), s.get_width(), 4).astype(np.float32); al = a[..., 3:] / 255; rgb = np.where(al > 0, a[..., [2, 1, 0]] / np.maximum(al, 1e-4), 0); return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), a[..., 3:]]).astype(np.uint8), 'RGBA')
def h(c, a=1): return tuple(int(c[i:i + 2], 16) / 255 for i in (1, 3, 5)) + (a,)
def lin(x0, y0, x1, y1, *st): g = C.LinearGradient(x0, y0, x1, y1); [g.add_color_stop_rgba(o, *h(c)) for o, c in st]; return g
def star(c, x, y, r, k=.5, a0=0, n=5):
    for i in range(2 * n): q = r if i % 2 == 0 else r * k; a = a0 + i * math.pi / n - math.pi / 2; (c.move_to if i == 0 else c.line_to)(x + q * math.cos(a), y + q * math.sin(a))
    c.close_path()
def heart(c, x, y, r):
    c.move_to(x, y + r * .95); c.curve_to(x - r * 1.5, y - r * .05, x - r * .95, y - r * 1.15, x, y - r * .42); c.curve_to(x + r * .95, y - r * 1.15, x + r * 1.5, y - r * .05, x, y + r * .95); c.close_path()
def flame(c, x, y, r):
    c.move_to(x, y - r); c.curve_to(x + r * .2, y - r * .4, x + r * .85, y - r * .1, x + r * .62, y + r * .5); c.curve_to(x + r * .5, y + r * .95, x - r * .5, y + r * .95, x - r * .62, y + r * .5); c.curve_to(x - r * .8, y, x - r * .25, y - r * .1, x, y - r); c.close_path()
def bolt(c, x, y, r):
    for i, (a, b) in enumerate([(.15, -1), (-.55, .12), (-.08, .12), (-.22, 1), (.55, -.22), (.08, -.22), (.45, -1)]): (c.move_to if i == 0 else c.line_to)(x + a * r, y + b * r)
    c.close_path()
def snow(c, x, y, r, w):
    c.set_line_cap(C.LINE_CAP_ROUND); c.set_line_width(w)
    for i in range(6):
        a = i * math.pi / 3; dx, dy = math.cos(a), math.sin(a); c.move_to(x, y); c.line_to(x + dx * r, y + dy * r)
        for s in (-1, 1): b = a + s * .75; c.move_to(x + dx * r * .58, y + dy * r * .58); c.line_to(x + dx * r * .58 + math.cos(b) * r * .34, y + dy * r * .58 + math.sin(b) * r * .34)
def shape(c, p, x, y, r, tint=None, out=None, a0=0.0):
    c.set_line_join(C.LINE_JOIN_ROUND)
    if p == 'snow':
        snow(c, x, y, r, r * .34); c.set_source_rgba(*h('#2a7ad8')); c.stroke(); snow(c, x, y, r, r * .17); c.set_source_rgba(1, 1, 1, 1); c.stroke(); return
    if p == 'bubble':
        c.arc(x, y, r * .86, 0, 7); g = C.RadialGradient(x, y, r * .3, x, y, r * .88); g.add_color_stop_rgba(0, .7, .95, 1, .10); g.add_color_stop_rgba(.75, .55, .9, 1, .35); g.add_color_stop_rgba(1, .85, 1, 1, .95); c.set_source(g); c.fill(); c.save(); c.translate(x - r * .34, y - r * .36); c.rotate(-.7); c.scale(1, .55); c.arc(0, 0, r * .22, 0, 7); c.restore(); c.set_source_rgba(1, 1, 1, .95); c.fill(); return
    f = {'star': lambda: star(c, x, y, r, .52, a0), 'heart': lambda: heart(c, x, y, r * .92), 'flame': lambda: flame(c, x, y, r), 'bolt': lambda: bolt(c, x, y, r)}[p]
    cols = {'star': ('#fffbe0', '#ffd23a', '#b86a00'), 'heart': ('#ffb0d0', '#ff2a6a', '#8a0a3a'), 'flame': ('#ffd23a', '#ff4a0a', '#a01a00'), 'bolt': ('#ffffff', '#7af4ff', '#5a1ad0')}[p]
    if tint: cols = tint
    f(); c.set_source(lin(x, y - r, x, y + r, (0, cols[0]), (1, cols[1]))); c.fill_preserve(); c.set_source_rgba(*h(cols[2])); c.set_line_width(r * .15); c.stroke()
    if p == 'flame': flame(c, x, y + r * .28, r * .52); c.set_source(lin(x, y, x, y + r, (0, '#fffbd0'), (1, '#ffe04a'))); c.fill()
    if p == 'heart': c.save(); c.translate(x - r * .42, y - r * .36); c.rotate(-.6); c.scale(1, .6); c.arc(0, 0, r * .20, 0, 7); c.restore(); c.set_source_rgba(1, 1, 1, .85); c.fill()
for p in ('star', 'bubble', 'heart', 'snow', 'flame', 'bolt'):
    s, c = surf(96); shape(c, p, 48, 48, 40, ('#ffffff', '#e8e8f0', '#9a9ab0') if p == 'star' else None); img(s).save(OUT + f'p_{p}.webp', lossless=True)
# أيقونات البطاقات 256: شريط منحنٍ + حبيبات
T = [None, ('star', ['#ffe45a', '#ff9a1a']), ('bubble', ['#9af0ff', '#3a9aff']), ('heart', ['#ff9ad0', '#ff3a7a']), ('snow', ['#f0fcff', '#5ac8ff']), ('flame', ['#ffe04a', '#ff3a0a']), ('star', None), ('bolt', ['#8affff', '#a03aff'])]
RB = ['#ff4a4a', '#ff9a2a', '#ffe63a', '#4ae06a', '#3aa8ff', '#a05aff']
def pt(t): return 28 + 196 * t, 196 - 60 * math.sin(t * 2.6) - 70 * t ** 1.6
def swoosh(c, w0, w1, off=0, n=40):
    L, R = [], []
    for i in range(n + 1):
        t = i / n; x, y = pt(t); x2, y2 = pt(t + .01); a = math.atan2(y2 - y, x2 - x) + math.pi / 2; w = w0 + (w1 - w0) * t; o = off * (w / w1 if w1 else 1); L.append((x + math.cos(a) * (o + w), y + math.sin(a) * (o + w))); R.append((x + math.cos(a) * (o - w), y + math.sin(a) * (o - w)))
    for i, q in enumerate(L + R[::-1]): (c.move_to if i == 0 else c.line_to)(*q)
    c.close_path()
def shoe(c, x, y, s):      # حذاء الركض في رأس الأثر
    c.save(); c.translate(x, y); c.rotate(-.42); c.scale(s, s); c.move_to(-34, -26); c.line_to(-6, -26); c.curve_to(0, -10, 20, -8, 38, 2); c.curve_to(46, 8, 44, 18, 40, 18); c.line_to(-34, 18); c.curve_to(-40, 4, -36, -10, -34, -26); c.close_path(); c.set_source(lin(0, -26, 0, 18, (0, '#ff5a4a'), (1, '#c81a2a'))); c.fill_preserve(); c.set_source_rgba(*h('#3a0a1a')); c.set_line_width(5); c.set_line_join(C.LINE_JOIN_ROUND); c.stroke()
    c.rectangle(-36, 14, 80, 11); c.set_source_rgba(1, 1, 1, 1); c.fill_preserve(); c.set_source_rgba(*h('#3a0a1a')); c.set_line_width(4); c.stroke()
    c.set_source_rgba(1, 1, 1, 1); c.set_line_width(5); c.set_line_cap(C.LINE_CAP_ROUND)
    for i in range(3): c.move_to(-2 + i * 10, -14 + i * 5); c.line_to(-12 + i * 10, -4 + i * 5); c.stroke()
    c.restore()
for k in range(8):
    s, c = surf(256)
    if k == 0:
        c.arc(128, 128, 74, 0, 7); c.set_source_rgba(1, 1, 1, .9); c.set_line_width(16); c.stroke(); c.move_to(78, 178); c.line_to(178, 78); c.stroke()
    else:
        p, cc = T[k]
        if k == 6:
            for i, q in enumerate(RB): swoosh(c, 1.5, 7.2, (i - 2.5) * 13); c.set_source_rgba(*h(q)); c.fill()
        else:
            g = C.LinearGradient(28, 0, 224, 0); g.add_color_stop_rgba(0, *h(cc[1], 0)); g.add_color_stop_rgba(.45, *h(cc[1], .9)); g.add_color_stop_rgba(1, *h(cc[0], 1)); swoosh(c, 3, 36); c.set_source(g); c.fill(); g = C.LinearGradient(28, 0, 224, 0); g.add_color_stop_rgba(.2, 1, 1, 1, 0); g.add_color_stop_rgba(1, 1, 1, 1, .85); swoosh(c, 1, 9); c.set_source(g); c.fill()
        for x, y, r, a in ((58, 118, 21, -.3), (112, 70, 27, .2), (164, 176, 19, .4), (96, 186, 15, 0)): shape(c, p, x, y, r, None if k != 6 else (('#ffffff', RB[(int(x)) % 6], '#3a2a6a')), None, a)
        shoe(c, 200, 88, .92)
    im = img(s); sh = Image.new('RGBA', im.size, (10, 10, 60, 0)); sh.putalpha(im.getchannel('A').filter(ImageFilter.GaussianBlur(5)).point(lambda v: int(v * .55))); q = Image.new('RGBA', im.size); q.alpha_composite(sh, (0, 5)); q.alpha_composite(im); q.save(OUT + f'{k}.webp', quality=90, method=6)
W = Image.new('RGB', (256 * 8, 256 + 96), (40, 80, 190))
for k in range(8): i = Image.open(OUT + f'{k}.webp').convert('RGBA'); W.paste(i, (k * 256, 0), i)
for k, p in enumerate(('star', 'bubble', 'heart', 'snow', 'flame', 'bolt')): i = Image.open(OUT + f'p_{p}.webp').convert('RGBA'); W.paste(i, (k * 100, 256), i)
W.save('/tmp/trails.png')
