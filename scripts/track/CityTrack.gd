class_name CityTrack
extends RefCounted
## محتوى حلبة «المدينة» (layout 7): شوارع نيون مرتفعة ليلًا. ما يميزها:
## 1) الطيران بأجنحة نفاثة بين الأبراج: ثلاثة ارتفاعات، حلقات وطائرات توصيل. 2) الأنبوب المضيء: يُركض على جدرانه.
## 3) الجسور الضوئية: مسارات تنطفئ وتضيء بإيقاع ثابت. 4) مسرّعات إيقاعية، وسيارات طائرة وترام عابر.

const NAMES := ["زقاق السوق", "نفق المترو", "جسر القطار"]
const WINGS := [[443.0, 641.0], [1189.0, 1341.0]]
const TUBE := [826.0, 1022.0]
const TUBE_R := 6.6
const METRO := [62.0, 228.0]          # نفق المترو المغلق (على طريقه)
const TUBE_W := 8.7                # أقصى إزاحة جانبية داخل الأنبوب (فوق الجدار)
const WING_W := 7.4
const LV := [0.9, 3.9, 6.9]        # ارتفاعات الطيران الثلاثة
const BEAT := 1.6                  # إيقاع المدينة: كل شيء يضيء وينطفئ عليه
const GRID := [[196.0, 209.0], [219.0, 232.0], [242.0, 255.0], [1428.0, 1441.0], [1452.0, 1465.0], [1476.0, 1489.0]]


