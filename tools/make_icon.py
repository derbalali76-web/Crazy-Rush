"""أيقونات التطبيق: وجه فوكسي من التصميم الأصلي كبيرًا على خلفية زرقاء. python3 tools/make_icon.py
الأيقونة المتكيفة في أندرويد لا يظهر منها عادةً إلا الوسط (72 من 108)، فالوجه كله داخله وما حوله امتداد حقيقي."""
import os, math
import cairocffi as C
import cv2
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'icon')
SRC = Image.open(os.path.join(R, 'icon_original_1254.png')).convert('RGB')
N = SRC.width


def disc(n, r=None, k=2):
    r = r or n / 2; c = n * k / 2
    m = Image.new('L', (n * k, n * k)); ImageDraw.Draw(m).ellipse((c - r * k, c - r * k, c + r * k - 1, c + r * k - 1), fill=255)
    return m.resize((n, n), Image.LANCZOS)


def back(S):
    """أزرق مشع بأشعة سرعة منحنية. الإحداثيات بوحدة dp (لوحة 108)."""
    s = C.ImageSurface(C.FORMAT_ARGB32, S, S); c = C.Context(s); c.scale(S / 108, S / 108)
    g = C.RadialGradient(54, 50, 3, 54, 54, 60)
    for p, col in ((0, (.62, .95, 1.)), (.30, (.16, .72, 1.)), (.62, (.05, .42, .95)), (1, (.05, .16, .62))): g.add_color_stop_rgb(p, *col)
    c.set_source(g); c.paint(); n = 14
    for i in range(n):
        a = 2 * math.pi * i / n + .12; w = math.pi / n * .92
        g = C.RadialGradient(54, 52, 14, 54, 52, 62); g.add_color_stop_rgba(0, 1, 1, 1, 0); g.add_color_stop_rgba(.45, .75, .95, 1, .30); g.add_color_stop_rgba(1, .45, .75, 1, .16)
        c.move_to(54, 52)
        for t in list(range(13)) + [-q for q in range(12, -1, -1)]:
            r = 90 * abs(t) / 12; q = a + .0065 * r + (w if t < 0 else 0); c.line_to(54 + r * math.cos(q), 52 + r * math.sin(q))
        c.close_path(); c.set_source(g); c.fill()
    a = np.frombuffer(bytes(s.get_data()), np.uint8).reshape(S, S, 4)[..., :3][..., ::-1]
    return Image.fromarray(a.copy()).convert('RGBA')


def fox(S, k=.50, cx=668, cy=590):
    """فوكسي من التصميم الأصلي (assets/icon/fox_cut.png، من tools/icon_cut.py)، بخط أبيض رفيع وظل."""
    f = cv2.imread(os.path.join(R, 'fox_cut.png'), cv2.IMREAD_UNCHANGED).astype(np.float32); f[..., :3] *= f[..., 3:] / 255
    z = k * S / 432; o = cv2.warpAffine(f, np.float32([[z, 0, S / 2 - cx * z], [0, z, S / 2 - cy * z]]), (S, S), flags=cv2.INTER_CUBIC)
    a = np.clip(o[..., 3:], 0, 255); rgb = np.clip(o[..., :3] / np.maximum(a / 255, 1e-3), 0, 255)
    h = cv2.cvtColor(rgb.astype(np.uint8), cv2.COLOR_BGR2HSV).astype(np.float32); h[..., 1:] = np.clip(h[..., 1:] * (1.06, 1.05), 0, 255)
    im = Image.fromarray(np.dstack([cv2.cvtColor(h.astype(np.uint8), cv2.COLOR_HSV2RGB), a[..., 0].astype(np.uint8)]), 'RGBA'); u = S / 432
    hard = Image.fromarray(cv2.dilate(np.array(im.getchannel('A')), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * round(4 * u) + 1,) * 2))).filter(ImageFilter.GaussianBlur(.8 * u))
    out = Image.new('RGBA', (S, S)); sh = Image.new('RGBA', (S, S), (4, 20, 90, 0))
    sh.putalpha(hard.filter(ImageFilter.GaussianBlur(7 * u)).point(lambda v: int(v * .62))); out.alpha_composite(ImageChops.offset(sh, 0, round(4 * u)))
    w = Image.new('RGBA', (S, S), (255, 255, 255, 0)); w.putalpha(hard); out.alpha_composite(w); out.alpha_composite(im); return out


ROUND = 97.4      # قطر دائرة الخلفية (dp): مشغّل هاتف علي يعرض اللوحة كلها بلا قص، فتظهر بحجم بقية الأيقونات تمامًا. القص العادي (72) لا يرى حافتها.


