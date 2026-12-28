class_name GhostRun
extends RefCounted
## طيف اللاعب: يسجّل مكانه ووضعيته عشر مرات في الثانية، ويُحفظ مع أفضل زمن لكل حلبة على الهاتف نفسه (بلا إنترنت).
## العينة: الزمن الحقيقي، التقدم، المكان (3)، الدوران (4)، الوضعية، السرعة الرأسية.

const VER := 1             # يُرفع حين يتغير شكل الحلبات، فلا يطير طيف قديم خارج الطريق
const N := 11
const STEP := 0.1

var id := "fox"
var costume := 0
var time := 0.0
var d := PackedFloat32Array()
var _next := 0.0
var _i := 0                # مؤشر التشغيل: الزمن لا يعود إلى الخلف
var _g := 0


static func path(rec: String) -> String:
	return "user://ghost_%s.dat" % rec.replace("*", "x")


func record(t: float, prog: float, xf: Transform3D, anim: int, vy: float) -> void:
	if t < _next or d.size() > N * 12000:
		return
	_next = t + STEP
	var q := xf.basis.orthonormalized().get_rotation_quaternion()
	var p := xf.origin
	d.append_array([t, prog, p.x, p.y, p.z, q.x, q.y, q.z, q.w, float(anim), vy])


func save(rec: String) -> bool:
	if d.size() < N * 20:
		return false
	var fa := FileAccess.open_compressed(path(rec), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if fa == null:
		return false
	fa.store_var({"v": VER, "id": id, "costume": costume, "time": time, "d": d})
	fa.close()
	return true


static func has(rec: String) -> bool:
	return FileAccess.file_exists(path(rec))


static func open(rec: String) -> GhostRun:
	if not has(rec):
		return null
	var fa := FileAccess.open_compressed(path(rec), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if fa == null:
		return null
	var v = fa.get_var()
	if not v is Dictionary or int(v.get("v", 0)) != VER or not v.get("d") is PackedFloat32Array:
		return null
	var g := GhostRun.new()
	g.id = str(v.id)
	g.costume = int(v.costume)
	g.time = float(v.time)
	g.d = v.d
	return g if g.count() >= 20 and Characters.is_playable(g.id) else null


## للإرسال: خمس عينات في الثانية، 18 بايت للعينة. الزمن، التقدم، المكان، الدوران، الوضعية، السرعة الرأسية.
func to_text() -> String:
	var n := count()
	var b := PackedByteArray()
	b.resize(ceili(n / 2.0) * 18)
	var o := 0
	for i in range(0, n, 2):
		var a := i * N
		b.encode_u16(o, clampi(roundi(d[a] * 100.0), 0, 65535))
		b.encode_u16(o + 2, clampi(roundi(d[a + 1] * 10.0), 0, 65535))
		for k in range(3):
			b.encode_s16(o + 4 + k * 2, clampi(roundi(d[a + 2 + k] * 12.0), -32768, 32767))
		for k in range(4):
			b.encode_s8(o + 10 + k, clampi(roundi(d[a + 5 + k] * 127.0), -127, 127))
		b.encode_u8(o + 14, clampi(int(d[a + 9]), 0, 255))
		b.encode_s8(o + 15, clampi(roundi(d[a + 10] * 4.0), -127, 127))
		b.encode_u16(o + 16, 0)
		o += 18
	return Marshalls.raw_to_base64(b.slice(0, o))


## طيف وصل من الخادم. نص تالف يعطي null.
static func from_text(t: String, id_: String, costume_: int, ms: int) -> GhostRun:
	var b := Marshalls.base64_to_raw(t)
	if b.size() < 18 * 20 or b.size() % 18 != 0 or not Characters.LIST.has(id_):
		return null
	var g := GhostRun.new()
	g.id = id_
	g.costume = clampi(costume_, 0, Rewards.COSTUMES_N)
	g.time = ms / 1000.0
	var last := -1.0
	for o in range(0, b.size(), 18):
		var tm := b.decode_u16(o) / 100.0
		if tm <= last:
			return null
		last = tm
		var q := Quaternion(b.decode_s8(o + 10) / 127.0, b.decode_s8(o + 11) / 127.0, b.decode_s8(o + 12) / 127.0, b.decode_s8(o + 13) / 127.0)
		if q.length() < 0.5:
			return null
		q = q.normalized()
		g.d.append_array([tm, b.decode_u16(o + 2) / 10.0, b.decode_s16(o + 4) / 12.0, b.decode_s16(o + 6) / 12.0, b.decode_s16(o + 8) / 12.0, q.x, q.y, q.z, q.w, float(mini(b.decode_u8(o + 14), Foxy.Anim.size() - 1)), b.decode_s8(o + 15) / 4.0])
	return g


func count() -> int:
	return d.size() / N


## مكان الطيف ودورانه عند الزمن t. بعدها speed وanim وvy للعينة الحالية.
var speed := 0.0
var anim := 0
var vy := 0.0


func at(t: float) -> Transform3D:
	var n := count()
	while _i < n - 2 and d[(_i + 1) * N] <= t:
		_i += 1
	var a := _i * N
	var b := a + N
	var k := clampf((t - d[a]) / maxf(d[b] - d[a], 0.001), 0.0, 1.0)
	var pa := Vector3(d[a + 2], d[a + 3], d[a + 4])
	var pb := Vector3(d[b + 2], d[b + 3], d[b + 4])
	if pa.distance_to(pb) > 6.0:      # بوابة أو إعادة إلى الطريق: ينتقل دفعة واحدة
		pb = pa
	var qa := Quaternion(d[a + 5], d[a + 6], d[a + 7], d[a + 8]).normalized()
	var qb := Quaternion(d[b + 5], d[b + 6], d[b + 7], d[b + 8]).normalized()
	speed = pa.distance_to(pb) / maxf(d[b] - d[a], 0.001)
	anim = int(d[a + 9])
	vy = d[a + 10]
	return Transform3D(Basis(qa.slerp(qb, k)), pa.lerp(pb, k))


func over(t: float) -> bool:
	return t >= d[(count() - 1) * N]


## الفرق بالثواني عند الموضع نفسه: موجب = اللاعب متأخر عن طيفه.
func gap(t: float, prog: float) -> float:
	var n := count()
	while _g < n - 2 and d[(_g + 1) * N + 1] <= prog:
		_g += 1
	var a := _g * N
	var b := a + N
	var k := clampf((prog - d[a + 1]) / maxf(d[b + 1] - d[a + 1], 0.001), 0.0, 1.0)
	return t - lerpf(d[a], d[b], k)