static func build(d: TrackData) -> void:
	d.has_heights = true
	var L: float = TrackData.COLX[0]
	var M: float = TrackData.COLX[1]
	var R: float = TrackData.COLX[2]
	d.wings = WINGS.duplicate(true)
	d.curls = [[TUBE[0], TUBE[1], TUBE_R]]
	# 1) الشارع الكبير 0-120: سيارات طائرة قادمة نحوك
	d._coin_line(28, 48, M)
	beat_pads(d, 40.0, 0)
	d._car(24.0, 112.0, L, -8.0, 0.0)
	d._car(18.0, 58.0, R, -6.0, 20.0)
	d._crate(74, M)
	d._coin_line(82, 104, M, 0.9, 3.5)
	d._log(112, -6.0, 1.0)
	# 2) منعطف قائم ثم الجسور الضوئية فوق القناة
	d._crate(146, R)
	d._coin_line(136, 160, L, 0.9, 3.5)
	beat_pads(d, 182.0, 1)
	for g in range(3):
		light_bridge(d, GRID[g][0], GRID[g][1], g)
	d._pad(264, M)
	d._vine(282, -6.0, 6.0)
	# 3) منعطف قائم وصعود إلى منصة الإقلاع
	d._tram(318, 9.0, 0.0)
	d._coin_line(326, 346, R, 0.9, 3.5)
	d._hammers(366, 0.0)
	d._crate(388, R)
	d._crate(388, M)
	d._log(410, -2.0, 6.0)
	wing_launch(d, 436.0)
	# 4) الطيران الأول: خط حلقات متعرج بين الأبراج
	for q in [[462, 0.0, 1], [482, -3.6, 1], [502, -4.8, 2], [524, 0.0, 2], [546, 4.4, 1], [568, 4.8, 0], [590, 0.0, 1], [612, -3.0, 0]]:
		ring(d, q[0], q[1], q[2])
	d._drone(472, 4.0, 1)
	d._drone(492, 1.0, 1)
	d._drone(512, 0.0, 1)
	d._drone(512, 5.0, 2)
	d._holo(535, 1)
	d._drone(556, -1.0, 1)
	d._drone(558, -4.5, 0)
	d._drone(579, 1.0, 0)
	d._holo(600, 2)
	d._drone(601, 5.0, 0)
	d._drone(622, 2.0, 0)
	# 5) أسطح الأبراج: قفزتان
	d._coin_line(650, 664, M, 0.9, 3.5)
	d._crate(672, L)
	d._crate(672, R)
	d._launch(693, 709, 3.0)
	d._pit(720.0, 724.0, 6)
	d._launch(735, 751, 2.0)
	d._coin_line(764, 784, R, 0.9, 3.5)
	d._vine(792, -6.0, 6.0)
	d._pad(806, M)
	# 6) الأنبوب المضيء: الأرض تلتف، والجدران طريق
	for q in range(26):      # خيط عملات يتلوى على الجدران
		var s := 846.0 + q * 5.6
		d.coins.append(Vector3(s, 6.6 * sin(q * 0.42), 0.9))
	for q in [[852, 6.4], [886, -6.6], [920, 6.4], [954, -6.6], [988, 6.0]]:
		d._pad(q[0], q[1])
	d._crate(864, -1.0)
	d._crate(864, 1.6)
	d._log(878, -3.2, 3.2)
	d._crate(902, 4.6)
	d._hammers(914, 0.6)
	d._crate(934, -3.4)
	d._log(946, -1.0, 7.0)
	d._crate(968, 1.4)
	d._log(980, -7.0, 0.5)
	d._crate(1004, -3.0)
	d._crate(1004, 3.0)
	# 7) ساحة الترام
	beat_pads(d, 1036.0, 2)
	d._tram(1050, 8.0, 0.4)
	d._coin_line(1056, 1074, L, 0.9, 3.5)
	d._crate(1082, M)
	d._crate(1082, R)
	d._tram(1106, -9.0, 0.0)
	d._car(1112.0, 1174.0, M, -7.0, 20.0)
	d._pad(1130, L)
	d._log(1148, -1.0, 6.0)
	wing_launch(d, 1182.0)
	# 8) الطيران الثاني: أضيق وأسرع
	for q in [[1206, 0.0, 1], [1224, 3.8, 2], [1242, 4.8, 1], [1260, 0.0, 0], [1278, -4.4, 1], [1296, -3.0, 2], [1314, 1.0, 1]]:
		ring(d, q[0], q[1], q[2])
	d._drone(1215, -1.0, 1)
	d._drone(1215, 3.0, 1)
	d._holo(1233, 0)
	d._drone(1233, 1.0, 2)
	d._drone(1251, 4.0, 0)
	d._drone(1251, 0.5, 1)
	d._holo(1269, 1)
	d._drone(1287, 0.0, 1)
	d._drone(1287, -5.0, 2)
	d._holo(1305, 0)
	d._drone(1324, -2.0, 1)
	# 9) الشارع الأخير: جسور ضوئية أسرع ثم منصة النهاية
	d._crate(1360, L)
	d._crate(1360, M)
	d._coin_line(1352, 1370, R, 0.9, 3.5)
	d._tram(1392, 9.0, 0.8)
	d._vine(1416, -6.0, 6.0)
	for g in range(3, 6):
		light_bridge(d, GRID[g][0], GRID[g][1], g)
	beat_pads(d, 1500.0, 0)
	d._launch(1514, 1532, 1.0, 14.5)
	d._car(1534.0, 1580.0, R, -6.0, 0.0)
	beat_pads(d, 1552.0, 1)
	d._coin_line(1556, 1584, M, 0.9, 3.0)
	d.common_off.append([TrackData.LENGTH + 40.0, d.common_off[d.common_off.size() - 1][1]])
	for s in [58.0, 170.0, 268.0, 352.0, 650.0, 757.0, 838.0, 910.0, 996.0, 1066.0, 1120.0, 1348.0, 1406.0, 1444.0, 1540.0]:
		for x in [-4.2, -1.4, 1.4, 4.2]:
			d.boxes.append({"s": s, "x": x})
	for q in [[534.0, 1], [1242.0, 1]]:      # صناديق في الجو
		for x in [-2.6, 2.6]:
			d.boxes.append({"s": q[0] + 4.0, "x": x, "y": LV[q[1]] + 0.6})
	_branches(d)


