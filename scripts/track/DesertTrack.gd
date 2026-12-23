class_name DesertTrack
extends RefCounted
## محتوى حلبة «الصحراء» (layout 8). ما يميزها: ركوب النعام في الكثبان (قفز أعلى ورفرفة ثانية في الهواء)،
## وبوابات سحرية: يختار اللاعب بوابة فينتقل إلى مكان آخر (واحة، قناة معلقة، سرداب...)، وأبواب حجرية متحركة، وأشواك دورية، وزوابع ترفعك.

const NAMES := ["القناة المعلقة", "سرداب الهرم", "ممر العاصفة", "نهر النخيل"]
const MAIN_NAMES := {600: "الواحة", 1310: "الكثبان"}
const RIDES := [[206.0, 486.0], [1318.0, 1470.0]]      # النعام
const WARPS := [600, 880, 1090, 1310, 1480]


static func build(d: TrackData) -> void:
	d.has_heights = true
	var L: float = TrackData.COLX[0]
	var M: float = TrackData.COLX[1]
	var R: float = TrackData.COLX[2]
	d.rides = RIDES.duplicate(true)
	# 1) وادي الأقواس 0-206
	d._coin_line(28, 48, M)
	d._crate(58, R)
	d._spikes(76, -6.0, 0.0, 0.0)
	d._coin_line(68, 84, R, 0.9, 3.5)
	d._log(100, -2.0, 6.0)
	d._pad(116, L)
	d._spikes(130, 0.0, 6.0, 0.5)
	d._crate(130, L)
	d._roller(152, 0.0, 3.4, 1.5, 0.0)
	d._pit(172.0, 176.0, 7)
	d._coin_arc(174.0, M, 9.0, 2.7, 5)
	d._vine(192, -6.0, 6.0)
	# 2) الكثبان على ظهر النعام 206-486: فجوات واسعة وصبار وزوابع
	d._log(232, -6.0, -1.0)
	d._log(232, 2.0, 6.0)
	d._pit(252.0, 259.5, 7)
	d._coin_arc(256.0, M, 13.0, 3.4, 7)
	d._devil(280, 0.0, 3.4, 1.0, 0.0)
	d._log(300, -2.0, 6.0)
	d._coin_line(292, 308, L, 0.9, 3.5)
	d._pit(324.0, 332.0, 7)
	d._coin_arc(328.0, R, 13.0, 3.4, 7)
	d._log(350, -6.0, 1.0)
	d._pad(364, R)
	d._log(382, -1.0, 6.0)
	d._pit(402.0, 410.0, 3)
	d._pit(402.0, 410.0, 4)
	d._devil(430, 1.0, 3.0, 1.2, 1.0)
	d._log(448, -6.0, -2.0)
	d._log(448, 2.0, 6.0)
	d._coin_line(440, 456, M, 0.9, 3.5)
	d._crate(468, R)
	d._crate(468, L)
	# 3) درج المعبد ثم قاعة البوابات الثلاث
	d._spikes(504, -6.0, -2.0, 0.0)
	d._spikes(504, 2.0, 6.0, 0.5)
	d._door(526, 0.0)
	d._coin_line(538, 552, M, 0.9, 3.5)
	d._crate(560, M)
	# 4) الواحة 600-880
	d._coin_line(612, 628, M, 0.9, 3.5)
	d._roller(644, 0.0, 3.4, 1.5, 0.4)
	d._pit(664.0, 668.0, 7)
	d._coin_arc(666.0, M, 9.0, 2.7, 5)
	d._pit(682.0, 686.0, 3)
	d._crate(704, R)
	d._crate(704, M)
	d._log(722, -2.0, 6.0)
	d._pad(738, L)
	d._hammers(756, 0.0)
	d._pit(776.0, 780.0, 7)
	d._pit(794.0, 798.0, 7)
	d._coin_arc(796.0, M, 9.0, 2.7, 5)
	d._vine(816, -6.0, 6.0)
	d._crate(836, L)
	d._crate(836, M)
	d._coin_line(846, 866, R, 0.9, 3.5)
	# 5) داخل الهرم 880-1090: أبواب متحركة وأشواك
	d._door(908, 0.0)
	d._spikes(928, -6.0, 6.0, 0.0)
	d._door(952, 1.6)
	d._coin_line(962, 978, L, 0.9, 3.5)
	d._spikes(976, -2.0, 6.0, 0.4)
	d._roller(994, 0.0, 3.4, 1.7, 0.0)
	d._door(1014, 3.0)
	d._log(1034, -6.0, 6.0)
	d._spikes(1050, -6.0, 6.0, 0.6)
	d._pad(1066, M)
	# 6) القناة العالية 1090-1310
	d._coin_line(1102, 1118, M, 0.9, 3.5)
	d._pit(1128.0, 1132.0, 6)
	d._crate(1146, L)
	d._launch(1160, 1176, 1.0)
	d._pit(1194.0, 1206.0, 1)
	d._crate(1200, R)
	d._pit(1222.0, 1226.0, 7)
	d._coin_arc(1224.0, M, 9.0, 2.7, 5)
	d._hammers(1244, 1.0)
	d._launch(1262, 1278, 1.0)
	d._coin_line(1284, 1300, M, 0.9, 3.5)
	# 7) الكثبان الثانية 1310-1480
	d._log(1336, -6.0, 1.0)
	d._pit(1352.0, 1360.0, 7)
	d._coin_arc(1356.0, M, 13.0, 3.4, 7)
	d._devil(1378, 0.0, 3.4, 1.2, 0.5)
	d._log(1394, 0.0, 6.0)
	d._pit(1412.0, 1420.0, 7)
	d._coin_arc(1416.0, L, 13.0, 3.4, 7)
	d._pad(1432, R)
	d._log(1448, -6.0, -1.0)
	# 8) الساحة 1480-1570
	d._pad(1492, M)
	d._door(1512, 0.0)
	d._spikes(1530, -6.0, 6.0, 0.0)
	d._coin_line(1540, 1564, M, 0.9, 3.0)
	d.common_off.append([TrackData.LENGTH + 40.0, d.common_off[d.common_off.size() - 1][1]])
	for s in [90.0, 162.0, 220.0, 312.0, 420.0, 548.0, 654.0, 730.0, 806.0, 896.0, 984.0, 1078.0, 1140.0, 1214.0, 1326.0, 1386.0, 1440.0, 1500.0]:
		for x in [-4.2, -1.4, 1.4, 4.2]:
			d.boxes.append({"s": s, "x": x})
	_branches(d)


