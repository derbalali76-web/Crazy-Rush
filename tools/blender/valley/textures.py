"""نسيج الفرشاة والتراب والعشب والأفق (مرسومة بالكود، متكررة بلا حواف)."""
import numpy as np, os, math
import cairocffi as C
from PIL import Image
O = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/valley"); r = np.random.default_rng(3)
def fbm(n, octs=5, s0=4, seed=1):
    q = np.random.default_rng(seed); out = np.zeros((n, n)); a = 1; t = 0
    for o in range(octs):
        k = s0 * 2 ** o; g = q.random((k, k)); x = np.arange(n) * k / n; i = x.astype(int); f = x - i; f = f * f * (3 - 2 * f); j = (i + 1) % k; i %= k
        out += a * ((g[np.ix_(i, i)] * (1 - f) + g[np.ix_(i, j)] * f) * (1 - f)[:, None] + (g[np.ix_(j, i)] * (1 - f) + g[np.ix_(j, j)] * f) * f[:, None]); t += a; a *= .55
    return out / t
def surf(n): s = C.ImageSurface(C.FORMAT_ARGB32, n, n); return s, C.Context(s)
def arr(s): n = s.get_width(); h = s.get_height(); return np.frombuffer(bytes(s.get_data()), np.uint8).reshape(h, n, 4)[:, :, [2, 1, 0]].copy()
def wrap(n, x, y, m, fn):
    for dx in (-n, 0, n):
        for dy in (-n, 0, n):
            if -m < x + dx < n + m and -m < y + dy < n + m: fn(x + dx, y + dy)
# ضربات فرشاة رمادية
n = 256; s, c = surf(n); c.set_source_rgb(.5, .5, .5); c.paint()
for i in range(620):
    x, y = r.uniform(0, n, 2); v = r.uniform(.22, .80); L = r.uniform(10, 34); a = r.normal(1.35, .45); w = r.uniform(3, 9)
    def f(X, Y): c.set_source_rgba(v, v, v, .28); c.set_line_width(w); c.set_line_cap(C.LINE_CAP_ROUND); c.move_to(X, Y); c.rel_curve_to(L * .3 * math.cos(a), L * .3 * math.sin(a), L * .6 * math.cos(a + .2), L * .6 * math.sin(a + .2), L * math.cos(a), L * math.sin(a)); c.stroke()
    wrap(n, x, y, 50, f)
g = arr(s)[:, :, 0].astype(float) * .7 + fbm(n, 5, 4, 2) * 255 * .3; g = (g - g.mean()) / g.std() * 34 + 128; Image.fromarray(np.clip(g, 0, 255).astype(np.uint8)).save(f"{O}/grain.png")
# تراب رملي ناعم ببقع وحصى
n = 512; b = fbm(n, 5, 3, 5); f2 = fbm(n, 4, 16, 6); base = np.array([206, 146, 92.]); col = base * (0.86 + .28 * b)[:, :, None] * (0.96 + .08 * f2)[:, :, None]; s = C.ImageSurface.create_for_data(bytearray(np.dstack([col[:, :, ::-1], np.full((n, n), 255.)]).clip(0, 255).astype(np.uint8).tobytes()), C.FORMAT_ARGB32, n, n); c = C.Context(s)
def ell(x, y, a, b2, t, rgba): c.save(); c.translate(x, y); c.rotate(t); c.scale(a, b2); c.arc(0, 0, 1, 0, 6.3); c.restore(); c.set_source_rgba(*rgba); c.fill()
for i in range(26):
    x, y = r.uniform(0, n, 2); a = r.uniform(18, 52); t = r.normal(1.57, .3); d = r.random() < .55; wrap(n, x, y, 60, lambda X, Y: ell(X, Y, a, a * .45, t, (.52, .32, .18, .11) if d else (1, .86, .62, .12)))
