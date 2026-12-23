class_name SnowTrack
extends RefCounted
## محتوى حلبة «قمة الثلج» (layout 5). ثلاثة أساليب في سباق واحد: تزلج بين البوابات، جري فوق الجسر وفي الغابة، وهروب من الانهيار الثلجي.

const NAMES := ["وادي الجليد", "غابة رجل الثلج", "درب الشفق", "النهر المتجمد"]
const AVA := [898.0, 1156.0]             # نطاق الانهيار الثلجي
const LAKE := [366.0, 560.0]


static func build(d: TrackData) -> void:
	d.has_heights = true
	var M: float = TrackData.COLX[1]
	var R: float = TrackData.COLX[2]
	var L: float = TrackData.COLX[0]
	d.rides = [[54.0, 566.0], [896.0, 1380.0], [TrackData.br_s(2, 0.0), TrackData.br_s(2, 400.0)]]
	# 1) معسكر القمة: انطلاق ثم ركوب الألواح
	d._coin_line(28, 48, M)
	d._gate(74, -3.0)
	d._gate(94, 2.8)
	d._rail(98.0, 111.0, 4.3)
	d._gate(114, -2.8)
	d._crate(126, M)
	d._gate(136, 3.0)
	# 2) القناة الجليدية: منعطفا دبوس مائلان
	d._crate(156, L)
	d._crate(156, M)
	d._gate(172, 2.6)
	d._gate(190, 4.0)
	d._roller(206, -1.0, 3.0, 1.4, 0.0)
	d._gate(222, 3.2)
	d._rail(226.0, 241.0, 4.3)
	d._gate(254, -2.6)
	d._log(268, -1.8, 6.0)
	d._gate(284, -4.0)
	d._crate(300, L)
	d._crate(300, M)
	d._gate(314, 1.5)
	# 3) الشلال المتجمد: قفزة 9 أمتار إلى البحيرة
	d.canyon.append([341.0, 362.0])
	d._launch(338, 362, 9.0, 14.5)
	# 4) البحيرة المتجمدة: جليد زلق، شقوق، وكرات ثلج تعبر
	d._pit(396.0, 402.0, 2)
	d._coin_line(388, 410, R, 0.9, 3.5)
	d._roller(420, 0.0, 3.6, 1.3, 0.0)
	d._kick(440, M, 12.5)
	d._pit(444.0, 450.0, 7)
	d._gate(470, -3.2)
	d._pit(486.0, 490.0, 5)
	d._gate(488, 0.0)
	d._roller(508, 0.0, 3.6, 1.5, 1.5)
	d._gate(526, 3.2)
	d._rail(531.0, 549.0, 4.3)
	d._crate(544, L)
	d._crate(544, M)
	# 5) الجسر الحجري: جري فوق الوادي
	d._pit(618.0, 622.0, 3)
	d._coin_line(610, 628, R, 0.9, 3.5)
	d._pit(646.0, 650.0, 6)
	d._coin_line(638, 656, L, 0.9, 3.5)
	d._hammers(668, 0.0)
	d._crate(684, R)
	d._crate(684, M)
	d._coin_line(676, 692, L, 0.9, 3.5)
	d._pit(702.0, 706.0, 7)
	d._coin_arc(704.0, M, 9.0, 2.7, 5)
	d._vine(734, -6.0, 6.0)
	# 6) الغابة البيضاء
	d._crate(784, R)
	d._log(800, -6.0, 1.0)
	d._coin_line(792, 808, R, 0.9, 3.5)
	d._roller(822, 0.0, 3.4, 1.6, 0.4)
	d._hammers(844, 1.2)
	d._crate(862, L)
	d._crate(862, R)
	d._pad(878, M)
	# 7) منحدر الانهيار: أسرع مقطع، كرات ثلج تتدحرج معك والانهيار خلفك
	d._gate(914, -2.0)
	d._ball(905.0, 1040.0, -3.6, 7.0, 0.0)
	d._ball(905.0, 1040.0, 3.4, 6.0, 74.0)
	d._gate(938, 2.6)
	d._kick(972, L, 12.8)
	d._crate(976, R)
	d._gate(998, 2.4)
	d._crate(1016, L)
	d._crate(1016, M)
	d._gate(1034, 3.0)
	d._ball(1046.0, 1150.0, 0.0, 6.5, 30.0)
	d._ball(1046.0, 1150.0, 4.0, 5.5, 85.0)
	d._gate(1062, -2.8)
	d._kick(1086, R, 12.8)
	d._gate(1112, -2.0)
	d._rail(1114.0, 1127.0, -4.3)
	d._log(1130, -6.0, 0.0)
	d._coin_line(1122, 1140, R, 0.9, 3.5)
	d.canyon.append([1161.0, 1180.0])
	d._launch(1158, 1180, 6.0, 14.0)
	# 8) الكهف الجليدي الملتف
	for c in range(3):
		d.tunnels.append({"s0": 1206.0, "s1": 1290.0, "col": c, "height": 8.2, "cave": true})
	d._gate(1204, -2.4)
	d._crate(1220, R)
	d._crate(1220, M)
	d._gate(1236, -3.8)
	d._vine(1254, -6.0, 6.0)
	d._gate(1272, -1.0)
	d._roller(1288, 0.0, 3.2, 1.6, 0.8)
	d._gate(1306, 3.4)
	d._rail(1308.0, 1322.0, 4.0)
	d._gate(1324, 4.0)
	d._crate(1340, R)
	d._crate(1340, M)
	d._gate(1354, -1.0)
	d._kick(1372, M, 12.0)
	# 9) قرية النهاية: الأمتار الأخيرة جريًا
	d._log(1404, -6.0, 1.0)
	d._crate(1422, R)
	d._coin_line(1412, 1430, L, 0.9, 3.5)
	d._vine(1442, -6.0, 2.0)
	d._pad(1458, M)
	d._coin_line(1466, 1494, M, 0.9, 3.0)
	d.common_off.append([TrackData.LENGTH + 40.0, d.common_off[d.common_off.size() - 1][1]])
	_branches(d)


