class_name ValleyTerrain
extends RefCounted
## تضاريس الوادي: خريطة ارتفاع واحدة للعالم كله (بدل شريط يتبع المسار) كي يستطيع الطريق أن يلتف ويمر فوق نفسه.
## تُخبز مرة واحدة بـ tools/bake_terrain.gd في assets/valley/terrain.res وتُحمّل جاهزة.
## كل نقطة: R = الارتفاع، G = البعد الأفقي عن أقرب مسار، B = موضع s لأقرب مسار.

const CELL := 4.0
const REACH := 76.0
static var _for := -1


static func path() -> String:
	if TrackData.is_forest():
		return "res://assets/forest/terrain.res"
	if TrackData.is_desert():
		return "res://assets/desert/terrain.res"
	if TrackData.is_volcano():
		return "res://assets/volcano/terrain.res"
	return "res://assets/snow/terrain.res" if TrackData.is_snow() else "res://assets/valley/terrain.res"


static func _art() -> GDScript:
	return TrackData.art()


static var _buf := PackedFloat32Array()
static var x0 := 0.0
static var z0 := 0.0
static var nx := 0
static var nz := 0


static func load_map(d: TrackData = null) -> void:
	if _for == TrackData.layout:
		return
	_for = TrackData.layout
	var im: Image = load(path())
	_buf = im.get_data().to_float32_array()
	x0 = im.get_meta("x0")
	z0 = im.get_meta("z0")
	nx = im.get_width()
	nz = im.get_height()
	if d == null or TrackData.layout != 4:
		return
	var y0 := d.road_y(0.0)      # خلف خط البداية كانت الأرض هضبة بجدار قائم يظهر في المشهد الافتتاحي: تلة ناعمة بدلها
	for i in range(nx * nz):
		if _buf[i * 3 + 2] < -56.0 and _buf[i * 3] > y0 + 11.9 and _buf[i * 3] < y0 + 12.1:
			_buf[i * 3] = y0 - 0.6 + smoothstep(9.0, 60.0, _buf[i * 3 + 1]) * 12.0
	for k in range(d.branches.size()):      # الأرض لا تعلو حافة طريق بديل يمر بجانب تلة
		for l in range(0, int(d.branches[k].len), 2):
			var c := d.center(TrackData.br_s(k, l))
			var r := int(ceilf(9.6 / CELL))
			var ix := int(roundf((c.x - x0) / CELL))
			var iz := int(roundf((c.z - z0) / CELL))
			for a in range(-r, r + 1):
				for b in range(-r, r + 1):
					if ix + a < 0 or iz + b < 0 or ix + a >= nx or iz + b >= nz or Vector2(x0 + (ix + a) * CELL - c.x, z0 + (iz + b) * CELL - c.z).length() > 9.6:
						continue
					var q := ((iz + b) * nx + ix + a) * 3
					if _buf[q] > c.y - 0.4 and _buf[q] < c.y + 30.0:
						_buf[q] = c.y - 0.4


static func at(ix: int, iz: int, ch := 0) -> float:
	return _buf[(clampi(iz, 0, nz - 1) * nx + clampi(ix, 0, nx - 1)) * 3 + ch]


static func sample(p: Vector3, ch := 0) -> float:
	var fx := (p.x - x0) / CELL
	var fz := (p.z - z0) / CELL
	var ix := int(floorf(fx))
	var iz := int(floorf(fz))
	var tx := clampf(fx - ix, 0.0, 1.0)
	var tz := clampf(fz - iz, 0.0, 1.0)
	return lerpf(lerpf(at(ix, iz, ch), at(ix + 1, iz, ch), tx), lerpf(at(ix, iz + 1, ch), at(ix + 1, iz + 1, ch), tx), tz)


## ارتفاع الأرض كما يراه مقطع واحد من المسار عند بعد جانبي ax على الجانب sd.
static func profile(d: TrackData, s: float, sd: float, ax: float) -> float:
	if TrackData.is_volcano():
		return VolcArt.ground_y(d, s, sd, ax)
	if TrackData.is_forest():
		return ForestArt.ground_y(d, s, sd, ax)
	if TrackData.is_desert():
		return DesertArt.ground_y(d, s, sd, ax)
	var far := smoothstep(44.0, REACH, ax)
	if s >= TrackData.BR and _art().is_sky(s):      # جسر معلق: وادٍ تحته
		return d.road_y(s) - (12.0 if TrackData.br_of(s) == 3 else 3.5) + ValleyArt.vn(s * 0.05, ax * 0.08) * 1.6 + far * 20.0
	if TrackData.is_snow():
		if s < TrackData.BR and SnowArt.is_sky(s):
			return SnowArt.sky_floor(d, s) + ValleyArt.vn(s * 0.05, ax * 0.08) * 1.6 + far * 22.0
	elif s > ValleyArt.SKY[0] + 4.0 and s < ValleyArt.SKY[1]:
		return ValleyArt.SKY_BASE + ValleyArt.vn(s * 0.05, ax * 0.08) * 1.6 + far * 20.0
	if _art()._in(_art().CAVE, s):      # الجبل فوق الكهف: لا يقطع الممر أبدًا
		return d.road_y(s) + 12.5 + ValleyArt.vn(s * 0.05, ax * 0.08) * 2.0 + smoothstep(12.0, 34.0, ax) * 4.0
	var g: Array = _art().gorge_at(s)
	if not g.is_empty():
		var ref: float = _art().gorge_ref(d, g) + float(g[2])
		if ax < float(g[3]) + 1.0:
			return ref - 2.5 + (far * 16.0 if float(g[3]) > 100.0 else 0.0)
		return ref + 5.2 + maxf(_art().hill(s, sd, ax), 1.2)
	var e := d.center(s) + d.right(s) * (sd * minf(ax, TrackData.EDGE))
	return e.y + d.deck_h(s, sd * 5.0) + _art().hill(s, sd, ax)


