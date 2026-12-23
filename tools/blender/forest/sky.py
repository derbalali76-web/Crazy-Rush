"""سماء الغابة: غسق فيروزي مضيء خلف طبقات أشجار ضبابية، ونجوم قليلة وقمر كبير."""
import numpy as np, cv2, os
O = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/forest"); W, H = 2048, 1024; r = np.random.default_rng(9)
v = np.linspace(0, 1, H)[:, None]; el = np.clip((.5 - v) * 2, 0, 1)
A = np.array([[126, 236, 226], [58, 178, 196], [26, 92, 150], [18, 38, 96]], np.float32); t = np.clip(el / .62, 0, 1) ** .8 * 3; i = np.clip(t.astype(int), 0, 2); f = (t - i)
im = np.repeat(A[i[:, 0]][:, None] * (1 - f[:, :, None]) + A[i[:, 0] + 1][:, None] * f[:, :, None], W, 1)
for _ in range(420):
    x, y = r.integers(0, W), int(r.uniform(0, 1) ** 1.2 * 400); a = r.uniform(.3, 1.); cv2.circle(im, (int(x), y), 1 if a < .85 else 2, tuple(float(c) for c in im[y, x] * (1 - a) + 255 * a), -1, cv2.LINE_AA)
mx, my = 560, 330; g = np.zeros((H, W), np.float32); cv2.circle(g, (mx, my), 40, 1., -1, cv2.LINE_AA); gl = cv2.resize(cv2.GaussianBlur(cv2.resize(g, (W // 4, H // 4)), (0, 0), 22), (W, H)); im += (gl * 560)[..., None] * np.array([.55, .9, .8]); im = im * (1 - g[..., None]) + np.array([236, 255, 240]) * g[..., None]
def layer(base, amp, col, n, sd):
    q = np.random.default_rng(sd); m = np.zeros((H, W), np.uint8)
    for k in range(n):
        x = (k + q.uniform(-.4, .4)) * W / n; h = amp * q.uniform(.55, 1.15); w = W / n * q.uniform(.5, .85); y = H // 2 + 6; e = [(q.uniform(-1, 1), q.uniform(.6, 1), q.uniform(.35, .55), q.uniform(.14, .24)) for _ in range(7)]
        for dx in (-W, 0, W):
            cv2.rectangle(m, (int(x + dx - w * .07), int(y - base - h * .5)), (int(x + dx + w * .07), y), 255, -1)
            for a, e1, e2, e3 in e: cv2.ellipse(m, (int(x + dx + a * w * .7), int(y - base - h * (.55 + .4 * (1 - abs(a)) * e1))), (int(w * e2), int(h * e3)), 0, 0, 360, 255, -1, cv2.LINE_AA)
    cv2.rectangle(m, (0, H // 2 - int(base)), (W, H // 2 + 6), 255, -1); a = cv2.GaussianBlur(m, (0, 0), 1.2).astype(np.float32)[..., None] / 255; fade = np.clip((H // 2 + 6 - np.arange(H)) / (base + amp), 0, 1)[:, None, None]; c = np.array(col, np.float32) * (.55 + .45 * fade) + np.array([96, 214, 210]) * (.45 * (1 - fade)); return im * (1 - a) + c * a
im = layer(20, 120, (64, 176, 186), 26, 1); im = layer(12, 88, (40, 138, 152), 34, 2); im = layer(6, 58, (22, 96, 112), 44, 3)
im = im.clip(0, 255).astype(np.uint8); im[H // 2 + 3:] = (40, 128, 134)
cv2.imwrite(f"{O}/sky.webp", im[:, :, ::-1], [cv2.IMWRITE_WEBP_QUALITY, 92]); cv2.imwrite("/tmp/sky.jpg", im[180:530, :, ::-1])