def adaptive():
    b, f = back(1296), fox(1296)
    f.putalpha(ImageChops.multiply(f.getchannel('A'), disc(1296, ROUND * 6))); b.putalpha(disc(1296, ROUND * 6))
    b.resize((432, 432), Image.LANCZOS).save(os.path.join(R, 'adaptive_bg_432.png')); f.resize((432, 432), Image.LANCZOS).save(os.path.join(R, 'adaptive_fg_432.png'))


def legacy():
    """الأجهزة القديمة: الدائرة نفسها. وصورة المتجر 512: مربع كامل يقصّه المتجر بنفسه."""
    q = back(1296); q.alpha_composite(fox(1296)); a = q.crop((180, 180, 1116, 1116))
    m = a.resize((192, 192), Image.LANCZOS); m.putalpha(disc(192)); m.save(os.path.join(R, 'main_192.png'))
    a.resize((512, 512), Image.LANCZOS).convert('RGB').save(os.path.join(R, 'icon_512.png'))


def mono():
    """رأس ثعلب بنظارة سباق بلون واحد (أيقونات أندرويد الملوّنة بلون الخلفية)."""
    k = 4
    s = C.ImageSurface(C.FORMAT_ARGB32, 432 * k, 432 * k); c = C.Context(s); c.scale(k, k); c.translate(216, 222); c.scale(0.86, 0.86)
    c.set_source_rgb(1, 1, 1); c.set_line_join(C.LINE_JOIN_ROUND); c.set_line_cap(C.LINE_CAP_ROUND)
    c.move_to(-104, -138)
    for p in ((-78, -112, -52, -84, -36, -76), (-14, -82, 14, -82, 36, -76), (52, -84, 78, -112, 104, -138), (116, -92, 116, -40, 102, 2), (118, 14, 126, 24, 132, 40), (96, 44, 74, 66, 52, 88), (34, 106, 16, 116, 0, 116), (-16, 116, -34, 106, -52, 88), (-74, 66, -96, 44, -132, 40), (-126, 24, -118, 14, -102, 2), (-116, -40, -116, -92, -104, -138)):
        c.curve_to(*p)
    c.set_line_width(14); c.stroke_preserve(); c.fill()
    c.set_operator(C.OPERATOR_DEST_OUT)
    for q in (-1, 1):                              # عدستا النظارة
        c.save(); c.translate(q * 44, -14); c.rotate(q * 0.10); c.scale(1.12, 0.92); c.arc(0, 0, 36, 0, 7); c.restore(); c.fill()
    c.set_line_width(13); c.move_to(-10, -18); c.line_to(10, -18); c.stroke()
    for q in (-1, 1):
        c.move_to(q * 84, -22); c.line_to(q * 122, -34); c.stroke()
    c.set_line_width(9); c.move_to(-34, 74); c.curve_to(-14, 92, 14, 92, 34, 74); c.stroke()
    c.save(); c.translate(0, 58); c.scale(1.35, 0.9); c.arc(0, 0, 12, 0, 7); c.restore(); c.fill()
    c.set_operator(C.OPERATOR_OVER)
    for q in (-1, 1):                              # لمعة داخل العدسة
        c.save(); c.translate(q * 44 - 10, -24); c.rotate(-0.6); c.scale(1.9, 0.75); c.arc(0, 0, 8, 0, 7); c.restore(); c.fill()
    a = np.frombuffer(bytes(s.get_data()), np.uint8).reshape(432 * k, 432 * k, 4)[..., 3]
    im = Image.new('RGBA', (432 * k, 432 * k), (255, 255, 255, 0)); im.putalpha(Image.fromarray(a.copy()))
    im.resize((432, 432), Image.LANCZOS).save(os.path.join(R, 'adaptive_mono_432.png'))


def boot():
    """شاشة الإقلاع: شعار اللعبة على لون القائمة بدل شعار المحرك."""
    w, h = 1600, 720
    c = Image.new('RGB', (w, h), (13, 26, 74))
    g = Image.new('L', (w, h)); ImageDraw.Draw(g).ellipse((w / 2 - 520, h / 2 - 330, w / 2 + 520, h / 2 + 330), fill=150)
    g = Image.fromarray(cv2.GaussianBlur(np.array(g), (0, 0), 90))
    c.paste(Image.new('RGB', (w, h), (44, 88, 214)), (0, 0), g)
    l = Image.open(os.path.join(R, '..', 'ui', 'hud', 'logo.png')).convert('RGBA'); l = l.resize((720, round(720 * l.height / l.width)), Image.LANCZOS)
    c.paste(l, ((w - l.width) // 2, (h - l.height) // 2), l)
    c.save(os.path.join(R, 'boot.png'))


adaptive(); legacy(); mono(); boot()