static func bake() -> Image:
	var d := TrackData.new()
	var c := PackedVector3Array()
	var rt := PackedVector3Array()
	var ks := PackedFloat32Array()
	var ss := PackedFloat32Array()
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	var all: Array = []
	var s := -57.0
	if TrackData.is_volcano():      # لفة واحدة تكفي
		s = 0.0
	while s < (VolcTrack.L if TrackData.is_volcano() else TrackData.LENGTH + 36.0):
		all.append(s)
		s += 3.0
	for w0 in d.warps if TrackData.is_desert() else []:
		all.append(float(w0) - 0.3)
	for k in range(d.branches.size()):
		for i in range(0, int(d.branches[k].len) + 1, 3):
			all.append(TrackData.br_s(k, i))
	for sv in all:
		s = sv
		var p := d.center(s)
		c.append(p)
		rt.append(d.right_flat(maxf(s, 0.0)))
		ks.append(d.curve_at(maxf(s, 0.0)))
		ss.append(s)
		lo = lo.min(Vector2(p.x, p.z))
		hi = hi.max(Vector2(p.x, p.z))
	lo -= Vector2.ONE * (REACH + 14.0)
	hi += Vector2.ONE * (REACH + 14.0)
	var w := int((hi.x - lo.x) / CELL) + 1
	var h := int((hi.y - lo.y) / CELL) + 1
	var out := PackedFloat32Array()
	out.resize(w * h * 3)
	for iz in range(h):
		for ix in range(w):
			var px := lo.x + ix * CELL
			var pz := lo.y + iz * CELL
			var best := 1e9
			var sky := 1e9
			var ground_ax := 1e9
			var cap := 1e9          # لا ترتفع الأرض فوق جسر معلق
			var roof := -1e9        # ولا تنخفض داخل الكهف
			var road_ax := 1e9
			var bd := 1e9
			var bs := 0.0
			for j in range(c.size()):
				var rx := px - c[j].x
				var rz := pz - c[j].z
				var dd := rx * rx + rz * rz
				if dd < bd:
					bd = dd
					bs = ss[j]
				if dd > REACH * REACH:
					continue
				var lat := rx * rt[j].x + rz * rt[j].z
				var ax := absf(lat)
				var al := absf(rx * rt[j].z - rz * rt[j].x)
				if al > 1.7 + ax * (absf(ks[j]) * 1.7 + 0.02):
					continue
				var sd := signf(lat) if lat != 0.0 else 1.0
				if ks[j] * sd > 0.0 and ax > 1.0 / absf(ks[j]) - 1.0:
					continue
				var pv := profile(d, ss[j], sd, ax)
				if _art().is_sky(ss[j]):
					if ax < d.half_w(ss[j]) + 3.0:
						cap = minf(cap, d.road_y(ss[j]) - 1.6)
					sky = minf(sky, pv)
				elif _art()._in(_art().CAVE, ss[j]):
					best = minf(best, pv)
					ground_ax = minf(ground_ax, ax)
					if ax < 12.0:
						roof = maxf(roof, pv)
				else:
					best = minf(best, pv)
					ground_ax = minf(ground_ax, ax)
					road_ax = minf(road_ax, ax)
			# قرب طريق أرضي تتبعه الأرض، وبعيدًا عنه تنحدر إلى الوادي تحت الطرق المعلقة
			if sky < best:
				best = sky if best > 1e8 else lerpf(best, sky, smoothstep(9.0, 26.0, ground_ax))
			best = minf(best, cap)
			if roof > -1e8 and road_ax > 7.0:
				best = maxf(best, roof)
			var o := (iz * w + ix) * 3
			var near := sqrt(bd)
			if best > 1e8 and TrackData.is_desert():      # خلف بوابة: ساحة تنتهي بتل
				best = DesertArt.FLOOR if DesertArt.is_sky(bs) else d.road_y(maxf(bs, 0.0)) - 0.6 + smoothstep(9.0, 34.0, near) * (9.0 + 9.0 * DesertArt.vn(px * 0.05, pz * 0.05))
			elif best > 1e8:
				best = d.road_y(maxf(bs, 0.0)) + (12.0 if not _art().is_sky(bs) else -8.0)
			out[o] = best
			out[o + 1] = near
			out[o + 2] = bs
	var im := Image.create_from_data(w, h, false, Image.FORMAT_RGBF, out.to_byte_array())
	im.set_meta("x0", lo.x)
	im.set_meta("z0", lo.y)
	im.set_meta("len", TrackData.LENGTH)
	im.set_meta("sig", signature(d))
	return im