static func _branches(d: TrackData) -> void:
	for q in [[0, 70.0], [0, 170.0], [1, 66.0], [1, 190.0], [2, 84.0]]:
		for x in [-2.6, 0.0, 2.6]:
			d.boxes.append({"s": TrackData.br_s(q[0], q[1]), "x": x})
	# أ) زقاق السوق: ضيق ومزدحم
	var a := TrackData.br_s(0, 0.0)
	d.branches[0]["mul"] = 1.02
	d._coin_line(a + 40, a + 56, 0.0, 0.9, 3.5)
	d._crate(a + 82, -2.6)
	d._crate(a + 82, 0.0)
	d._log(a + 98, -1.0, 4.4)
	d._pad(a + 112, 0.0)
	d._roller(a + 128, 0.0, 2.2, 1.6, 0.0)
	d._vine(a + 146, -4.4, 4.4)
	d._crate(a + 186, 2.6)
	d._crate(a + 186, 0.0)
	d._br_launch(0, 208.0, 222.0)
	d._log(a + 246, -4.4, 1.0)
	# ب) نفق المترو: على الأرض بدل الطيران
	var b := TrackData.br_s(1, 0.0)
	d.branches[1]["mul"] = 1.07
	for c in range(3):
		d.tunnels.append({"s0": b + METRO[0], "s1": b + METRO[1], "col": c, "height": 6.4, "cave": true})
	d._coin_line(b + 44, b + 60, 0.0, 0.9, 3.5)
	d._log(b + 84, -4.4, 1.0)
	d._crate(b + 104, 2.6)
	d._crate(b + 104, 0.0)
	d._pad(b + 120, 0.0)
	d._pit(b + 136, b + 140, 7)
	d._coin_arc(b + 138, 0.0, 9.0, 2.7, 5)
	d._vine(b + 158, -4.4, 4.4)
	d._roller(b + 176, 0.0, 2.2, 1.7, 0.5)
	d._pad(b + 206, 0.0)
	d._pit(b + 222, b + 226, 7)
	d._coin_arc(b + 224, 0.0, 9.0, 2.7, 5)
	# ج) جسر القطار: قصير ومليء بالفجوات
	var c := TrackData.br_s(2, 0.0)
	d.branches[2]["mul"] = 0.86
	d._pit(c + 48, c + 52, 7)
	d._coin_arc(c + 50, 0.0, 9.0, 2.7, 5)
	d._log(c + 68, -4.4, 1.0)
	d._pit(c + 98, c + 102, 7)
	d._coin_arc(c + 100, 0.0, 9.0, 2.7, 5)
	d._vine(c + 118, -4.4, 4.4)
	d._pit(c + 134, c + 138, 7)
	if TrackData.gold >= 0 and TrackData.gold < 3:
		var g := TrackData.br_s(TrackData.gold, 0.0)
		d.branches[TrackData.gold]["mul"] += 0.05
		for l in [[62.0, 158.0, 234.0], [74.0, 148.0, 194.0], [38.0, 78.0, 148.0]][TrackData.gold]:
			d._pad(g + float(l), 0.0)
			for x in [-1.6, 1.6]:
				d._coin_line(g + float(l) + 3.0, g + float(l) + 9.0, x, 0.9, 2.0)


## جسر ضوئي: ثلاثة مسارات، ينطفئ واحد منها في كل نبضة (مسار آمن دائمًا).
static func light_bridge(d: TrackData, s0: float, s1: float, k: int) -> void:
	for c in range(3):
		d.pits.append({"s0": s0, "s1": s1, "mask": 1 << c, "per": BEAT * 3.0, "on": BEAT * 2.0, "ph": BEAT * ((c * (1 if k % 2 == 0 else 2) + k) % 3)})
	d.signs.append(s0 - 7.0)


## ثلاثة مسرّعات تضيء بالتناوب: المضيء فقط يدفعك.
static func beat_pads(d: TrackData, s: float, k: int) -> void:
	for c in range(3):
		d.pads.append({"s": s, "x": TrackData.COLX[c], "used": false, "per": BEAT * 1.5, "on": BEAT * 0.75, "ph": BEAT * 0.5 * ((c + k) % 3)})


static func ring(d: TrackData, s: float, x: float, lv: int) -> void:
	d.rings.append({"s": s, "x": x, "y": LV[lv] + 0.75, "lv": lv})
	for q in [-3.0, 0.0, 3.0]:
		d.coins.append(Vector3(s + q, x, LV[lv] + 0.75))


## منصة إقلاع: تدفعك إلى الهواء ثم تنفتح الأجنحة.
static func wing_launch(d: TrackData, s: float) -> void:
	d.launches.append({"s": s, "v": 12.0, "g1": s + 8.0})
	for x in TrackData.COLX:
		d.pads.append({"s": s - 1.5, "x": x, "used": false, "ramp": true})


## مضاء الآن؟ (للجسور والمسرّعات)
static func lit(p: Dictionary, t: float) -> bool:
	return fposmod(t + float(p.ph), float(p.per)) < float(p.on)


## كم ثانية حتى ينطفئ (أو -1 إن كان منطفئًا)
static func left(p: Dictionary, t: float) -> float:
	var q := fposmod(t + float(p.ph), float(p.per))
	return float(p.on) - q if q < float(p.on) else -1.0


static func tram_x(o: Dictionary, t: float) -> float:
	var span := 46.0
	var q := fposmod(absf(float(o.v)) * (t + float(o.phase) * 2.0), span) - span * 0.5
	return q * signf(float(o.v))
