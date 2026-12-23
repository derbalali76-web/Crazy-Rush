"""سماء المدينة (panorama 2:1): ليل بنفسجي أزرق، قمر، نجوم، سحب خفيفة، وأفق ناطحات سحاب بنوافذ مضيئة."""
import numpy as np, cv2, os
O = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/city"); W, H = 2048, 1024; q = np.random.default_rng(8)
v = np.linspace(0, 1, H, dtype=np.float32); el = np.clip((.5 - v) * 2, 0, 1)
K = [(0, (196, 84, 186)), (.05, (150, 66, 178)), (.14, (92, 52, 164)), (.32, (44, 38, 128)), (.60, (22, 24, 86)), (1, (12, 14, 56))]
im = np.stack([np.interp(el, [k[0] for k in K], [k[1][c] for k in K]) for c in range(3)], 1).astype(np.float32)[:, None, :].repeat(W, 1)
def per(fx, fy, seed, oc=5):
    r = np.random.default_rng(seed); o = np.zeros((H, W), np.float32); a = 1.
    for k in range(oc): nx, ny = fx * 2 ** k, max(2, fy * 2 ** k); g = r.random((ny + 3, nx)).astype(np.float32); g = np.c_[g, g[:, :3]]; o += a * cv2.resize(g, None, fx=W / nx, fy=H / ny, interpolation=cv2.INTER_CUBIC)[:H, W // nx:W // nx + W]; a *= .52
    return (o - o.mean()) / o.std()
A = per(8, 14, 3); d = np.clip((A * .7 + np.exp(-((el[:, None] - .26) / .16) ** 2) * 1.2 - .95) / 1.3, 0, 1)[..., None] * .55; im = im * (1 - d) + np.array((168, 92, 190), np.float32) * d
for _ in range(900): x, y = q.integers(0, W), int(q.uniform(0, 400)); b = q.uniform(60, 230); cv2.circle(im, (int(x), y), 1 if q.random() < .10 else 0, (b, b, min(b * 1.1, 255)), -1)
mx, my = 1240, 250; yy, xx = np.mgrid[0:H, 0:W]; r = np.hypot((xx - mx) * np.cos(np.pi * (.5 - my / H)), yy - my); im += (np.exp(-r / 60)[..., None] * np.array((120, 110, 190))).astype(np.float32); m = np.clip(44 - r + .5, 0, 1)[..., None]; cr = np.zeros((H, W), np.float32)
for dx, dy, s in ((-14, -10, 11), (12, 6, 8), (-6, 18, 7), (18, -18, 6)): cr += (np.hypot((xx - mx - dx) , yy - my - dy) < s) * .10
im = im * (1 - m) + (np.array((250, 244, 255), np.float32) * (1 - cv2.GaussianBlur(cr, (0, 0), 2))[..., None]) * m
im = im.clip(0, 255).astype(np.uint8)
for (h0, h1, c, wc, n, den) in ((26, 92, (96, 54, 150), .30, 150, .16), (16, 66, (58, 38, 112), .55, 120, .26), (8, 40, (34, 26, 78), .85, 110, .34)):
    x = 0
    while x < W:
        w = int(q.uniform(10, 26)); h = int(q.uniform(h0, h1) * (1.35 if q.random() < .12 else 1)); top = 514 - h; cv2.rectangle(im, (x, top), (min(x + w, W - 1), 516), c, -1)
        if q.random() < .3: cv2.line(im, (x + w // 2, top - int(q.uniform(6, 18))), (x + w // 2, top), c, 1)
        for yy0 in range(top + 3, 514, 4):
            for xx0 in range(x + 2, min(x + w - 1, W - 1), 3):
                if q.random() < den: k = [(255, 200, 120), (120, 220, 255), (255, 120, 210)][q.choice(3, p=[.7, .18, .12])]; im[yy0:yy0 + 2, xx0] = (np.array(k) * wc + np.array(c) * (1 - wc)).astype(np.uint8)
        x += w + int(q.uniform(0, 4))
im[H // 2 + 3:] = (42, 22, 70); cv2.imwrite(f"{O}/sky.webp", im[:, :, ::-1], [cv2.IMWRITE_WEBP_QUALITY, 90]); cv2.imwrite("/tmp/sky.jpg", im[100:560, :, ::-1])
