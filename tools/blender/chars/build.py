"""python3 build.py [T] char[:costume] ...  -> /tmp/chars/<char>_<c>.bin + .png (ثم tools/pack_chars.gd يحزمها)."""
import sys, os, time, struct; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, cv2, base, chars; from engine import build, shift_head
OUT = '/tmp/chars'; os.makedirs(OUT, exist_ok=True)
open(OUT + '/bones.txt', 'w').write(','.join(base.NAMES))
def flat(L):
    for q in L:
        if isinstance(q, (list, tuple)): yield from flat(q)
        elif q is not None: yield q
def run(cid, c, T=1024, tris=None):
    tris = tris or (9400 if c == 0 else 7800)
    t = time.time(); r = chars.ALL[cid](c)
    if r is None: return print('skip', cid, c)
    parts, face = r; parts = list(flat(parts)); shift_head(parts, base.HDZ); face = ((face[0][0], face[0][1], face[0][2] + base.HDZ),) + tuple(face[1:]); m, img = build(parts, base.weightfn, base.NAMES, tris, T, face); g = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1)
    with open(f'{OUT}/{cid}_{c}.bin', 'wb') as f:
        f.write(struct.pack('<ii', len(m['pos']), len(m['idx']) * 3)); f.write((g(m['pos']) / 100).astype('<f4').tobytes()); f.write(g(m['nor']).astype('<f4').tobytes()); f.write(m['uv'].astype('<f4').tobytes()); f.write(m['bi'].astype('<i4').tobytes()); f.write(m['bw'].astype('<f4').tobytes()); f.write(m['idx'][:, ::-1].astype('<i4').tobytes())
    cv2.imwrite(f'{OUT}/{cid}_{c}.png', img[..., [2, 1, 0, 3]]); print(cid, c, f'{time.time() - t:.1f}s', flush=True)
if __name__ == '__main__':
    a = sys.argv[1:]; T = 1024
    if a[0].isdigit(): T = int(a.pop(0))
    for s in a: cid, _, c = s.partition(':'); run(cid, int(c or 0), T)
