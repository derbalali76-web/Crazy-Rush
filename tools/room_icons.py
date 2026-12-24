"""أيقونات غرفة الواي فاي (cairo) + استبدال شارة البلوتوث في صورة القائمة. python3 tools/room_icons.py"""
import math, os
import cairocffi as C
import numpy as np
from PIL import Image

R = os.path.join(os.path.dirname(__file__), '..', 'assets', 'ui')
N = 256


def surf(n=N):
    s = C.ImageSurface(C.FORMAT_ARGB32, n, n)
    c = C.Context(s); c.scale(n / 256.0, n / 256.0)
    c.set_line_cap(C.LINE_CAP_ROUND); c.set_line_join(C.LINE_JOIN_ROUND)
    return s, c


def img(s):
    a = np.frombuffer(bytes(s.get_data()), np.uint8).reshape(s.get_height(), s.get_width(), 4).astype(np.float32)
    al = a[..., 3:4]
    rgb = np.where(al > 0, a[..., 2::-1] * 255.0 / np.maximum(al, 1), 0)
    return Image.fromarray(np.concatenate([rgb, al], 2).clip(0, 255).astype(np.uint8), 'RGBA')


def hexc(h):
    return [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]


def lg(x0, y0, x1, y1, *st):
    g = C.LinearGradient(x0, y0, x1, y1)
    for o, h, *a in st:
        g.add_color_stop_rgba(o, *hexc(h), a[0] if a else 1)
    return g


def rrect(c, x, y, w, h, r):
    c.new_sub_path()
    c.arc(x + w - r, y + r, r, -math.pi / 2, 0); c.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    c.arc(x + r, y + h - r, r, math.pi / 2, math.pi); c.arc(x + r, y + r, r, math.pi, 1.5 * math.pi)
    c.close_path()


def outline(c, w=12, col='0a1450'):
    c.set_line_width(w); c.set_source_rgb(*hexc(col)); c.stroke_preserve()


def waves(c, x, y, r, w, n=3, fill=('ffffff', 'bfefff'), dot=True, spread=0.80, o=9):
    """موجات واي فاي رأسها عند (x, y) إلى الأعلى."""
    for pas in (0, 1):
        for k in range(n):
            rr = r * (k + 1) / n
            c.new_sub_path(); c.arc(x, y, rr, -math.pi / 2 - spread, -math.pi / 2 + spread)
            c.set_line_width(w + (2 * o if pas == 0 else 0))
            c.set_source(C.SolidPattern(*hexc('0a1450')) if pas == 0 else lg(0, y - r, 0, y, (0, fill[0]), (1, fill[1])))
            c.stroke()
        if dot:
            c.new_sub_path(); c.arc(x, y, w * 0.72 + (o if pas == 0 else 0), 0, 7)
            c.set_source_rgb(*hexc('0a1450' if pas == 0 else fill[1])); c.fill()


def phone(c, x, y, w, h, a=0.0):
    c.save(); c.translate(x, y); c.rotate(a)
    rrect(c, -w / 2, -h / 2, w, h, w * 0.17); outline(c, 14)
    c.set_source(lg(-w / 2, 0, w / 2, 0, (0, 'f4f7ff'), (1, 'aab6dc'))); c.fill()
    rrect(c, -w * 0.41, -h * 0.43, w * 0.82, h * 0.80, w * 0.08)
    c.set_source(lg(0, -h / 2, 0, h / 2, (0, '2aa8ff'), (0.55, '7a5cff'), (1, 'ff8ad0'))); c.fill()
    c.arc(0, h * 0.435, w * 0.055, 0, 7); c.set_source_rgb(*hexc('4a5a9a')); c.fill()
    c.restore()


def save(s, n, size=192):
    img(s).resize((size, size), Image.LANCZOS).save(os.path.join(R, 'room', n + '.webp'), quality=92, method=6)