for i in range(60):
    x, y = r.uniform(0, n, 2); a = r.uniform(2.5, 9); t = r.uniform(0, 3); k = r.uniform(.75, 1)
    def f(X, Y): ell(X + 1.5, Y + 2.5, a * 1.08, a * .74, t, (.36, .22, .13, .5)); ell(X, Y, a, a * .66, t, (.72 * k, .60 * k, .48 * k, 1)); ell(X - a * .2, Y - a * .2, a * .55, a * .32, t, (.92 * k, .82 * k, .68 * k, .8))
    wrap(n, x, y, 20, f)
Image.fromarray(arr(s)).save(f"{O}/dirt.png")
# عشب: خصل فرشاة متراكبة
b = fbm(n, 4, 3, 9); s, c = surf(n); c.set_source_rgb(.36, .60, .16); c.paint()
P = [(r.uniform(0, n), r.uniform(0, n)) for _ in range(5200)]; P.sort(key=lambda p: r.random())
for i, (x, y) in enumerate(P):
    k = b[int(y) % n, int(x) % n]; q = i / len(P); L = r.uniform(9, 19); a = -1.57 + r.normal(0, .5); u = np.clip((k - .35) * 1.7 + r.normal(0, .13) + q * .25, 0, 1); co = np.array([.27, .52, .12]) * (1 - u) + np.array([.62, .82, .25]) * u
    def f(X, Y): dx, dy = L * math.cos(a), L * math.sin(a); w = 2.1; c.move_to(X - w, Y); c.curve_to(X - w * .6, Y + dy * .5, X + dx * .6, Y + dy * .8, X + dx, Y + dy); c.curve_to(X + dx * .6 + w, Y + dy * .7, X + w, Y + dy * .4, X + w, Y); c.close_path(); c.set_source_rgba(*co, .85); c.fill()
    wrap(n, x, y, 24, f)
Image.fromarray(arr(s)).save(f"{O}/grass.png")
# أفق دائري: تلال وغابات متدرجة بالضباب (يتكرر أفقيًا)
W, H = 2048, 384; s = C.ImageSurface(C.FORMAT_ARGB32, W, H); c = C.Context(s); L = [((.62, .80, .93), 150, 60, 5), ((.50, .73, .82), 205, 52, 7), ((.38, .66, .62), 255, 40, 9), ((.30, .60, .38), 300, 30, 12)]
for i, (co, y0, amp, fr) in enumerate(L):
    ph = r.uniform(0, 6.28, 4); Y = lambda x: y0 - amp * (.55 * math.sin(2 * math.pi * x / W * (fr // 2 + 1) + ph[0]) + .3 * math.sin(2 * math.pi * x / W * fr + ph[1]) + .15 * math.sin(2 * math.pi * x / W * fr * 2 + ph[2]))
    c.move_to(0, H); [c.line_to(x, Y(x % W)) for x in range(0, W + 1, 4)]; c.line_to(W, H); c.close_path(); g = C.LinearGradient(0, y0 - amp, 0, H); g.add_color_stop_rgba(0, *co, 1); g.add_color_stop_rgba(1, *(np.array(co) * .55 + np.array([.72, .88, .95]) * .45), 1); c.set_source(g); c.fill()
    for k in range(170 if i else 60):
        x = r.uniform(0, W); h = r.uniform(12, 24) * (.7 + .28 * i)
        for X in (x - W, x, x + W):
            if not -40 < X < W + 40: continue
            yy = Y(x) + 3; c.set_source_rgba(*(np.array(co) * r.uniform(.80, .93)), 1)
            if k % 3: 
                for t in range(3): c.move_to(X, yy - h * (.45 + .27 * t)); q = h * (.36 - .09 * t); c.line_to(X - q, yy - h * .22 * t); c.line_to(X + q, yy - h * .22 * t); c.close_path(); c.fill()
            else: c.arc(X, yy - h * .4, h * .42, 0, 6.3); c.fill(); c.arc(X + h * .3, yy - h * .25, h * .3, 0, 6.3); c.fill()
a = np.frombuffer(bytes(s.get_data()), np.uint8).reshape(H, W, 4)[:, :, [2, 1, 0, 3]]; Image.fromarray(a.copy(), "RGBA").save(f"{O}/horizon.png")
