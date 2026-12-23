"""سماء الصحراء (panorama 2:1): أزرق عميق، غيوم ركامية مظللة، هالة شمس. تُولّد مرة واحدة وتُعرض بلا تكلفة."""
import numpy as np, cairocffi as C, cv2, os, math
O = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/desert"); W, H = 2048, 1024; r = np.random.default_rng(33)
v = np.linspace(0, 1, H)[:, None]; el = np.clip((0.5 - v) * 2, 0, 1)            # 0 أفق .. 1 سمت
def mix(a, b, t): return np.array(a) * (1 - t) + np.array(b) * t
t = np.clip(el / .55, 0, 1) ** .75
sky = np.where(t[..., None] < .45, mix((255, 226, 176), (128, 200, 246), (t / .45)[..., None]), mix((128, 200, 246), (28, 108, 214), ((t - .45) / .55).clip(0, 1)[..., None]))
sky = np.repeat(sky, W, 1).astype(np.uint8)
def fbm(h, w, s, seed):
    q = np.random.default_rng(seed); o = np.zeros((h, w), np.float32); a = 1.
    for k in range(5): n = int(s * 2 ** k); o += a * cv2.resize(q.random((max(2, n * h // w + 2), n + 2)).astype(np.float32), (w, h), interpolation=cv2.INTER_CUBIC); a *= .52
    return (o - o.mean()) / o.std()
def cloud(dst, x, y, w, h, n, sd, op=1., haze=0.):
    """غيمة ركامية: حقل ارتفاع من كتل كروية + ضجيج، ثم إضاءة من أعلى اليسار"""
    q = np.random.default_rng(sd); bw, bh = int(w * 1.5), int(h * 2.0); Z = np.zeros((bh, bw), np.float32); yy, xx = np.mgrid[0:bh, 0:bw].astype(np.float32); cy = bh * .80
    warp = fbm(bh, bw, max(4, w / 40), sd + 1); warp2 = fbm(bh, bw, max(4, w / 40), sd + 2); X = xx + warp * h * .045; Y = yy + warp2 * h * .045
    for i in range(n):
        u = q.uniform(-1, 1); top = 1 - abs(u) ** 1.6; z = q.uniform(0, 1) ** .8; rr = h * (.21 + .20 * top) * q.uniform(.75, 1.2) * (1.05 - .35 * z); px = bw / 2 + u * w * .40; py = cy - z * h * top * .85 - rr * .3
        d2 = (X - px) ** 2 + ((Y - py) * 1.1) ** 2; Z = np.maximum(Z, np.sqrt(np.maximum(rr * rr - d2, 0)) + (d2 < rr * rr) * h * .10 * (1 - z))
    A = cv2.GaussianBlur(Z, (0, 0), h * .02); Z = cv2.GaussianBlur(Z, (0, 0), h * .045) + fbm(bh, bw, max(6, w / 16), sd + 3) * h * .006; Z = Z.astype(np.float32)
    gx, gy = cv2.Sobel(Z, cv2.CV_32F, 1, 0, scale=.125), cv2.Sobel(Z, cv2.CV_32F, 0, 1, scale=.125); nz = 1 / np.sqrt(gx * gx + gy * gy + 1); li = (gx * .42 + gy * .72 + .55) * nz
    up = ((cy - yy) / h).clip(0, 1); k = (li * .85 + up * .42 - .16).clip(0, 1); k = k * k * (3 - 2 * k)
    al = np.clip((A - h * .015) / (h * .16), 0, 1); al = al * al * (3 - 2 * al) * np.clip((cy + h * .10 - yy) / (h * .22), 0, 1)
    col = np.array([148, 184, 232], np.float32) * (1 - k[..., None]) + np.array([255, 253, 247], np.float32) * k[..., None]; col = col * (1 - haze) + np.array([206, 232, 250], np.float32) * haze
    x0, y0 = int(x - bw / 2), int(y - cy); ix = np.arange(x0, x0 + bw) % W; iy = np.arange(y0, y0 + bh); ok = (iy >= 0) & (iy < H); al = (al * op)[ok][..., None]
    sub = dst[np.ix_(iy[ok], ix)]; dst[np.ix_(iy[ok], ix)] = sub * (1 - al) + col[ok] * al
im = sky.astype(np.float32)
for i in range(7): cloud(im, W * (i + r.uniform(.1, .9)) / 7, 512 - r.uniform(230, 320), r.uniform(200, 340), r.uniform(50, 80), 16, 300 + i, .8, .1)
for i in range(15): cloud(im, W * (i + r.uniform(0, 1)) / 15, 512 - r.uniform(40, 66), r.uniform(150, 300), r.uniform(26, 44), 18, 100 + i, .8, .45)
for i in range(9): cloud(im, W * (i + r.uniform(.1, .9)) / 9, 512 - r.uniform(100, 150), r.uniform(230, 400), r.uniform(80, 130), 30, 200 + i, .98, .06)
im = im.clip(0, 255).astype(np.uint8); im[H // 2 + 3:] = (226, 176, 116)
cv2.imwrite(f"{O}/sky.webp", im[:, :, ::-1], [cv2.IMWRITE_WEBP_QUALITY, 92]); cv2.imwrite("/tmp/sky.jpg", im[180:530, :, ::-1])
