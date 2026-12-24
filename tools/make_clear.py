"""يبني scripts/track/Clear.gd من نتائج وضع intrude (DevShot): زينة تدخل مجال الركض فتُحذف، والجروف تُنزل تحت الطريق.
الاستعمال: python3 tools/make_clear.py /tmp/intr_*.log"""
import re, sys, os
P = re.compile(r'^(log|grass|tree|pine|bush|fern|rock|shroom|f_root|f_tree|f_bush|f_fern|f_shroom|f_rock|f_oak|s_fir|s_rock|s_shard|d_pyramid|d_rock|d_palm|d_pot|d_cactus|d_tent|v_rock|v_dead|v_shard|v_tree|ruin|cliff|v_cliff|s_cliff|d_cliff|v_arch|lamp|v_vein)')
out = {}
for f in sys.argv[1:]:
    for l in open(f, errors='ignore'):
        m = re.match(r'CUT (\d+) (\S+) (\S+) (\S+) (\S+)', l)
        if m and P.match(m[2]):
            n = m[2].removesuffix('_lo')
            sink = float(m[5]) + 0.35 if 'cliff' in n else 0.0
            d = out.setdefault(int(m[1]), {}).setdefault(n, {})
            k = (float(m[3]), float(m[4])); d[k] = max(d.get(k, 0), sink)
old = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'scripts', 'track', 'Clear.gd')
prev = open(old).read() if os.path.exists(old) else ''
for m in re.finditer(r'^\t(\d+): \{(.*)\},$', prev, re.M):      # نضيف إلى القائمة السابقة
    for q in re.finditer(r'"(\w+)": \[([^\]]*)\]', m[2]):
        for v in re.finditer(r'Vector3\((\S+), (\S+), (\S+)\)', q[2]):
            d = out.setdefault(int(m[1]), {}).setdefault(q[1], {}); k = (float(v[1]), float(v[3])); d[k] = max(d.get(k, 0), float(v[2]))
t = '''class_name Clear
extends RefCounted
## زينة وُجد أنها تدخل مجال الركض (تراها ولا تعيقك): الأشجار والصخور تُحذف، والجروف تُنزل تحت سطح الطريق.
## تُولَّد بـ tools/make_clear.py من فحص كل مجسمات الحلبة (DevShot --mode=intrude). Vector3(x، مقدار الإنزال أو 0 للحذف، z)

const CUT := {
'''
for l in sorted(out):
    t += '\t%d: {%s},\n' % (l, ', '.join('"%s": [%s]' % (n, ', '.join('Vector3(%.2f, %.2f, %.2f)' % (x, v, z) for (x, z), v in sorted(out[l][n].items()))) for n in sorted(out[l])))
t += '''}


static func cut(n: String, o: Vector3) -> bool:
	for c in CUT.get(TrackData.layout, {}).get(n, []):
		if absf(c.x - o.x) < 0.2 and absf(c.z - o.z) < 0.2:
			return true
	return false


static func keep(n: String, xfs: Array) -> Array:
	var list: Array = CUT.get(TrackData.layout, {}).get(n.trim_suffix("_lo"), [])
	if list.is_empty():
		return xfs
	var out := []
	for xf in xfs:
		var o: Vector3 = xf.origin
		var hit := false
		for c in list:
			if absf(c.x - o.x) < 0.2 and absf(c.z - o.z) < 0.2:
				hit = true
				if c.y > 0.0:
					out.append(Transform3D(xf.basis, o - Vector3(0, c.y, 0)))
				break
		if not hit:
			out.append(xf)
	return out
'''
open(old, 'w').write(t)
print({l: {n: len(d) for n, d in v.items()} for l, v in out.items()})