static func _branches(d: TrackData) -> void:
	for s in [62.0, 146.0, 244.0, 378.0, 460.0, 604.0, 662.0, 774.0, 832.0, 926.0, 1048.0, 1190.0, 1314.0, 1392.0]:
		for x in [-4.2, -1.4, 1.4, 4.2]:
			d.boxes.append({"s": s, "x": x})
	for q in [[0, 62.0], [0, 142.0], [1, 60.0], [2, 74.0], [3, 46.0]]:
		for x in [-2.6, 0.0, 2.6]:
			d.boxes.append({"s": TrackData.br_s(q[0], q[1]), "x": x})
	# أ) وادي الجليد: ينزل تحت الجسر الحجري
	var a := TrackData.br_s(0, 0.0)
	d.branches[0]["mul"] = 1.13
	d._coin_line(a + 40, a + 54, 0.0, 0.9, 3.5)
	d._crate(a + 72, -2.6)
	d._crate(a + 72, 0.0)
	d._br_launch(0, 88.0, 101.0)
	d._roller(a + 118, 0.0, 2.2, 1.6, 0.0)
	d._vine(a + 134, -4.4, 4.4)
	d._log(a + 156, -1.0, 4.4)
	# ب) غابة رجل الثلج
	var b := TrackData.br_s(1, 0.0)
	d.branches[1]["mul"] = 1.07
	d._log(b + 46, -4.4, 0.8)
	d._coin_line(b + 40, b + 54, 2.8, 0.9, 3.5)
	d._crate(b + 72, 2.6)
	d._crate(b + 72, 0.0)
	d._roller(b + 90, 0.0, 2.2, 1.7, 0.6)
	d._pad(b + 104, 0.0)
	# ج) درب الشفق: تزلج على حافة الجبل، قفزات متتالية
	var c := TrackData.br_s(2, 0.0)
	d.branches[2]["mul"] = 1.12
	d._kick(c + 50, 0.0, 12.0)
	d._gate(c + 88, 1.6)
	d._kick(c + 106, 0.0, 12.0)
	d._crate(c + 134, -2.0)
	# د) النهر المتجمد
	var e := TrackData.br_s(3, 0.0)
	d.branches[3]["mul"] = 1.07
	d._crate(e + 44, 2.0)
	d._pit(e + 58, e + 62, 7)
	d._coin_arc(e + 60.0, 0.0, 9.0, 2.7, 5)
	d._log(e + 78, -4.4, 0.6)
	if TrackData.gold >= 0:
		var g := TrackData.br_s(TrackData.gold, 0.0)
		d.branches[TrackData.gold]["mul"] += 0.05
		var ls: Array = [[52.0, 112.0, 166.0], [34.0, 60.0, 112.0], [34.0, 80.0, 146.0], [24.0, 70.0]][TrackData.gold]
		for l in ls:
			d._pad(g + float(l), 0.0)
			for x in [-1.6, 1.6]:
				d._coin_line(g + float(l) + 3.0, g + float(l) + 9.0, x, 0.9, 2.0)