def main():
    os.makedirs(os.path.join(R, 'room'), exist_ok=True)
    s, c = surf(); waves(c, 128, 196, 150, 26); save(s, 'wifi')
    s, c = surf(); phone(c, 128, 168, 92, 150); waves(c, 128, 92, 78, 15, 3, ('9dff7a', '35d84a'), False, 0.95, 8); save(s, 'host')
    s, c = surf()      # بحث
    c.move_to(168, 168); c.line_to(222, 222); c.set_line_width(52); c.set_source_rgb(*hexc('0a1450')); c.stroke_preserve()
    c.set_line_width(32); c.set_source(lg(160, 160, 230, 230, (0, 'ffd23a'), (1, 'ff8a1a'))); c.stroke()
    c.arc(112, 112, 76, 0, 7); c.set_line_width(44); c.set_source_rgb(*hexc('0a1450')); c.stroke_preserve()
    c.set_source(lg(40, 40, 180, 180, (0, 'bfeaff'), (1, '3a9cff'))); c.fill_preserve()
    c.set_line_width(24); c.set_source(lg(0, 30, 0, 200, (0, 'ffffff'), (1, 'b8c6ee'))); c.stroke()
    waves(c, 112, 142, 58, 11, 2, ('ffffff', 'ffffff'), True, 0.8, 0); save(s, 'join')
    s, c = surf()      # تاج المضيف
    c.move_to(36, 190); c.line_to(22, 86); c.line_to(80, 128); c.line_to(128, 50); c.line_to(176, 128); c.line_to(234, 86); c.line_to(220, 190); c.close_path()
    outline(c, 26, '5a2a00'); c.set_source(lg(0, 50, 0, 200, (0, 'fff07a'), (0.5, 'ffc21a'), (1, 'f08a00'))); c.fill()
    for x, y in ((22, 80), (128, 44), (234, 80)):
        c.arc(x + (6 if x < 50 else -6 if x > 200 else 0), y, 17, 0, 7); outline(c, 12, '5a2a00'); c.set_source_rgb(*hexc('fff2a0')); c.fill()
    for x, h in ((78, '3ab8ff'), (128, 'ff4a6a'), (178, '3ab8ff')):
        c.arc(x, 164, 12, 0, 7); c.set_source_rgb(*hexc(h)); c.fill()
    save(s, 'crown', 128)
    s, c = surf()      # الحاسوب
    c.move_to(128, 62); c.line_to(128, 30); c.set_line_width(22); c.set_source_rgb(*hexc('0a1450')); c.stroke_preserve(); c.set_line_width(9); c.set_source_rgb(*hexc('c8d4ff')); c.stroke()
    c.arc(128, 28, 15, 0, 7); outline(c, 12); c.set_source_rgb(*hexc('ffd23a')); c.fill()
    for x in (26, 206):
        rrect(c, x, 112, 24, 62, 10); outline(c, 12); c.set_source_rgb(*hexc('7f92d8')); c.fill()
    rrect(c, 44, 60, 168, 156, 44); outline(c, 16); c.set_source(lg(0, 60, 0, 216, (0, 'e8eeff'), (1, '8fa2e6'))); c.fill()
    rrect(c, 66, 92, 124, 66, 28); c.set_source_rgb(*hexc('142268')); c.fill()
    for x in (100, 156):
        c.arc(x, 125, 14, 0, 7); c.set_source_rgb(*hexc('5cf0ff')); c.fill()
    c.move_to(100, 184); c.line_to(156, 184); c.set_line_width(10); c.set_source_rgb(*hexc('3a4c9e')); c.stroke()
    save(s, 'bot')
    # بطاقة القائمة: موجات واي فاي مكان رمز البلوتوث
    p = os.path.join(R, 'menu_clean.png')
    m = Image.open(p).convert('RGB')
    k = 4; cx, cy, r = 1518, 643, 44
    s = C.ImageSurface(C.FORMAT_ARGB32, 2 * r * k, 2 * r * k); c = C.Context(s); c.scale(k, k); c.translate(r, r)
    c.set_line_cap(C.LINE_CAP_ROUND)
    g = C.RadialGradient(0, 0, 0, 0, 0, 39)
    for o, h, a in ((0, '0a8a5a', 1), (0.80, '067a3c', 1), (0.90, '5affd8', 1), (0.95, '2ad8c0', .9), (1, '14a012', 0)):
        g.add_color_stop_rgba(o, *hexc(h), a)
    c.arc(0, 0, 40, 0, 7); c.set_source(g); c.fill()
    c.scale(0.235, 0.235); waves(c, 0, 72, 128, 24, 3, ('ffffff', 'd8fff0'), True, 0.80, 9)
    ic = img(s).resize((2 * r, 2 * r), Image.LANCZOS)
    m.paste(ic, (cx - r, cy - r), ic)
    m.save(p)


main()