## بصمة المسار: يكشف الاختبار إن تغيّر المسار دون إعادة خبز التضاريس.
static func signature(d: TrackData) -> float:
	var v := 0.0
	for i in range(0, 616 if TrackData.is_volcano() else int(TrackData.LENGTH), 25):
		var p := d.center(float(i))
		v += p.x * 0.31 + p.z * 0.17 + d.road_y(float(i))
	for b in d.branches:
		for i in range(0, int(b.len), 20):
			var q: Vector3 = d.pos[int(b.base) + i]
			v += q.x * 0.21 + q.y + q.z * 0.13
	return snappedf(v, 0.01)


## مربعات أرض 48 م، كل واحدة شبكة مستقلة تُخفى حسب بعدها عن اللاعب.
static func build(tv: TrackView, parent: Node3D) -> void:
	load_map(tv.data)
	const T := 12
	var gates: Array = []
	for e: float in _art().CAVE:
		gates.append(Vector2(tv.data.center(e).x, tv.data.center(e).z))
	for tz in range(0, nz - 1, T):
		for tx in range(0, nx - 1, T):
			var v := PackedVector3Array()
			var nrm := PackedVector3Array()
			var col := PackedColorArray()
			var u2 := PackedVector2Array()
			var idx := PackedInt32Array()
			var used := false
			for iz in range(T + 1):
				for ix in range(T + 1):
					var gx := tx + ix
					var gz := tz + iz
					var y := at(gx, gz)
					var dist := at(gx, gz, 1)
					var near_s := at(gx, gz, 2)
					if not _art().is_sky(near_s) and _art().gorge_at(near_s).is_empty() and not _art()._in(_art().CAVE, near_s):
						y -= 0.9 * smoothstep(11.5, 8.0, dist)          # تختبئ تحت حافة الطريق المفصلة
					v.append(Vector3(x0 + gx * CELL, y, z0 + gz * CELL))
					nrm.append(Vector3(at(gx - 1, gz) - at(gx + 1, gz), CELL * 2.0, at(gx, gz - 1) - at(gx, gz + 1)).normalized())
					col.append(Color.WHITE)
					u2.append(Vector2(20.0, 0.0))
			for iz in range(T):
				for ix in range(T):
					if tx + ix >= nx - 1 or tz + iz >= nz - 1:
						continue
					var mx := 0.0
					var mn := 1e9
					var sm := at(tx + ix, tz + iz, 2)
					for q in [[0, 0], [1, 0], [0, 1], [1, 1]]:
						var dq := at(tx + ix + q[0], tz + iz + q[1], 1)
						mx = maxf(mx, dq)
						mn = minf(mn, dq)
					if mn > REACH + 6.0:
						continue
					# فتحتا الكهف، وما تحت الطريق مباشرة
					var cc := Vector2(x0 + (tx + ix + 0.5) * CELL, z0 + (tz + iz + 0.5) * CELL)
					if cc.distance_to(gates[0]) < 17.0 or cc.distance_to(gates[1]) < 12.0:
						continue
					if mn < 9.0 and (absf(sm - _art().CAVE[0]) < 7.0 or absf(sm - _art().CAVE[1]) < 7.0):
						continue
					if mx < 5.5 and not _art().is_sky(sm) and _art().gorge_at(sm).is_empty() and not _art()._in(_art().CAVE, sm):
						continue
					used = true
					var a := iz * (T + 1) + ix
					for q in [a, a + 1, a + T + 2, a, a + T + 2, a + T + 1]:
						idx.append(q)
			if not used:
				continue
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = v
			arr[Mesh.ARRAY_NORMAL] = nrm
			arr[Mesh.ARRAY_COLOR] = col
			arr[Mesh.ARRAY_TEX_UV2] = u2
			arr[Mesh.ARRAY_INDEX] = idx
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var mi := MeshInstance3D.new()
			mi.mesh = am
			mi.material_override = _art().ground_mat()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)
			tv.tiles.append({"n": mi, "c": Vector2(x0 + (tx + T * 0.5) * CELL, z0 + (tz + T * 0.5) * CELL)})
