class_name ForestTrack
extends RefCounted
## محتوى حلبة «الغابة» (layout 9). ما يميزها: لا تكاد تلمس الأرض!
## 1) وديان الفطر: تقفز آليًا من قبعة فطر إلى التالية وتختار أين تهبط. 2) الكروم: تتأرجح فوق الهاوية وتفلت في اللحظة المناسبة.
## 3) قوارب أوراق الشجر في نهر تياراته تسرّعك ودواماته تلفّك. 4) درب اليراعات: من يلاحق الضوء يزداد سرعة.

const NAMES := ["ممشى الأشجار", "مرج الزهور", "جسر الشلال", "قرية الفوانيس"]
const BOATS := [[474.0, 630.0], [1284.0, 1436.0]]
const HOPS := [
	{"s0": 196.0, "s1": 281.0, "rows": [[210, [-4, 0, 4]], [224, [-4, 2]], [238, [0, 4]], [252, [-4, 0]], [266, [-2, 4]]]},
	{"s0": 1126.0, "s1": 1211.0, "rows": [[1140, [-4, 0, 4]], [1154, [0, 4]], [1168, [-3, 3], 1.4], [1182, [-4, 1]], [1196, [0], 3.0]]},
]
const SWINGS := [[850.0, 872.0], [882.0, 904.0], [914.0, 936.0]]
const SWING_X := [-3.6, 0.0, 3.6]
const TUNNEL := [962.0, 1074.0]
const CAP_R := 2.15               # نصف مدى الهبوط على القبعة
const TRAILS := [[34.0, 140.0, 0.4], [300.0, 420.0, 2.0], [980.0, 1070.0, 1.0], [1450.0, 1560.0, 0.0]]


static func build(d: TrackData) -> void:
	d.has_heights = true
	var L: float = TrackData.COLX[0]
	var M: float = TrackData.COLX[1]
	var R: float = TrackData.COLX[2]
	d.common_off = [[0.0, 0.0]]
	d.boats = BOATS.duplicate(true)
	d.swings = SWINGS.duplicate(true)
	d.trails = TRAILS.duplicate(true)
	for h in HOPS:
		hop(d, h)
	for q in SWINGS:
		d._pit(q[0], q[1], 7)
		d.pits[d.pits.size() - 1]["hop"] = true
		for k in range(5):
			var u := 0.2 + 0.18 * k
			d.coins.append(Vector3(lerpf(q[0], q[1], u), 0.0, swing_y(u) + 1.0))
	# 1) بستان الفطر المضيء 0-190
	d._log(66, -6.0, 1.0)
	d._crate(66, R)
	d._crate(88, L)
	d._crate(88, M)
	d._vine(108, -6.0, 6.0)
	d._pit(126.0, 130.0, 7)
	d._coin_arc(128.0, M, 9.0, 2.7, 5)
	d._pad(170, M)
	# 3) الجسور الخشبية 281-440
	d._log(300, -2.0, 6.0)
	d._pit(322.0, 326.0, 3)
	d._pit(344.0, 348.0, 6)
	d._roller(364, 0.0, 3.4, 1.5, 0.0)
	d._pit(384.0, 388.0, 5)
	d._crate(402, L)
	d._crate(402, R)
	d._vine(424, -6.0, 6.0)
	d._pad(456, M)
	# 4) النهر الأول 474-630
	flow(d, 484.0, 516.0, 2.6)
	flow(d, 530.0, 562.0, 2.8)
	flow(d, 582.0, 616.0, -1.0)
	whirl(d, 502.0, -2.6)
	whirl(d, 524.0, -2.4)
	d._log(540, -6.0, 0.6)
	whirl(d, 572.0, 2.4)
	whirl(d, 572.0, -3.6)
	d._vine(594, -6.0, 6.0)
	whirl(d, 612.0, 3.2)
	# 5) الصعود حول الشجرة العظيمة 640-840
	d._crate(654, L)
	d._crate(654, M)
	d._coin_line(662, 680, R, 0.9, 3.5)
	d._hammers(698, 0.0)
	d._pit(720.0, 724.0, 7)
	d._coin_arc(722.0, M, 9.0, 2.7, 5)
	d._roller(744, 0.0, 3.4, 1.6, 0.6)
	d._log(768, -2.0, 6.0)
	d._pad(782, L)
	d._vine(800, -6.0, 6.0)
	d._crate(826, R)
	d._crate(826, M)
	# 6) الكروم 850-936 ثم نفق الجذور 962-1074
	d._crate(984, M)
	d._pit(1004.0, 1008.0, 7)
	d._coin_arc(1006.0, M, 9.0, 2.5, 5)
	d._log(1026, -6.0, 1.0)
	d._vine(1044, -6.0, 6.0)
	d._crate(1062, L)
	d._crate(1062, R)
	d._pad(1096, M)
	# 7) بعد الوادي الثاني 1211-1284
	d._log(1230, -2.0, 6.0)
	d._crate(1252, M)
	d._crate(1252, R)
	d._coin_line(1244, 1262, L, 0.9, 3.5)
	# 8) المنحدر المائي 1284-1436 مع قفزة الشلال
	flow(d, 1290.0, 1322.0, 2.6)
	whirl(d, 1308.0, -2.6)
	d._log(1328, -6.0, 1.0)
	d._launch(1346, 1360, 3.0)
	flow(d, 1370.0, 1404.0, -2.6)
	whirl(d, 1384.0, 2.4)
	d._vine(1400, -6.0, 6.0)
	whirl(d, 1420.0, 0.0)
	# 9) مهرجان اليراعات 1436-1570
	d._pad(1456, M)
	d._crate(1476, L)
	d._crate(1476, M)
	d._log(1498, -2.0, 6.0)
	d._pit(1518.0, 1522.0, 7)
	d._coin_arc(1520.0, M, 9.0, 2.7, 5)
	d._coin_line(1540, 1564, M, 0.9, 3.0)
	d.common_off.append([TrackData.LENGTH + 40.0, d.common_off[d.common_off.size() - 1][1]])
	for s in [52.0, 100.0, 160.0, 288.0, 374.0, 446.0, 512.0, 604.0, 666.0, 756.0, 816.0, 942.0, 1016.0, 1086.0, 1222.0, 1316.0, 1410.0, 1486.0]:
		for x in [-4.2, -1.4, 1.4, 4.2]:
			d.boxes.append({"s": s, "x": x})
	_branches(d)


