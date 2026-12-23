"""سماء غروب بركاني (panorama 2:1): بنفسجي إلى برتقالي، سحب رماد مضاءة من الأسفل، وجبال داكنة عند الأفق."""
import numpy as np, cv2, os
O = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/volcano"); W, H = 2048, 1024
v = np.linspace(0, 1, H, dtype=np.float32)[:, None]; el = np.clip((.5 - v) * 2, 0, 1)
K = [(0, (255, 176, 92)), (.06, (255, 138, 84)), (.16, (228, 92, 112)), (.32, (142, 62, 150)), (.60, (74, 40, 128)), (1, (40, 24, 88))]
im = np.stack([np.interp(el[:, 0], [k[0] for k in K], [k[1][c] for k in K]) for c in range(3)], 1).astype(np.float32)[:, None, :].repeat(W, 1)
def per(h, w, fx, fy, seed, oc=5):
    q = np.random.default_rng(seed); o = np.zeros((h, w), np.float32); a = 1.
    for k in range(oc): nx, ny = fx * 2 ** k, max(2, fy * 2 ** k); g = q.random((ny + 3, nx)).astype(np.float32); g = np.c_[g, g[:, :3]]; big = cv2.resize(g, None, fx=w / nx, fy=h / ny, interpolation=cv2.INTER_CUBIC)[:h, w // nx:w // nx + w]; o += a * big; a *= .52
    return (o - o.mean()) / o.std()
A = per(H, W, 7, 9, 3); B = per(H, W, 13, 22, 9)
band = np.exp(-((el - .20) / .15) ** 2) + .75 * np.exp(-((el - .52) / .20) ** 2); d = np.clip((A * .62 + B * .30 + band * 1.5 - 1.25) / 1.1, 0, 1); d = d * d * (3 - 2 * d)
up = np.roll(cv2.GaussianBlur(np.c_[d[:, -40:], d, d[:, :40]].astype(np.float32), (0, 0), 7)[:, 40:-40], -16, 0); lit = np.clip((d - up) * 1.8 + .28 + .35 * np.exp(-el / .22), 0, 1)[..., None]
col = np.array((66, 36, 84), np.float32) * (1 - lit) + np.array((255, 158, 96), np.float32) * lit; im = im * (1 - d[..., None] * .88) + col * d[..., None] * .88
def tile(n, seed): q = np.random.default_rng(seed); a = q.random(n); a = np.r_[a, a[:4]]; x = np.arange(W) / W * n; i = x.astype(int); f = x - i; f = f * f * (3 - 2 * f); return a[i] * (1 - f) + a[i + 1] * f
yy = np.arange(H)[:, None]
for hh, c, n, s, hz in ((86, (112, 56, 110), 9, 5, .45), (50, (66, 34, 78), 17, 8, .15)):
    p = sum((1 - np.abs(tile(n * 2 ** o, s * 10 + o) * 2 - 1)) * .5 ** o for o in range(5)); p = (p - p.min()) / (p.max() - p.min()); top = 516 - hh * (.15 + .85 * p); al = np.clip(yy - top[None] + .5, 0, 1)[..., None]; dep = np.clip((yy - top[None]) / hh, 0, 1)[..., None]; cc = np.array(c) * (1 - dep * .5) + np.array((255, 130, 84)) * dep * .5; im = im * (1 - al) + (cc * (1 - hz) + np.array((236, 112, 100)) * hz) * al
im[:, -160:] += (im[:, :1] - im[:, -1:]) * np.linspace(0, 1, 160)[None, :, None]; im[H // 2 + 4:] = (110, 54, 84); im = im.clip(0, 255).astype(np.uint8); cv2.imwrite(f"{O}/sky.webp", im[:, :, ::-1], [cv2.IMWRITE_WEBP_QUALITY, 90]); cv2.imwrite("/tmp/sky.jpg", im[100:560, :, ::-1])
