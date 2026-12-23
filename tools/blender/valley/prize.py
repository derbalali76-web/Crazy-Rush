"""صندوق المكافأة: علبة هدية صغيرة لؤلؤية مستديرة الحواف بشريط ذهبي رفيع وفيونكة وجوهرة. ألفا اللون: 1 لؤلؤ، 0.5 ذهب، 0 جوهرة مضيئة."""
import sys, os, math, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import valley_kit as K
from valley_kit import M, hx, mix, tube
m = M(); S = np.array([.40, .40, .37]); P = 5.0
nrm = lambda d: d / (np.sum(np.abs(d) ** P, -1, keepdims=True) ** (1 / P))
A, B = hx("e6c8ff"), hx("7a4cf0")
def shell(n, sc, cz, zlo=-1.01, zhi=1.01, col=(B, A), a=1.):
    """مكعب مكوّر من ست شبكات"""
    for ax in range(3):
        for sg in (-1, 1):
            g = np.linspace(-1, 1, n); V = []
            for i in g:
                for j in g: d = np.zeros(3); d[ax] = sg; d[(ax + 1) % 3] = math.tan(i * math.pi / 4); d[(ax + 2) % 3] = math.tan(j * math.pi / 4); V.append(nrm(d))
            V = np.array(V); F = [[i * n + j, (i + 1) * n + j, (i + 1) * n + j + 1, i * n + j + 1][::sg] for i in range(n - 1) for j in range(n - 1)]
            t = np.clip(V[:, 2:3] * .5 + .5, 0, 1); m.add(V * S * sc + [0, 0, cz], F, mix(col[0], col[1], t), a)
shell(8, 1.0, 0)
G, GL = hx("f2b02a"), hx("ffe28a")
def band(ax, w, sc):
    n = 36; V = []; C = []
    for k in range(n):
        t = 2 * math.pi * k / n; d = np.zeros(3); d[ax] = 0; d[(ax + 1) % 3] = math.cos(t); d[(ax + 2) % 3] = math.sin(t); p = nrm(d) * S
        for off, q in ((-w, 1.0), (-w, sc), (w, sc), (w, 1.0)): r = p * q; r[ax] = off; V.append(r); C.append(G if q == 1.0 else GL)
    F = [[k * 4 + i, ((k + 1) % n) * 4 + i, ((k + 1) % n) * 4 + i + 1, k * 4 + i + 1] for k in range(n) for i in range(3)]; m.add(V, F, np.array(C), .5)
band(0, .055, 1.045); band(1, .055, 1.045); band(2, .040, 1.035)
z = S[2] * 1.02
for sg in (-1, 1):      # فيونكة
    for tilt, L, w in ((0., .30, .062), (1.57, .22, .050)):
        c, s = math.cos(tilt), math.sin(tilt); Q = [(0, .03), (.45, .20), (.95, .22), (1.0, .10), (.55, .03), (0, .03)]; tube(m, [[sg * q * L * c, sg * q * L * s, z + h * 1.05] for q, h in Q], [w * .55, w, w * 1.1, w * 1.1, w, w * .55], 8, (G, G, GL), a=.5, rough=0)
K.blob(m, [0, 0, z + .06], .075, 2, (1, 1, .85), 0., 1., (G, GL, GL), .5)
for ax in (0, 1):      # جوهرة على كل واجهة
    for sg in (-1, 1):
        o = np.zeros(3); o[ax] = sg * S[ax] * 1.05; u = np.zeros(3); u[1 - ax] = 1; w = np.array([0, 0, 1.]); nn = np.zeros(3); nn[ax] = sg; n = 8
        for r, dz, col, a in ((.135, .0, G, .5), (.10, .025, hx("ff5ac8"), 0.)):
            V = [o + nn * (dz + .045)] + [o + nn * dz + (u * math.cos(2 * math.pi * k / n) + w * math.sin(2 * math.pi * k / n)) * r for k in range(n)]; f = [[0, 1 + k, 1 + (k + 1) % n] for k in range(n)]; f = f if np.dot(np.cross(np.array(V[1]) - V[0], np.array(V[2]) - V[0]), nn) > 0 else [q[::-1] for q in f]; m.add(V, f, np.array([col * 1.25 + .15] + [col] * n), a)
K.export("prize", m, 40, 1.0, .30)
