class_name VolcTrack
extends RefCounted
## محتوى حلبة «البركان» (layout 6): حلقة على شكل 8 تُقطع ثلاث مرات، وفي كل لفة يتغير المسار:
## اللفة 1 البركان نائم، 2 يستيقظ (مدّ حمم، حجارة تسقط، طرق جديدة)، 3 ينفجر (الطريق السفلي حمم، والجسر ينهار). وقسم المنجم بالعربات على السكك.

const L := 616.0
const LAPS := 3
const NAMES := ["درب الرماد", "جسر الفوهة", "السكة القديمة", "قلب البركان"]
const CART := [428.0, 594.0]             # مقطع العربات في كل لفة (إحداثي اللفة)
const FLOOD := [34.0, 80.0]              # الطريق المنخفض الذي تغمره الحمم
const FLOOD_T := 7.5                     # دورة المدّ
const FLOOD_UP := 2.8


static func u(s: float) -> float:
	return fposmod(s, L)


static func lap(s: float) -> int:
	return clampi(int(floorf(s / L)), 0, LAPS)


static func build(d: TrackData) -> void:
	d.has_heights = true
	var M: float = TrackData.COLX[1]
	var R: float = TrackData.COLX[2]
	var W: float = TrackData.COLX[0]
	for q in range(LAPS):
		var o := q * L
		d.rides.append([o + CART[0], o + CART[1]])
		# ---- الشارع المنخفض: ممشى علوي يمينًا، والسفلي تغمره الحمم
		d._ledge("L%d" % q, o + 18.0, o + 86.0, 1, 2.8)
		match q:
			0:
				d._crate(o + 46, M)
				d._coin_line(o + 34, o + 66, W, 0.9, 4.0)
				d._log(o + 72, -6.0, -1.0)
			1:
				d.floods.append({"s0": o + FLOOD[0], "s1": o + FLOOD[1], "ph": 0.0})
				d._coin_line(o + 36, o + 78, -2.0, 0.9, 4.0)
			2:      # حمم دائمة: صخور طافية بينها قفزات
				for g in [36.0, 48.0, 60.0, 72.0]:
					d._pit(o + g, o + g + 4.0, 3)
					d._coin_arc(o + g + 2.0, -2.0, 8.0, 2.5, 4)
		# ---- حافة الفوهة
		match q:
			0:
				d._roller(o + 136, 0.0, 3.4, 1.5, 0.0)
				d._crate(o + 156, R)
				d._crate(o + 156, M)
				d._coin_line(o + 148, o + 166, W, 0.9, 3.5)
				d._vine(o + 180, -6.0, 6.0)
				d._pit(o + 200, o + 204, 6)
				d._coin_line(o + 192, o + 210, W, 0.9, 3.5)
			1:
				d._meteor(o + 122, 2.6, 3.4, 0.0)
				d._pad(o + 140, M)
				d._meteor(o + 160, -2.4, 3.0, 1.1)
				d._meteor(o + 164, 3.2, 3.0, 2.4)
				d._pit(o + 180, o + 184, 7)
				d._coin_arc(o + 182, M, 9.0, 2.7, 5)
				d._pad(o + 200, W)
				d._meteor(o + 218, 0.0, 2.8, 0.5)
			2:
				d._pad(o + 132, W)
				d._pit(o + 146, o + 160, 4)
				d._meteor(o + 156, -3.0, 2.6, 0.3)
				d._pit(o + 170, o + 184, 1)
				d._meteor(o + 178, 2.6, 2.6, 1.5)
				d._pit(o + 194, o + 198, 7)
				d._coin_arc(o + 196, M, 9.0, 2.7, 5)
				d._pad(o + 210, R)
				d._meteor(o + 222, -1.0, 2.4, 0.9)
		d._launch(o + 238, o + 254, 0.0, 13.0)      # فوق شلال الحمم
		match q:
			0:
				d._hammers(o + 274, 0.0)
				d._coin_line(o + 264, o + 288, R, 0.9, 4.0)
				d._crate(o + 314, W)
				d._crate(o + 314, M)
				d._roller(o + 336, 0.0, 3.2, 1.6, 0.7)
			1:
				d._crate(o + 276, R)
				d._crate(o + 276, W)
				d._roller(o + 318, 0.0, 3.4, 1.8, 0.0)
				d._vine(o + 338, -2.0, 6.0)
			2:
				d._meteor(o + 272, 2.8, 2.4, 0.0)
				d._meteor(o + 276, -2.8, 2.4, 1.2)
				d._hammers(o + 318, 1.0)
				d._meteor(o + 340, 0.0, 2.2, 0.6)
		# ---- الجسر الحجري: يتآكل كل لفة
		match q:
			0:
				d._pit(o + 380, o + 384, 2)
				d._coin_line(o + 362, o + 378, M, 0.9, 4.0)
			1:
				d._pit(o + 364, o + 368, 3)
				d._pit(o + 380, o + 384, 6)
				d._pit(o + 396, o + 400, 3)
			2:
				d._pit(o + 362, o + 374, 1)
				d._pit(o + 366, o + 370, 7)
				d._pit(o + 380, o + 394, 4)
				d._pit(o + 384, o + 388, 7)
				d._pit(o + 400, o + 404, 5)
		# ---- المنجم: سكك مقطوعة تتغير، وعوارض، وكرات
		var rl: Array = [
			[[450, 464, 1], [476, 490, 4], [506, 510, 7], [526, 540, 3], [560, 572, 4]],
			[[446, 460, 6], [472, 484, 1], [500, 504, 7], [518, 532, 5], [546, 560, 2], [574, 586, 1]],
			[[444, 458, 5], [468, 480, 2], [480, 492, 4], [506, 510, 7], [520, 534, 6], [544, 558, 1], [558, 568, 2], [583, 587, 7]],
		][q]
		for g in rl:
			d._pit(o + g[0], o + g[1], g[2])
			if int(g[2]) != 7:
				for c in range(3):
					if (int(g[2]) & (1 << c)) == 0:
						d._coin_line(o + g[0] + 1.0, o + g[1], TrackData.COLX[c], 0.9, 3.0)
						break
			else:
				d._coin_arc(o + g[0] + 2.0, M, 9.0, 2.6, 5)
		for v in [[468.0], [492.0, 566.0], [538.0, 575.0]][q]:
			d._vine(o + v, -6.0, 6.0)
		for c in range(3):
			d.tunnels.append({"s0": o + 446.0, "s1": o + 502.0, "col": c, "height": 8.2, "cave": true})
	d.common_off.append([TrackData.LENGTH + 40.0, 0.0])
	d.canyon.append([238.0, 254.0])
	for q in range(LAPS):
		for b in [10.0, 116.0, 226.0, 296.0, 348.0, 418.0, 514.0, 602.0]:
			var s: float = q * L + b
			if s > 40.0:
				for x in ([-4.0, 0.0, 4.0] if b == 514.0 else [-4.2, -1.4, 1.4, 4.2]):
					d.boxes.append({"s": s, "x": x})
	_branches(d)