static func _branches(d: TrackData) -> void:
	for q in [[0, 60.0], [0, 140.0], [1, 64.0], [1, 160.0], [2, 70.0], [3, 84.0]]:
		for x in [-2.6, 0.0, 2.6]:
			d.boxes.append({"s": TrackData.br_s(q[0], q[1]), "x": x})
	# أ) ممشى الأشجار: ألواح معلقة بين الجذوع، فجوات وثبات
	var a := TrackData.br_s(0, 0.0)
	d.branches[0]["mul"] = 1.05
	d._coin_line(a + 44, a + 56, 0.0, 0.9, 3.5)
	d._pit(a + 72, a + 76, 7)
	d._coin_arc(a + 74, 0.0, 9.0, 2.7, 5)
	d._crate(a + 90, -2.6)
	d._crate(a + 90, 0.0)
	d._pit(a + 108, a + 112, 6)
	d._log(a + 126, -4.4, 1.0)
	d._pad(a + 146, 0.0)
	# ب) مرج الزهور: جذوع متدحرجة ومسرّعات
	var b := TrackData.br_s(1, 0.0)
	d.branches[1]["mul"] = 1.08
	d._crate(b + 48, 0.0)
	d._coin_line(b + 74, b + 92, 0.0, 0.9, 3.5)
	d._roller(b + 104, 0.0, 2.2, 1.6, 0.0)
	d._pad(b + 124, 0.0)
	d._log(b + 142, -4.4, 4.4)
	d._crate(b + 176, 2.6)
	d._crate(b + 176, 0.0)
	# ج) جسر الشلال: ألواح ناقصة تحت الرذاذ
	var c := TrackData.br_s(2, 0.0)
	d.branches[2]["mul"] = 1.04
	d._pit(c + 48, c + 52, 7)
	d._coin_arc(c + 50, 0.0, 9.0, 2.7, 5)
	d._log(c + 86, -1.0, 4.4)
	d._pit(c + 102, c + 106, 3)
	d._pad(c + 118, 0.0)
	# د) قرية الفوانيس: بيوت فطر وأغصان منخفضة
	var e := TrackData.br_s(3, 0.0)
	d.branches[3]["mul"] = 1.09
	d._crate(e + 54, 0.0)
	d._crate(e + 54, -2.6)
	d._vine(e + 72, -4.4, 4.4)
	d._coin_line(e + 90, e + 104, 0.0, 0.9, 3.5)
	d._roller(e + 116, 0.0, 2.2, 1.5, 0.8)
	d._pad(e + 134, 0.0)
	if TrackData.gold >= 0:
		var g2 := TrackData.br_s(TrackData.gold, 0.0)
		d.branches[TrackData.gold]["mul"] += 0.05
		for l in [[62.0, 98.0], [58.0, 190.0], [66.0, 134.0], [44.0, 150.0]][TrackData.gold]:
			d._pad(g2 + float(l), 0.0)
			for x in [-1.6, 1.6]:
				d._coin_line(g2 + float(l) + 2.0, g2 + float(l) + 6.0, x, 0.9, 2.0)