static func _branches(d: TrackData) -> void:
	for q in [[0, 40.0], [0, 176.0], [1, 24.0], [1, 160.0], [2, 74.0], [3, 74.0]]:
		for x in [-2.6, 0.0, 2.6]:
			d.boxes.append({"s": TrackData.br_s(q[0], q[1]), "x": x})
	# أ) القناة المعلقة: عالية وضيقة، فجوات كثيرة
	var a := TrackData.br_s(0, 0.0)
	d.branches[0]["mul"] = 1.05
	d._coin_line(a + 16, a + 32, 0.0, 0.9, 3.5)
	d._pit(a + 56, a + 60, 7)
	d._coin_arc(a + 58, 0.0, 9.0, 2.7, 5)
	d._crate(a + 78, -2.6)
	d._crate(a + 78, 0.0)
	d._br_launch(0, 100.0, 114.0)
	d._log(a + 134, -1.0, 4.4)
	d._pit(a + 154, a + 158, 3)
	d._pad(a + 192, 0.0)
	d._pit(a + 206, a + 210, 7)
	d._coin_arc(a + 208, 0.0, 9.0, 2.7, 5)
	d._vine(a + 232, -4.4, 4.4)
	# ب) سرداب الهرم: أشواك وأبواب
	var b := TrackData.br_s(1, 0.0)
	d.branches[1]["mul"] = 1.07
	d._spikes(b + 46, -4.4, 4.4, 0.0)
	d._crate(b + 70, 2.6)
	d._door(b + 90, 0.8)
	d._coin_line(b + 98, b + 112, 0.0, 0.9, 3.5)
	d._roller(b + 130, 0.0, 2.2, 1.6, 0.0)
	d._door(b + 156, 2.2)
	d._spikes(b + 186, -4.4, 4.4, 0.5)
	d._pad(b + 204, 0.0)
	d._vine(b + 226, -4.4, 4.4)
	d._coin_line(b + 236, b + 262, 0.0, 0.9, 3.5)
	# ج) ممر العاصفة: زوابع ترفعك فوق كل شيء
	var c := TrackData.br_s(2, 0.0)
	d.branches[2]["mul"] = 1.15
	d._devil(c + 34, 0.0, 2.0, 1.0, 0.0)
	d._log(c + 54, -4.4, 4.4)
	d._devil(c + 90, 0.0, 2.0, 1.3, 0.7)
	d._crate(c + 112, 0.0)
	d._crate(c + 112, 2.6)
	d._pit(c + 134, c + 138, 7)
	d._coin_arc(c + 136, 0.0, 9.0, 2.7, 5)
	# د) نهر النخيل: منصات فوق الماء
	var e := TrackData.br_s(3, 0.0)
	d.branches[3]["mul"] = 1.15
	d._coin_line(e + 14, e + 28, 0.0, 0.9, 3.5)
	for g in [40.0, 56.0, 98.0, 114.0]:
		d._pit(e + g, e + g + 4.0, 7)
		d._coin_arc(e + g + 2.0, 0.0, 8.0, 2.5, 4)
	d._pad(e + 80, 0.0)
	d._log(e + 142, -4.4, 1.0)
	if TrackData.gold >= 0:
		var g2 := TrackData.br_s(TrackData.gold, 0.0)
		d.branches[TrackData.gold]["mul"] += 0.05
		for l in [[36.0, 144.0, 222.0], [28.0, 116.0, 246.0], [20.0, 72.0, 122.0], [24.0, 72.0, 130.0]][TrackData.gold]:
			d._pad(g2 + float(l), 0.0)
			for x in [-1.6, 1.6]:
				d._coin_line(g2 + float(l) + 2.0, g2 + float(l) + 6.0, x, 0.9, 2.0)


## الأشواك مرفوعة الآن؟ ترتفع 1.3 ث من كل 2.8 ث.
static func spike_k(o: Dictionary, t: float) -> float:
	var q := fposmod(t + float(o.phase) * 2.8, 2.8)
	return smoothstep(0.0, 0.14, q) * smoothstep(1.35, 1.2, q)


## موضع فتحة الباب الحجري.
static func door_x(o: Dictionary, t: float) -> float:
	return float(o.amp) * sin(0.95 * t + float(o.phase))


static func devil_x(o: Dictionary, t: float) -> float:
	return float(o.cx) + float(o.amp) * sin(float(o.omega) * t + float(o.phase))