static func _branches(d: TrackData) -> void:
	for q in [[0, 62.0], [1, 52.0], [2, 50.0], [3, 52.0]]:
		for x in [-2.6, 0.0, 2.6]:
			d.boxes.append({"s": TrackData.br_s(q[0], q[1]), "x": x})
	# أ) درب الرماد (اللفة 1): أطول وأسرع حول الجبل
	var a := TrackData.br_s(0, 0.0)
	d.branches[0]["mul"] = 1.16
	d._coin_line(a + 40, a + 54, 0.0, 0.9, 3.5)
	d._log(a + 74, -1.0, 4.4)
	d._roller(a + 92, 0.0, 2.2, 1.6, 0.0)
	d._pad(a + 104, 0.0)
	# ب) جسر الفوهة (اللفة 2): أقصر بكثير لكنه متهالك وصعب
	var b := TrackData.br_s(1, 0.0)
	d.branches[1]["mul"] = 0.74
	d._pit(b + 38, b + 42, 7)
	d._pit(b + 62, b + 66, 3)
	d._meteor(b + 72, 2.0, 2.8, 0.4)
	d._pit(b + 82, b + 86, 7)
	# ج) السكة القديمة (اللفة 2): عربة على سكة مهجورة
	var c := TrackData.br_s(2, 0.0)
	d.branches[2]["mul"] = 0.76
	d.rides.append([c + 8.0, c + 500.0])
	d._pit(c + 34, c + 44, 1)
	d._vine(c + 60, -4.4, 4.4)
	d._pit(c + 72, c + 82, 6)
	# د) قلب البركان (اللفة 3): صخور طافية فوق الحمم مباشرة
	var e := TrackData.br_s(3, 0.0)
	d.branches[3]["mul"] = 0.76
	for g in [36.0, 48.0, 62.0, 76.0]:
		d._pit(e + g, e + g + 4.0, 7)
		d._coin_arc(e + g + 2.0, 0.0, 8.0, 2.5, 4)
	if TrackData.gold >= 0:
		var g2 := TrackData.br_s(TrackData.gold, 0.0)
		d.branches[TrackData.gold]["mul"] += 0.05
		for l in [[30.0, 66.0, 112.0], [30.0, 56.0, 94.0], [28.0, 52.0, 90.0], [28.0, 56.0, 88.0]][TrackData.gold]:
			d._pad(g2 + float(l), 0.0)
			for x in [-1.6, 1.6]:
				d._coin_line(g2 + float(l) + 2.0, g2 + float(l) + 6.0, x, 0.9, 2.0)


## ارتفاع الحمم نسبةً لسطح الطريق المنخفض: -1.6 هادئة، ثم ترتفع فوقه قليلًا.
static func flood_h(f: Dictionary, t: float) -> float:
	var p := fposmod(t + float(f.ph), FLOOD_T)
	return -1.6 + 1.95 * smoothstep(0.0, 0.7, p) * smoothstep(FLOOD_UP + 0.7, FLOOD_UP, p)


## الزمن حتى سقوط الحجر التالي (سالب قليلًا = سقط للتو).
static func meteor_dt(o: Dictionary, t: float) -> float:
	var k := fposmod(t + float(o.phase), float(o.period))
	return float(o.period) - k if k > 0.9 else -k