## وادي فطر: فراغ كامل، وصفوف قبعات، وعملات على قوس كل قفزة.
static func hop(d: TrackData, h: Dictionary) -> void:
	d._pit(h.s0, h.s1, 7)
	d.pits[d.pits.size() - 1]["hop"] = true
	var rows: Array = []
	for q in h.rows:
		rows.append({"s": float(q[0]), "xs": q[1], "amp": float(q[2]) if q.size() > 2 else 0.0})
	d.hops.append({"s0": h.s0, "s1": h.s1, "rows": rows})
	var from: float = h.s0
	var fx := 0.0
	for i in range(rows.size() + 1):
		var to: float = rows[i].s if i < rows.size() else float(h.s1) + 1.0
		var tx := 0.0
		if i < rows.size():
			var xs: Array = rows[i].xs
			tx = float(xs[(i * 7 + 1) % xs.size()])
		for k in range(1, 4):
			var u := k * 0.25
			d.coins.append(Vector3(lerpf(from, to, u), lerpf(fx, tx, u), hop_y(u, 0.0) + 0.8))
		from = to
		fx = tx


const CAP_Y := 0.35
static func hop_y(u: float, extra: float) -> float:
	return CAP_Y + 4.0 * (3.0 + extra) * u * (1.0 - u)


static func cap_x(row: Dictionary, i: int, t: float) -> float:
	return float(row.xs[i]) + float(row.amp) * sin(t * 1.5 + float(row.s) + i * 2.0)


static func nearest_cap(row: Dictionary, x: float, t: float) -> float:
	var best := 0.0
	var bd := 1e9
	for i in range(row.xs.size()):
		var c := cap_x(row, i, t)
		if absf(c - x) < bd:
			bd = absf(c - x)
			best = c
	return best


## ارتفاع القدمين على الكرمة: غوص ثم صعود.
static func swing_y(u: float) -> float:
	return 1.7 * u * u - 1.5 * sin(PI * u)


static func flow(d: TrackData, s0: float, s1: float, x: float) -> void:
	d.flows.append({"s0": s0, "s1": s1, "x": x})
	d._coin_line(s0 + 4.0, s1 - 4.0, x, 0.9, 5.0)


static func whirl(d: TrackData, s: float, x: float) -> void:
	d.obstacles.append({"type": "whirl", "s": s, "s0": s - 1.7, "s1": s + 1.7, "x": x, "x0": x - 1.7, "x1": x + 1.7, "y0": 0.0, "y1": 0.4, "alive": true})


## خط اليراعات: يسير في وسط مسار نحو 18 م ثم ينتقل إلى جاره، فتتبعه بسحبة.
static func trail_x(q: Array, s: float) -> float:
	var u := (s - float(q[0])) / 18.0
	var i := int(floorf(u))
	return lerpf(_trail_lane(i, q), _trail_lane(i + 1, q), smoothstep(0.62, 1.0, u - i))


const _WALK := [0.0, 1.0, 0.0, -1.0, -1.0, 0.0, 1.0, 1.0, 0.0, -1.0, 0.0, 1.0]
static func _trail_lane(i: int, q: Array) -> float:
	return 4.0 * float(_WALK[posmod(i + int(float(q[2]) * 5.0), _WALK.size())])
