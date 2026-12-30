class_name TrackData
extends RefCounted
## بيانات المسار (منطق بحت بلا رسوم): الخط المركزي، الحفر، العقبات، العملات، المسرّعات.
## المسار «جسر الغابة». الإحداثيات: s = المسافة على طول المسار، x = الإزاحة الجانبية (+ يمين).

const STEP := 1.0
const HALF_W := 6.0
const COL_W := 4.0
static var LENGTH := 1060.0       # وادي الشلالات (4) أطول: 1500 / 1430
static var FINISH_S := 1000.0
const GATE_S := 26.0                # قوس البداية: من يعبر النهاية في لفة غير أخيرة يخرج منه
static var LAPS := 1                # كم مرة تُقطع الحلبة في هذا السباق
static var short_end := -1.0      # خط نهاية مبكر (سباق التدريب)
const START_S := 8.0
static var start_s := 0.0          # بداية مراحل المغامرة القصيرة: من منتصف الحلبة

## تخطيط الخط المركزي: 0 الحالي (شبه مستقيم، مستقر)، 1 «غابة متعرجة» تجريبي (فرع art-premium) بمنعطفات واضحة وتلال.
static var layout := 0


## الحلبات المجسمة ذات الطرق المتعددة: 4 وادي الشلالات (جري)، 5 قمة الثلج (تزلج).
static func is_kit() -> bool:
	return layout >= 4


static func is_snow() -> bool:
	return layout == 5


static func art() -> GDScript:
	return ForestArt if layout == 9 else DesertArt if layout == 8 else CityArt if layout == 7 else VolcArt if layout == 6 else SnowArt if layout == 5 else ValleyArt


static func br_names() -> Array:
	return ForestTrack.NAMES if layout == 9 else DesertTrack.NAMES if layout == 8 else CityTrack.NAMES if layout == 7 else VolcTrack.NAMES if layout == 6 else SnowTrack.NAMES if layout == 5 else BR_NAMES


static func br_name(k: int) -> String:
	return br_names()[k]


## البركان (6): حلقة تُقطع ثلاث مرات.
static func is_volcano() -> bool:
	return layout == 6


## المدينة (7): طيران، أنبوب، وجسور ضوئية.
static func is_city() -> bool:
	return layout == 7


## الصحراء (8): قطع منفصلة تصلها بوابات، ونعام.
static func is_desert() -> bool:
	return layout == 8


## الغابة (9): وديان فطر وكروم وقوارب أوراق.
static func is_forest() -> bool:
	return layout == 9


## حلبات البوابات: المسار قطع منفصلة في العالم.
## لفات الحلبة نفسها داخل المسافة الواحدة (البركان حلقة تُقطع ثلاث مرات).
static func loops() -> int:
	return VolcTrack.LAPS if layout == 6 else 1


static func lap_len() -> float:
	return FINISH_S - GATE_S


static func race_len() -> float:
	return FINISH_S + lap_len() * (LAPS - 1)


## من أين يُقاس تقدم هذا السباق.
static func from_s() -> float:
	return start_s + START_S


static func has_warps() -> bool:
	return layout == 8


var count := 0
var pos := PackedVector3Array()
var fwd := PackedVector3Array()
var pits: Array = []
var obstacles: Array = []
var coins: Array = []        # Vector3(s, x, y)
var pads: Array = []         # {s, x, used}
var canyon: Array = []       # نطاقات [s0, s1] يظهر فيها الوادي المائي بدل الأرض
var boxes: Array = []         # صناديق الأدوات {s, x}
var signs: Array = []        # لافتات تحذير قبل الحفر

## ---- تجريبي (layout 2): ارتفاعات لكل عمود + تفرعات + أنفاق. الافتراضي بلا أثر (كل الارتفاعات صفر).
var has_heights := false
var col_off: Array = [[], [], []]      # لكل عمود مفاتيح [s, ارتفاع نسبةً للخط المركزي]
var common_off: Array = []             # فرق ارتفاع مشترك لكل الأعمدة (مثل هبوط قفزة الوادي)
var forks: Array = []                  # {id, s0, s1, high_col, low_col}
var tunnels: Array = []                # {s0, s1, col, height}
var mounds: Array = []                 # كتل جبلية للرسم فقط {s0, s1, x0, x1, top}

const COLX := [-4.0, 0.0, 4.0]

# ------------------------------------------------------------------ الطرق البديلة
## كل طريق بديل مسار مستقل في العالم. موضعه s = BR*(رقمه+1) + المسافة عليه، فتعمل كل الدوال نفسها،
## ومن على طريقين مختلفين لا يتلامسون. prog() تحوّل أي s إلى تقدم مكافئ على الطريق الرئيسي (للترتيب).
const BR := 10000.0
const BR_HALF := 4.4
const BR_NAMES := ["وادي الفطر", "درب الجبل", "المرج المشمس", "جسر المغامرين"]
## محسوبة بأداة التصميم (نقطة كل 3 م): x, y, z
const BR_PATH := [
	{"id": "A", "s0": 46.0, "x0": -4.0, "s1": 311.0, "x1": -3.15, "len": 255, "pts": [-4.00, 0.00, -46.00, -4.00, -0.00, -49.00, -4.00, -0.00, -51.99, -4.02, -0.02, -54.99, -4.06, -0.05, -57.98, -4.14, -0.12, -60.98, -4.25, -0.20, -63.97, -4.40, -0.31, -66.96, -4.59, -0.43, -69.95, -4.80, -0.56, -72.94, -5.04, -0.68, -75.93, -5.30, -0.79, -78.91, -5.58, -0.90, -81.89, -5.88, -0.98, -84.88, -6.20, -1.00, -87.85, -6.52, -0.99, -90.83, -6.85, -1.01, -93.81, -7.18, -1.09, -96.79, -7.51, -1.20, -99.77, -7.84, -1.32, -102.74, -8.16, -1.45, -105.72, -8.47, -1.58, -108.70, -8.77, -1.71, -111.68, -9.05, -1.84, -114.67, -9.31, -1.98, -117.65, -9.54, -2.11, -120.64, -9.75, -2.24, -123.63, -9.93, -2.37, -126.62, -10.07, -2.49, -129.61, -10.18, -2.61, -132.60, -10.25, -2.73, -135.60, -10.27, -2.84, -138.59, -10.25, -2.94, -141.59, -10.18, -3.04, -144.58, -10.06, -3.14, -147.58, -9.88, -3.22, -150.57, -9.65, -3.30, -153.55, -9.36, -3.38, -156.54, -9.00, -3.45, -159.51, -8.58, -3.52, -162.48, -8.10, -3.59, -165.43, -7.54, -3.66, -168.38, -6.91, -3.72, -171.31, -6.21, -3.79, -174.22, -5.44, -3.85, -177.11, -4.58, -3.92, -179.98, -3.64, -3.99, -182.83, -2.63, -4.07, -185.65, -1.52, -4.15, -188.43, -0.34, -4.23, -191.18, 0.93, -4.32, -193.89, 2.29, -4.41, -196.56, 3.74, -4.50, -199.19, 5.27, -4.60, -201.76, 6.89, -4.70, -204.28, 8.58, -4.81, -206.75, 10.36, -4.92, -209.16, 12.22, -5.03, -211.52, 14.15, -5.14, -213.81, 16.14, -5.25, -216.04, 18.20, -5.36, -218.22, 20.32, -5.48, -220.33, 22.50, -5.59, -222.39, 24.72, -5.70, -224.40, 26.99, -5.81, -226.35, 29.30, -5.92, -228.26, 31.65, -6.02, -230.12, 34.03, -6.12, -231.94, 36.44, -6.22, -233.72, 38.87, -6.32, -235.47, 41.32, -6.41, -237.19, 43.79, -6.49, -238.89, 46.28, -6.58, -240.56, 48.78, -6.66, -242.22, 51.28, -6.78, -243.86, 53.79, -6.94, -245.50, 56.30, -7.11, -247.13, 58.80, -7.22, -248.78, 61.30, -7.27, -250.43, 63.78, -7.27, -252.11, 66.25, -7.27, -253.81, 68.69, -7.27, -255.55, 71.09, -7.27, -257.34, 73.45, -7.27, -259.18, 75.76, -7.27, -261.09, 78.01, -7.27, -263.07]},
	{"id": "B", "s0": 334.0, "x0": 4.0, "s1": 623.0, "x1": 1.83, "len": 213, "pts": [97.74, -7.27, -276.73, 99.58, -7.27, -279.09, 101.43, -7.25, -281.45, 103.31, -7.20, -283.78, 105.25, -7.10, -286.07, 107.26, -6.97, -288.29, 109.33, -6.79, -290.46, 111.45, -6.59, -292.57, 113.63, -6.39, -294.63, 115.84, -6.21, -296.65, 118.08, -6.09, -298.64, 120.34, -6.09, -300.60, 122.62, -6.18, -302.55, 124.89, -6.23, -304.50, 127.16, -6.17, -306.46, 129.42, -6.01, -308.43, 131.66, -5.84, -310.42, 133.86, -5.66, -312.45, 136.03, -5.47, -314.52, 138.15, -5.27, -316.63, 140.21, -5.06, -318.81, 142.19, -4.83, -321.06, 144.08, -4.58, -323.38, 145.86, -4.32, -325.79, 147.52, -4.04, -328.29, 149.01, -3.74, -330.88, 150.32, -3.41, -333.58, 151.41, -3.05, -336.37, 152.23, -2.66, -339.25, 152.77, -2.22, -342.19, 152.96, -1.75, -345.18, 152.79, -1.23, -348.17, 152.22, -0.68, -351.11, 151.26, -0.08, -353.94, 149.91, 0.54, -356.62, 148.22, 1.17, -359.09, 146.22, 1.82, -361.32, 143.97, 2.46, -363.29, 141.51, 3.10, -365.00, 138.89, 3.72, -366.46, 136.15, 4.32, -367.67, 133.33, 4.90, -368.67, 130.44, 5.46, -369.45, 127.50, 6.00, -370.05, 124.54, 6.52, -370.48, 121.56, 7.01, -370.76, 118.56, 7.48, -370.91, 115.57, 7.93, -370.94, 112.57, 8.36, -370.87, 109.58, 8.77, -370.70, 106.59, 9.16, -370.46, 103.61, 9.53, -370.15, 100.64, 9.88, -369.78, 97.67, 10.21, -369.37, 94.71, 10.51, -368.92, 91.75, 10.80, -368.45, 88.80, 11.05, -367.96, 85.84, 11.28, -367.47, 82.88, 11.49, -366.99, 79.92, 11.65, -366.52, 76.96, 11.81, -366.08, 73.99, 12.10, -365.70, 71.01, 12.55, -365.37, 68.02, 13.03, -365.13, 65.03, 13.30, -365.00, 62.04, 13.23, -365.01, 59.05, 12.90, -365.19, 56.08, 12.43, -365.59, 53.16, 11.90, -366.25, 50.33, 11.37, -367.23, 47.65, 10.96, -368.56, 45.17, 10.68, -370.25]},
	{"id": "C", "s0": 866.0, "x0": 4.0, "s1": 985.0, "x1": 2.00, "len": 132, "pts": [88.44, 7.14, -441.68, 90.91, 7.14, -439.96, 93.38, 7.13, -438.23, 95.81, 7.13, -436.45, 98.16, 7.11, -434.57, 100.42, 7.07, -432.58, 102.60, 7.00, -430.50, 104.70, 6.89, -428.35, 106.76, 6.76, -426.15, 108.79, 6.63, -423.93, 110.83, 6.53, -421.71, 112.91, 6.47, -419.53, 115.05, 6.44, -417.41, 117.28, 6.44, -415.40, 119.64, 6.42, -413.53, 122.14, 6.36, -411.86, 124.80, 6.26, -410.45, 127.61, 6.14, -409.36, 130.53, 6.01, -408.63, 133.52, 5.86, -408.31, 136.52, 5.70, -408.37, 139.50, 5.54, -408.79, 142.42, 5.38, -409.53, 145.27, 5.21, -410.52, 148.03, 5.04, -411.72, 150.71, 4.88, -413.09, 153.32, 4.71, -414.59, 155.86, 4.54, -416.19, 158.36, 4.38, -417.88, 160.82, 4.22, -419.62, 163.24, 4.08, -421.40, 165.66, 3.94, -423.20, 168.07, 3.80, -425.00, 170.49, 3.66, -426.79, 172.95, 3.53, -428.53, 175.45, 3.37, -430.20, 178.03, 3.20, -431.76, 180.70, 3.02, -433.14, 183.49, 2.84, -434.27, 186.41, 2.67, -435.01, 189.41, 2.51, -435.19, 192.37, 2.36, -434.72, 195.16, 2.21, -433.60, 197.73, 2.08, -432.03, 200.13, 1.96, -430.22]},
	{"id": "D", "s0": 996.0, "x0": 4.0, "s1": 1222.0, "x1": 2.57, "len": 194, "pts": [206.79, 1.18, -422.48, 209.16, 0.82, -420.63, 211.53, 0.48, -418.78, 213.86, 0.12, -416.90, 216.16, -0.24, -414.96, 218.40, -0.57, -412.96, 220.60, -0.89, -410.91, 222.76, -1.19, -408.83, 224.91, -1.47, -406.73, 227.05, -1.72, -404.63, 229.21, -1.93, -402.54, 231.39, -2.03, -400.48, 233.62, -2.01, -398.46, 235.91, -1.96, -396.51, 238.25, -2.05, -394.64, 240.67, -2.32, -392.86, 243.17, -2.68, -391.18, 245.74, -3.05, -389.63, 248.38, -3.41, -388.20, 251.09, -3.77, -386.90, 253.86, -4.12, -385.75, 256.68, -4.47, -384.73, 259.55, -4.82, -383.84, 262.46, -5.17, -383.09, 265.40, -5.52, -382.46, 268.36, -5.86, -381.96, 271.33, -6.21, -381.57, 274.32, -6.55, -381.29, 277.32, -6.89, -381.11, 280.32, -7.23, -381.02, 283.33, -7.57, -381.01, 286.33, -7.91, -381.09, 289.33, -8.25, -381.25, 292.32, -8.58, -381.48, 295.31, -8.92, -381.78, 298.29, -9.26, -382.16, 301.26, -9.60, -382.60, 304.22, -9.94, -383.10, 307.17, -10.29, -383.68, 310.10, -10.64, -384.32, 313.02, -11.00, -385.03, 315.92, -11.37, -385.82, 318.80, -11.76, -386.67, 321.66, -12.16, -387.59, 324.49, -12.58, -388.59, 327.30, -13.02, -389.65, 330.08, -13.48, -390.79, 332.83, -13.96, -391.99, 335.56, -14.46, -393.26, 338.25, -14.98, -394.58, 340.92, -15.51, -395.95, 343.57, -16.05, -397.37, 346.21, -16.59, -398.81, 348.83, -17.18, -400.27, 351.45, -18.01, -401.74, 354.07, -19.06, -403.20, 356.71, -20.08, -404.64, 359.38, -20.69, -406.02, 362.07, -20.90, -407.35, 364.81, -20.92, -408.59, 367.59, -20.92, -409.72, 370.42, -20.92, -410.71, 373.31, -20.92, -411.55, 376.24, -20.92, -412.22, 379.20, -20.92, -412.69, 381.19, -20.92, -412.90]},
]
static var gold := -1                  # الطريق الذهبي لهذا السباق (مسرّعات وعملات إضافية)، يتغير كل مرة
var branches: Array = []
## كل قرار طريق {s0, sg: جهته, k: رقم الطريق البديل أو -1 للممشى العلوي, hx, late: آخر s رئيسي للتبديل المتأخر, late_l: مثله على البديل}
var choices: Array = []
const PICK_LEAD := 46.0
var joins: Array = []                  # نطاقات التحام الطرق {a, b, sd, o0, o1}: لا سياج ولا حافة على ذلك الجانب
const EDGE := 6.6                      # ما بعد هذه المسافة الجانبية لا يتبع ميل المنعطف
var curv_a := PackedFloat32Array()     # انحناء الخط المركزي عند كل متر (+ يمين)
var bank := PackedFloat32Array()       # ميل السطح في المنعطف (راديان، + = اليمين أخفض)
const KICK_LEN := 5.0
const KICK_H := 1.5
const KICK_W := 1.9
var kickers: Array = []                # منحدرات قفز على مسار واحد {s, x, v}
var gates: Array = []                  # بوابات التعرج {s, x}: المرور بين العلمين دفعة وسلسلة
var rails_ice: Array = []              # سكك الانزلاق {s0, s1, x}
const RAIL_H := 0.95
var floods: Array = []                 # مدّ الحمم {s0, s1, ph}
var rides: Array = []                  # مقاطع التزلج [s0, s1]
var wings: Array = []                  # مقاطع الطيران [s0, s1]
var curls: Array = []                  # مقاطع الأنبوب [s0, s1, نصف القطر]
var rings: Array = []                  # حلقات الطيران {s, x, y, lv}
var hops: Array = []                   # وديان الفطر {s0, s1, rows: [{s, xs, amp}]}
var swings: Array = []                 # كروم التأرجح [s0, s1]
var boats: Array = []                  # مقاطع القوارب [s0, s1]
var flows: Array = []                  # تيارات سريعة {s0, s1, x}
var trails: Array = []                 # دروب اليراعات [s0, s1, طور]
var now := 0.0                         # زمن السباق (للجسور الضوئية)
var launches: Array = []               # منصات إطلاق {s, v, g1}: كل من يعبرها يطير فوق فجوة كبيرة


## نسخة لمنافس: كل شيء مشترك عدا ما تتغير حالته (العوائق والمسرّعات). كان كل منافس يعيد حساب المسار كله أثناء التحميل.
static var _blank := false


static func copy_of(src: TrackData) -> TrackData:
	_blank = true
	var d := TrackData.new()
	_blank = false
	for q in src.get_property_list():
		if int(q.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			d.set(q.name, src.get(q.name))
	d.obstacles = src.obstacles.map(func(o): return (o as Dictionary).duplicate())
	d.pads = src.pads.map(func(o): return (o as Dictionary).duplicate())
	d._ob_bin = {}
	d._ob_far = {}
	d._pad_bin = {}
	d._ob_n = -1
	d._pad_n = -1
	return d


func _init() -> void:
	if _blank:
		return
	LENGTH = VolcTrack.L * VolcTrack.LAPS + 56.0 if layout == 6 else 1660.0 if layout == 7 else 1660.0 if layout == 9 else 1680.0 if layout == 8 else 1500.0 if layout == 4 else 1570.0 if layout == 5 else 1060.0
	FINISH_S = VolcTrack.L * VolcTrack.LAPS + 26.0 if layout == 6 else 1590.0 if layout == 7 else 1570.0 if layout == 9 else 1570.0 if layout == 8 else 1430.0 if layout == 4 else 1500.0 if layout == 5 else 1000.0
	if short_end > 0.0:
		FINISH_S = short_end
	_build_centerline()
	_layout()
	if start_s > 0.0:      # لا عائق ولا صندوق على خط الانطلاق
		obstacles = obstacles.filter(func(o): return float(o.get("s1", o.get("s", 0.0))) < start_s - 6.0 or float(o.get("s0", o.get("s", 0.0))) > start_s + 24.0)
		boxes = boxes.filter(func(b): return absf(float(b.s) - start_s - 6.0) > 14.0)
	if is_kit():
		if has_heights:
			_build_height_table()
		_drop_shared()
		_align_boxes()
		_align_features()


## عائق على طريق يقع فعليًا داخل مجال طريق ملاصق له: من يركض هناك كان يمر عبره. يُحذف.
func _drop_shared() -> void:
	if joins.is_empty():
		return
	obstacles = obstacles.filter(func(o):
		if not o.has("x0") and not o.has("x") and not o.has("cx"):
			return true
		var so := float(o.get("s", o.s0))
		if minf(side_room(so, -1.0), side_room(so, 1.0)) > 4.5:
			return true
		var a := float(o.get("x0", float(o.get("x", o.get("cx", 0.0))) - 0.6))
		var b := float(o.get("x1", float(o.get("x", o.get("cx", 0.0))) + 0.6))
		for i in range(5):
			var x := lerpf(a, b, i / 4.0)
			var p := center(so) + lateral(so, x) + Vector3(0, deck_h(so, x), 0)
			if absf(other_deck(p, so, -0.1) - p.y) < 1.6:
				return false
		return true)


## الصناديق في وسط المسارات تمامًا: كانت أربعة بين المسارات فيمر اللاعب بينها دون أن يلتقطها.
## ولا صندوق فوق حفرة أو داخل عائق.
func _align_boxes() -> void:
	var rows := {}
	for b in boxes:
		var k := "%.1f" % float(b.s)
		if not rows.has(k):
			rows[k] = []
		rows[k].append(b)
	boxes = []
	for k in rows:
		var b0: Dictionary = rows[k][0]
		var s := float(b0.s)
		var br := s >= BR
		var lx: Array = [-2.6, 0.0, 2.6] if br else [-4.3, 0.0, 4.3] if b0.has("y") else [-4.0, 0.0, 4.0]
		if layout == 7 and not br:      # في الأنبوب المسارات أوسع
			lx = lx.map(func(x): return x * lerpf(1.0, 1.55, clampf(curl(s) * CityTrack.TUBE_R, 0.0, 1.0)))
		if not b0.has("y"):
			for off in [0.0, 3.0, -3.0, 6.0, -6.0, 9.0, -9.0, 12.0, -12.0]:
				if lx.all(func(x): return _box_free(s + off, x)):
					s += off
					break
		for x in lx:
			if b0.has("y"):
				boxes.append({"s": s, "x": x, "y": b0.y})
			elif _box_free(s, x):
				boxes.append({"s": s, "x": x})


## البوابات والحلقات والتيارات في وسط أقرب مسار، فلا ينحرف المتسابق عن مساره كي يلحق بها.
func _align_features() -> void:
	for list in [gates, rings, flows]:
		for g in list:
			var br := float(g.get("s", g.get("s0", 0.0))) >= BR
			var x := float(g.x)
			var e := 2.6 if br else (4.3 if list == rings else 4.0)
			g.x = 0.0 if absf(x) < 1.3 else signf(x) * e


func _box_free(s: float, x: float) -> bool:
	if s < 14.0 or (s >= BR and fposmod(s, BR) < 4.0) or (s < BR and s > FINISH_S - 12.0):
		return false
	for q in [-1.6, 0.0, 1.6]:
		if not solid_at(s + q, x):
			return false
	for o in obs_near(s):
		if o.type in ["crate", "log", "vine", "whirl", "spikes", "door", "tram"] and s > float(o.s0) - 2.2 and s < float(o.s1) + 2.2 and x > float(o.x0) - 0.6 and x < float(o.x1) + 0.6:
			return false
	return true


# ------------------------------------------------------------------ الخط المركزي
static func _keys_value(keys: Array, s: float) -> float:
	if s <= keys[0][0]:
		return keys[0][1]
	for i in range(keys.size() - 1):
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if s <= b[0]:
			var t: float = (s - a[0]) / maxf(b[0] - a[0], 0.0001)
			return lerpf(a[1], b[1], smoothstep(0.0, 1.0, t))
	return keys[keys.size() - 1][1]


## يبني مفاتيح الانحناء من قائمة منعطفات [بداية s، طول، زاوية بالدرجات (+ يمين)] بدخول/خروج ناعمين.
static func _bends_to_keys(bends: Array) -> Array:
	var keys := [[0.0, 0.0]]
	for b in bends:
		var s0: float = b[0]
		var l: float = b[1]
		var k := deg_to_rad(float(b[2])) / maxf(l - 25.0, 1.0)
		keys.append([s0, 0.0])
		keys.append([s0 + 25.0, k])
		keys.append([s0 + l - 25.0, k])
		keys.append([s0 + l, 0.0])
	keys.append([LENGTH + 20.0, 0.0])
	return keys


static func _bends_ease(bends: Array) -> Array:
	var keys := [[0.0, 0.0]]
	for b in bends:
		var s0 := float(b[0])
		var l := float(b[1])
		var e := float(b[3])
		var k := deg_to_rad(float(b[2])) / (l - e)
		keys.append_array([[s0, 0.0], [s0 + e, k], [s0 + l - e, k], [s0 + l, 0.0]])
	keys.append([LENGTH + 40.0, 0.0])
	return keys


## الحلقة: نقاط جاهزة تتكرر كل لفة.
func _build_loop() -> void:
	var n := VolcPath.L
	count = int(LENGTH) + 41
	pos.resize(count)
	fwd.resize(count)
	curv_a.resize(count)
	bank.resize(count)
	var p := PackedVector3Array()
	for i in range(n):
		p.append(Vector3(VolcPath.LOOP[i * 3], VolcPath.LOOP[i * 3 + 1], VolcPath.LOOP[i * 3 + 2]))
	var f := PackedVector3Array()
	var k := PackedFloat32Array()
	for i in range(n):
		f.append((p[(i + 1) % n] - p[(i + n - 1) % n]).normalized())
	for i in range(n):
		var a0 := f[(i + n - 3) % n]
		var a1 := f[(i + 3) % n]
		k.append(Vector2(a0.x, a0.z).angle_to(Vector2(a1.x, a1.z)) / 6.0)
	for i in range(count):
		pos[i] = p[i % n]
		fwd[i] = f[i % n]
		curv_a[i] = k[i % n]
		var u := float(i % n)
		var b := clampf(k[i % n] * 7.0, -0.26, 0.26)
		# ميل أخف عند المفارق
		for q in [[108.0, 132.0], [206.0, 224.0], [282.0, 304.0], [416.0, 446.0], [584.0, 608.0]]:
			b *= 1.0 - 0.85 * smoothstep(q[0] - 12.0, q[0] + 4.0, u) * smoothstep(q[1] + 12.0, q[1] - 4.0, u)
		bank[i] = b


## قطع جاهزة (نقطة كل متر) بلا وصل بينها.
var warps: Array = []                  # مواضع s التي ينتقل عندها المتسابق
var _cut := {}                         # آخر نقطة في كل قطعة: لا يُقطع بينها وبين التالية خط


func _build_pieces(pieces: Array) -> void:
	for pc in pieces:
		var q: Array = pc.pts
		var n: int = pc.len
		var o := pos.size()
		if o > 0:
			warps.append(float(pc.s0))
			_cut[o - 1] = true
		var last: bool = int(pc.s0) + n >= int(LENGTH)
		var pp := PackedVector3Array()
		for i in range(n + 1):
			pp.append(Vector3(q[i * 3], q[i * 3 + 1], q[i * 3 + 2]))
		var ex := 41 if last else 0      # امتداد بعد النهاية
		for i in range(n + ex):
			pos.append(pp[i] if i <= n else pp[n] + (pp[n] - pp[n - 1]) * float(i - n))
			var a := pp[clampi(i - 1, 0, n)]
			var b := pp[clampi(i + 1, 0, n)]
			fwd.append((b - a).normalized())
			var u := pp[clampi(i - 2, 1, n) - 0] - pp[clampi(i - 3, 0, n - 1)]
			var v := pp[clampi(i + 4, 1, n)] - pp[clampi(i + 3, 0, n - 1)]
			var k := Vector2(u.x, u.z).angle_to(Vector2(v.x, v.z)) / 6.0
			curv_a.append(k)
			bank.append(clampf(k * 7.5, -0.26, 0.26) * smoothstep(0.0, 14.0, float(i)) * smoothstep(float(n), float(n) - 14.0, float(i)))
	count = pos.size()


func _build_centerline() -> void:
	if layout == 8:
		_build_pieces(DesertPath.PIECES)
		return
	if layout == 6:
		_build_loop()
		return
	var curv := [[0, 0.0], [130, 0.0], [175, 0.0030], [240, 0.0030], [285, -0.0040], [370, -0.0040], [415, 0.0], [530, 0.0],
		[575, 0.0030], [640, 0.0030], [685, -0.0028], [760, -0.0028], [800, 0.0], [LENGTH + 20, 0.0]]
	var slope := [[0, 0.0], [210, 0.0], [250, 0.05], [290, 0.05], [330, -0.03], [370, 0.0], [560, 0.0], [600, 0.045],
		[650, 0.045], [700, -0.04], [740, 0.0], [LENGTH + 20, 0.0]]
	if layout == 1:
		# أنصاف أقطار ≈ 60 إلى 70 م (الحافة الداخلية ≥ 54 م): آمنة لعرض 12 م وللكاميرا. مستقيم أخير ≥ 90 م قبل خط النهاية.
		curv = _bends_to_keys([[130.0, 110.0, 75.0], [270.0, 140.0, -100.0], [450.0, 170.0, 120.0], [680.0, 100.0, -70.0], [800.0, 90.0, 55.0]])
		slope = [[0, 0.0], [150, 0.0], [190, 0.05], [250, 0.05], [300, -0.045], [345, 0.0], [470, 0.0], [510, 0.04],
			[570, 0.04], [620, -0.05], [665, 0.0], [820, 0.0], [850, 0.03], [890, 0.03], [930, -0.035], [960, 0.0], [LENGTH + 20, 0.0]]
	if layout == 2:
		# منعطفات لطيفة؛ الصعود والهبوط الرئيسيان على الخط المركزي نفسه، وفروق التفرع على الأعمدة
		curv = _bends_to_keys([[130.0, 110.0, 35.0], [470.0, 150.0, -50.0], [700.0, 120.0, 45.0]])
		slope = [[0, 0.0], [110, 0.0], [135, 0.06], [245, 0.06], [270, 0.0], [440, 0.0], [470, -0.045], [540, -0.045], [560, 0.0],
			[574, 0.0], [584, 0.15], [592, 0.15], [598, -0.02], [680, -0.02], [700, 0.0], [LENGTH + 20, 0.0]]
	if layout == 3:
		# حلبة الشلالات: تفرع A مستقيم، منعطف لطيف، قفزة 1، جسر، لولب صاعد، منعطف حاد، جسر، قفزة 2، نهاية مستقيمة
		curv = _bends_to_keys([[35.0, 85.0, 20.0], [285.0, 110.0, -45.0], [570.0, 160.0, 140.0], [745.0, 95.0, -75.0], [940.0, 95.0, -30.0]])
		slope = [[0, 0.0], [30, 0.0], [50, 0.03], [70, 0.03], [75, 0.0], [80, -0.03], [100, -0.03], [110, 0.0], [300, 0.0], [315, 0.035], [335, 0.035], [345, 0.0], [350, -0.035], [375, -0.035], [390, 0.0], [398, 0.0], [408, 0.15], [416, 0.15], [422, -0.02], [570, -0.02], [580, 0.0], [585, 0.05], [650, 0.05],
			[690, -0.04], [730, 0.0], [770, 0.0], [785, 0.03], [800, 0.03], [808, 0.0], [812, -0.03], [835, -0.03], [848, 0.0], [893, 0.0], [903, 0.15], [913, 0.15], [919, -0.02], [960, -0.02], [975, 0.0], [LENGTH + 20, 0.0]]
	if layout == 4:
		# وادي الشلالات (النسخة المجسمة): غابة، جسر منحنٍ، طريق الجرف، كهف، منحدر مائي ملتف، نهر، أطلال، قفزة كبرى
		# غابة بمنعطفين مائلين، جسر الشلالات، لولب صاعد حول الشجرة العملاقة (يمر فوق نفسه)، قفزات بين قمم الأشجار،
		# طريق الجرف بمنعطف كامل، كهف متعرج، منحدر مائي، نهر، أطلال، القفزة الكبرى. [بداية، طول، زاوية، طول الدخول الناعم]
		curv = _bends_ease([[50, 80, 72, 24], [135, 75, -92, 24], [222, 96, 58, 28], [338, 228, -452, 20], [600, 70, 38, 24], [716, 110, 168, 24], [838, 40, -34, 15], [884, 50, -52, 20], [938, 50, 62, 20], [1002, 66, -112, 20], [1070, 72, 126, 20], [1150, 60, -48, 20], [1238, 72, 74, 24], [1322, 50, -28, 20]])
		slope = [[0, 0], [50, 0], [70, -0.05], [190, -0.05], [205, 0], [336, 0], [356, 0.095], [556, 0.095], [572, 0], [610, 0], [625, -0.05], [690, -0.05], [706, 0], [716, 0], [735, 0.05], [800, 0.05], [820, 0], [872, 0], [890, -0.05], [985, -0.05], [1000, -0.12], [1150, -0.12], [1168, 0], [1236, 0], [1250, 0.05], [1300, 0.05], [1312, 0], [1520, 0]]
	if layout == 5:
		# قمة الثلج: نزول متواصل ~100 م. قناة جليدية بمنعطفي دبوس، شلال متجمد، بحيرة، جسر حجري، غابة، منحدر الانهيار، كهف جليدي، قرية
		curv = _bends_ease([[40, 56, -42, 20], [98, 52, 38, 18], [160, 78, 150, 18], [242, 88, -172, 18], [404, 130, 28, 40], [592, 130, -100, 26], [770, 44, 48, 16], [818, 46, -56, 16], [892, 60, 62, 20], [960, 70, -88, 22], [1038, 60, 74, 20], [1104, 44, -36, 16], [1200, 74, -138, 18], [1280, 82, 152, 18], [1394, 56, -34, 20]])
		slope = [[0, -0.02], [40, -0.05], [140, -0.05], [156, -0.13], [330, -0.13], [342, -0.02], [380, 0], [560, 0], [590, -0.02], [730, -0.02], [760, -0.06], [870, -0.06], [890, -0.105], [1150, -0.105], [1165, -0.02], [1190, -0.05], [1204, -0.13], [1366, -0.13], [1382, -0.03], [1610, -0.02]]
	if layout == 7:
		# المدينة: شبكة شوارع بزوايا قائمة، وتموجات واسعة حيث الطيران والأنبوب
		curv = _bends_ease([[120, 50, 90, 14], [292, 50, -90, 14], [472, 72, 60, 22], [556, 84, -72, 22], [762, 50, 90, 14], [842, 92, -104, 26], [936, 84, 84, 26], [1056, 50, 90, 14], [1206, 112, -92, 30], [1400, 50, -90, 14]])
		slope = [[0, 0], [118, 0], [130, 0.03], [165, 0.03], [178, 0], [345, 0], [360, 0.13], [430, 0.13], [442, 0], [470, 0], [486, -0.06], [620, -0.06], [640, 0], [826, 0], [842, 0.03], [930, 0.03], [950, -0.03], [1010, -0.03], [1024, 0], [1110, 0], [1126, 0.12], [1176, 0.12], [1188, 0], [1210, -0.06], [1330, -0.06], [1350, 0], [1700, 0]]
	if layout == 9:
		# الغابة: وادي فطر، جسور ملتوية، نهر، صعود ملتف حول الشجرة العظيمة، كروم، نفق جذور، وادٍ ثانٍ، منحدر مائي
		curv = _bends_ease([[40, 64, 52, 22], [112, 60, -58, 22], [190, 96, 30, 34], [304, 74, -88, 24], [386, 60, 64, 22], [462, 96, 96, 34], [566, 90, -104, 32], [676, 150, 190, 26], [850, 96, -26, 40], [968, 60, -70, 20], [1036, 56, 62, 20], [1112, 92, -34, 36], [1214, 56, -60, 20], [1278, 84, 96, 30], [1370, 72, -84, 28], [1462, 50, 40, 20]])
		slope = [[0, 0], [40, 0], [60, 0.04], [130, 0.04], [150, 0], [300, 0], [320, -0.04], [430, -0.04], [446, 0], [560, -0.012], [650, 0], [668, 0.05], [690, 0.085], [812, 0.085], [828, 0], [952, 0], [970, -0.05], [1080, -0.05], [1096, 0], [1206, 0], [1222, -0.045], [1260, -0.045], [1274, 0], [1440, -0.01], [1460, 0.03], [1500, 0], [1700, 0]]
	count = int((LENGTH + 40.0) / STEP) + 1
	curv_a.resize(count)
	bank.resize(count)
	pos.resize(count)
	fwd.resize(count)
	var heading := 0.0
	var p := Vector3.ZERO
	for i in range(count):
		var s := float(i) * STEP
		pos[i] = p
		var sl := _keys_value(slope, s)
		var d := Vector3(sin(heading), sl, -cos(heading))
		fwd[i] = d.normalized()
		curv_a[i] = _keys_value(curv, s)
		bank[i] = clampf(curv_a[i] * 9.0, -0.30, 0.30) if layout == 4 else clampf(curv_a[i] * 10.0, -0.38, 0.38) if layout == 5 else clampf(curv_a[i] * 6.0, -0.22, 0.22) if layout == 7 else clampf(curv_a[i] * 7.5, -0.26, 0.26) if layout == 9 else 0.0
		if layout == 7:
			for q in [[64.0, 104.0], [350.0, 384.0], [398.0, 700.0], [820.0, 1030.0], [1122.0, 1392.0]]:      # المفارق والأنبوب والطيران
				bank[i] *= 1.0 - 0.92 * smoothstep(q[0] - 14.0, q[0] + 4.0, s) * smoothstep(q[1] + 14.0, q[1] - 4.0, s)
		if layout == 9:      # المفارق والوديان والماء والكروم: بلا ميل
			for q in [[146.0, 340.0], [436.0, 672.0], [806.0, 984.0], [1078.0, 1246.0], [1284.0, 1440.0]]:
				bank[i] *= 1.0 - 0.92 * smoothstep(q[0] - 14.0, q[0] + 4.0, s) * smoothstep(q[1] + 14.0, q[1] - 4.0, s)
		if layout == 5:      # حيث تلتقي الطرق: ميل أخف كي لا تنشأ حافة بين السطحين
			for q in [[588.0, 628.0], [768.0, 808.0], [958.0, 1004.0], [1048.0, 1110.0]]:
				bank[i] *= 1.0 - 0.80 * smoothstep(q[0] - 14.0, q[0] + 4.0, s) * smoothstep(q[1] + 14.0, q[1] - 4.0, s)
		heading += curv_a[i] * STEP
		p += Vector3(sin(heading), 0.0, -cos(heading)) * STEP
		p.y += sl * STEP


static func br_of(s: float) -> int:
	return -1 if s < BR else int(s / BR) - 1


static func br_s(k: int, l: float) -> float:
	return BR * (k + 1) + l


func half_w(s: float) -> float:
	return HALF_W if s < BR else BR_HALF


## التقدم المكافئ على الطريق الرئيسي.
func prog(s: float) -> float:
	if s < BR:
		return s
	var b: Dictionary = branches[br_of(s)]
	return lerpf(b.s0, b.s1, clampf(fposmod(s, BR) / float(b.len), 0.0, 1.0))


## البعد بين موضعين بالمتر. لكل طريق بديل عدّاده الخاص (10000 وما فوق)، فطرح عدّادين من طريقين مختلفين لا معنى له:
## كان المنافس الذي يدخل طريقًا آخر بجانب اللاعب يُحسب على بعد عشرة كيلومترات فيختفي.
func apart(a: float, b: float) -> float:
	if br_of(a) == br_of(b):
		return absf(a - b)
	if absf(prog(a) - prog(b)) > 140.0:
		return 9999.0
	return world(a, 0.0, base_h(a, 0.0)).distance_to(world(b, 0.0, base_h(b, 0.0)))


## حدود الحركة الجانبية (الطريق البديل أضيق، ويضيق قبل الالتحام كي يدخل المتسابق الطريق الرئيسي بلا قفزة).
func rails(s: float) -> Vector2:
	if s < BR:
		var hw := HALF_W - 0.62      # كتف المتسابق لا يخترق السياج
		if layout == 9 and s > 278.0 and s < 289.0:      # منحدر الطريق المعلق يرتفع من الحافة اليسرى هنا
			return Vector2(-1.2, hw)
		if layout == 7:
			hw = lerpf(hw, CityTrack.TUBE_W, curl(s) * CityTrack.TUBE_R)
			hw = lerpf(hw, CityTrack.WING_W - 0.2, wing_k(s))
		return Vector2(-hw, hw)
	var b: Dictionary = branches[br_of(s)]
	var q := smoothstep(float(b.len) - 22.0, float(b.len) - 4.0, fposmod(s, BR))
	return Vector2(lerpf(-BR_RAIL, maxf(-BR_RAIL, -5.38 - b.x1), q), lerpf(BR_RAIL, minf(BR_RAIL, 5.38 - b.x1), q))


## عند أطراف الطريق البديل يعلو سطح الرئيسي سطحه قليلًا: يصعد المتسابق فوق ما يراه بدل أن تغوص قدماه فيه (للعرض فقط).
func lift(s: float, x: float) -> float:
	if _br_lift.is_empty():
		_make_lift()
	var t: Array = _br_lift[br_of(s)]
	var f := clampf(fposmod(s, BR), 0.0, t.size() - 1.001)
	var i := int(f)
	if t[i] == null and t[i + 1] == null:
		return 0.0
	var g := clampf((x + 4.2) / 1.2, 0.0, 6.999)
	var j := int(g)
	var a := 0.0 if t[i] == null else lerpf(t[i][j], t[i][j + 1], g - j)
	var c := 0.0 if t[i + 1] == null else lerpf(t[i + 1][j], t[i + 1][j + 1], g - j)
	return lerpf(a, c, f - i)


func _make_lift() -> void:
	for j in range(branches.size()):
		var a: Array = []
		for i in range(int(branches[j].len) + 2):
			var bs := br_s(j, minf(i, float(branches[j].len) - 0.1))
			var row = null
			if minf(side_room(bs, -1.0), side_room(bs, 1.0)) < 0.6:
				var q := PackedFloat32Array()
				for m in range(8):
					var x := -4.2 + 1.2 * m
					var p := center(bs) + lateral(bs, x) + Vector3(0, deck_h(bs, x), 0)
					var up := other_deck(p, bs, 0.1) - p.y
					q.append(up if up > 0.0 and up < 1.5 else 0.0)
				row = q
			a.append(row)
		_br_lift.append(a)


const BR_RAIL := 3.80
var _br_pts: Array = []
var _br_lift: Array = []


## سطح أي طريق آخر يمر بهذه النقطة (INF = لا شيء). own = موضع الطريق الذي نبني بجانبه. للأرض والأسوار: لا تعلو طريقًا مجاورًا.
func other_deck(p: Vector3, own: float, pad := 0.8) -> float:
	on_branch(Vector3.INF)
	var best := INF
	for k in range(branches.size()):
		if own >= BR and br_of(own) == k:
			continue
		var pts: PackedVector3Array = _br_pts[k]
		var bi := -1
		var bd := 30.0
		for i in range(pts.size()):
			var q := pts[i]
			var dd := (q.x - p.x) * (q.x - p.x) + (q.z - p.z) * (q.z - p.z)
			if dd < bd:
				bd = dd
				bi = i
		if bi >= 0:
			var bs := br_s(k, float(bi))
			var lat := (p - pts[bi]).dot(right_flat(bs))
			if absf(lat) < BR_HALF + pad and solid_at(bs, clampf(lat, -3.9, 3.9)):
				best = minf(best, pts[bi].y + lateral(bs, lat).y + deck_h(bs, clampf(lat, -3.9, 3.9)))
	if own >= BR:
		var m := _main_near(own)
		if m < 0.0:      # بعيد عن المفترقات: بحث عام
			var bd := 400.0
			var q := 0.0
			while q < FINISH_S:
				var c := center(q)
				var dd := (c.x - p.x) * (c.x - p.x) + (c.z - p.z) * (c.z - p.z)
				if dd < bd and absf(c.y - p.y) < 3.0:
					bd = dd
					m = q
				q += 8.0
		if m >= 0.0:
			var bq := m
			var b2 := 1e9
			for i in range(-8, 9):
				var c := center(m + i)
				var d2 := (c.x - p.x) * (c.x - p.x) + (c.z - p.z) * (c.z - p.z)
				if d2 < b2:
					b2 = d2
					bq = m + i
			var l2 := (p - center(bq)).dot(right_flat(bq))
			if absf(l2) < HALF_W + pad and b2 < 60.0 and solid_at(bq, clampf(l2, -5.9, 5.9)):
				best = minf(best, center(bq).y + lateral(bq, l2).y + deck_h(bq, clampf(l2, -5.9, 5.9)))
	return best


## هل تقع نقطة من العالم داخل مجال الجري على طريق بديل (بهامش pad وارتفاع up)؟ لفتح ممر في جدار أو إزاحة ديكور.
func on_branch(p: Vector3, pad := 0.6, up := 5.0) -> bool:
	if branches.is_empty():
		return false
	if _br_pts.is_empty():
		for k in range(branches.size()):
			var pts := PackedVector3Array()
			var l := 0.0
			while l <= float(branches[k].len):
				pts.append(center(br_s(k, l)))
				l += 1.0
			_br_pts.append(pts)
	for pts in _br_pts:
		for c in pts:
			var d := p - c as Vector3
			if absf(d.x) < BR_HALF + pad and absf(d.z) < BR_HALF + pad and d.y > -0.6 and d.y < up and d.x * d.x + d.z * d.z < (BR_HALF + pad) * (BR_HALF + pad):
				return true
	return false


## المفترق القادم خلال lead متر على الطريق الرئيسي (أو -1).
func junction_ahead(s: float, lead: float) -> int:
	for k in range(branches.size()):
		if s < float(branches[k].s0) and s >= float(branches[k].s0) - lead:
			return k
	return -1


func _build_branches() -> void:
	var paths: Array = ForestPath.PATHS if layout == 9 else DesertPath.PATHS if layout == 8 else CityPath.PATHS if layout == 7 else VolcPath.PATHS if layout == 6 else SnowPath.PATHS if layout == 5 else BR_PATH
	for k in range(paths.size()):
		var src: Dictionary = paths[k]
		var j0: int = src.get("j0", 66)
		var j1: int = src.get("j1", 66)
		var n := int(src.len)
		var b := {"id": src.id, "s0": src.s0, "x0": src.x0, "s1": src.s1, "x1": src.x1, "len": n, "base": pos.size(), "common": [[0.0, 0.0]], "mul": 1.0, "warp": src.get("warp", false)}
		var q: Array = src.pts
		var np := q.size() / 3
		for i in range(n + 2):
			var f := minf(float(i) / 3.0, float(np - 1))
			var j := mini(int(f), np - 2)
			var t := f - j
			if j == np - 2:      # المقطع الأخير قد يكون أقصر من 3 م
				t = clampf((i - 3.0 * j) / maxf(n - 3.0 * j, 0.01), 0.0, 1.0)
			var p: Array = []
			for h in [j - 1, j, j + 1, j + 2]:
				var hh := clampi(h, 0, np - 1) * 3
				p.append(Vector3(q[hh], q[hh + 1], q[hh + 2]))
			pos.append((p[1] as Vector3).cubic_interpolate(p[2], p[0], p[3], t))
			fwd.append(Vector3.FORWARD)
			curv_a.append(0.0)
			bank.append(0.0)
		var o: int = b.base
		for i in range(n + 2):
			fwd[o + i] = (pos[o + mini(i + 1, n)] - pos[o + maxi(mini(i, n) - 1, 0)]).normalized()
		if not b.warp:
			fwd[o] = forward(b.s0)
		else:
			fwd[o] = (pos[o + 1] - pos[o]).normalized()
		for i in range(3, n - 2):
			var u := Vector2(fwd[o + i - 3].x, fwd[o + i - 3].z)
			curv_a[o + i] = u.angle_to(Vector2(fwd[o + i + 3].x, fwd[o + i + 3].z)) / 6.0
		var bk0 := bank_at(b.s0) if not b.warp else 0.0
		var bk1 := bank_at(b.s1) if not b.warp else 0.0
		for i in range(n + 2):
			var w0 := smoothstep(14.0, 0.0, float(i))
			var w1 := smoothstep(n - 14.0, float(n), float(i))
			bank[o + i] = clampf(curv_a[o + i] * 8.0, -0.24, 0.24) * (1.0 - w0) * (1.0 - w1) + bk0 * w0 + bk1 * w1
		branches.append(b)
		if b.warp:
			continue
		# حيث يتلاصق الطريقان: السطح نفسه (نفس الميل والارتفاع)
		for i in range(n + 2):
			if i > j0 and i < n - j1:
				continue
			var first := i <= j0 and i < n / 2
			var gp := _gap(br_s(k, i), (b.s0 - 1.0) if first else (b.s1 - 80.0), (b.s0 + 80.0) if first else (b.s1 + 1.0))
			var w := smoothstep(16.0, 10.8, gp.x)
			if w <= 0.0:
				continue
			var mb := bank_at(gp.y)
			var lat := gp.x * signf(b.x0 if first else b.x1)
			pos[o + i].y += w * -sin(mb) * lat
			bank[o + i] = lerpf(bank[o + i], mb, w)
		for i in range(1, n + 1):
			fwd[o + i] = (pos[o + mini(i + 1, n)] - pos[o + i - 1]).normalized()


## أين يتلاصق الطريقان عند المفترق والالتحام.
func _find_joins() -> void:
	for k in range(branches.size()):
		var b: Dictionary = branches[k]
		if b.warp:
			continue
		var n: int = b.len
		var l0 := 0
		while l0 < n / 2 and _gap(br_s(k, l0), b.s0 - 2.0, b.s0 + 90.0).x < 27.0:
			l0 += 1
		var l1 := n
		while l1 > n / 2 and _gap(br_s(k, l1), b.s1 - 90.0, b.s1 + 2.0).x < 27.0:
			l1 -= 1
		var m0 := _gap(br_s(k, l0), b.s0 - 2.0, b.s0 + 90.0).y
		var m1 := _gap(br_s(k, l1), b.s1 - 90.0, b.s1 + 2.0).y
		joins.append({"a": float(b.s0) - 1.5, "b": m0, "sd": signf(b.x0), "o0": br_s(k, 0.0), "o1": br_s(k, l0 + 12.0)})
		joins.append({"a": m1, "b": float(b.s1) + 1.5, "sd": signf(b.x1), "o0": br_s(k, l1 - 12.0), "o1": br_s(k, n)})
		joins.append({"a": br_s(k, 0.0), "b": br_s(k, l0), "sd": -signf(b.x0), "o0": float(b.s0) - 2.0, "o1": m0 + 12.0})
		joins.append({"a": br_s(k, l1), "b": br_s(k, n + 1.0), "sd": -signf(b.x1), "o0": m1 - 12.0, "o1": float(b.s1) + 2.0})


func _find_choices() -> void:
	for k in range(branches.size()):
		var b: Dictionary = branches[k]
		if b.warp:
			choices.append({"s0": float(b.s0), "sg": signf(b.x0), "k": k, "hx": signf(b.x0) * 4.0, "late": float(b.s0) - 1.0, "late_l": -1.0, "name": br_name(k)})
			continue
		var m := 0.0
		while m < 70.0 and _gap(b.s0 + m + 1.0, br_s(k, 0.0), br_s(k, 90.0)).x < HALF_W + BR_HALF:
			m += 1.0
		var l := 0.0
		while l < 70.0 and _gap(br_s(k, l + 1.0), b.s0 - 2.0, b.s0 + 90.0).x < HALF_W + BR_HALF:
			l += 1.0
		choices.append({"s0": float(b.s0), "sg": signf(b.x0), "k": k, "hx": signf(b.x0) * 4.0, "late": float(b.s0) + m, "late_l": l, "name": br_name(k)})
	for f in forks:
		choices.append({"s0": float(f.s0), "sg": float(f.side), "k": -1, "hx": float(f.side) * 4.0, "late": float(f.s0) + 13.0, "late_l": 0.0, "name": "الطريق العلوي"})


## الموضع نفسه منسوبًا إلى الطريق الآخر حيث يتلاصق الطريقان بعد المفترق k: (s, x) على البديل إن كان s رئيسيًا، وبالعكس.
func across(k: int, s: float, x: float) -> Vector2:
	var b: Dictionary = branches[k]
	var p := center(s) + lateral(s, x)
	var lo := br_s(k, 0.0)
	var hi := br_s(k, float(b.len) * 0.5)
	var q := lo + s - float(b.s0)
	if s >= BR:
		lo = float(b.s0)
		hi = lo + 90.0
		q = lo + fposmod(s, BR)
	for _i in range(6):
		q = clampf(q + (p - center(q)).dot(forward(q)), lo, hi)
	return Vector2(q, (p - center(q)).dot(right_flat(q)))


## هل السطحان ملتصقان هنا (لا جدار ولا درجة عالية ولا حفرة)؟ to = نتيجة across.
func can_cross(s: float, x: float, to: Vector2) -> bool:
	var rl := rails(to.x)
	if to.y < rl.x - 0.35 or to.y > rl.y + 0.35 or not solid_at(to.x, to.y):
		return false
	for q in [2.0, 4.0, 6.0, 8.0]:      # لا ينقله إلى حافة حفرة لا وقت لرؤيتها
		if not solid_at(to.x + q, to.y):
			return false
	return absf(world(s, x, deck_h(s, x)).y - world(to.x, to.y, deck_h(to.x, to.y)).y) < 1.1


## رقم القرار المتاح عند s (قبل المفترق، أو بعده بقليل ما دام الطريقان متلاصقين)، أو -1.
func choice_at(s: float) -> int:
	for i in range(choices.size()):
		var c: Dictionary = choices[i]
		if s >= BR:
			if int(c.k) == br_of(s) and fposmod(s, BR) <= float(c.late_l):
				return i
		elif s >= float(c.s0) - PICK_LEAD and s <= float(c.late):
			return i
	return -1


func _gap(s: float, o0: float, o1: float) -> Vector2:
	var c := center(s)
	var best := Vector2(1e9, o0)
	var q := o0
	while q <= o1:
		var p := center(q)
		var dd := Vector2(p.x - c.x, p.z - c.z).length()
		if dd < best.x:
			best = Vector2(dd, q)
		q += 1.0
	return best


## المساحة الفارغة بجانب الطريق قبل الوصول إلى طريق آخر ملاصق (99 = لا أحد).
func side_room(s: float, sd: float) -> float:
	for j in joins:
		if float(j.sd) == sd and s >= float(j.a) and s <= float(j.b):
			return (_gap(s, j.o0, j.o1).x - half_w(s) - half_w(j.o0)) * 0.5
	return 99.0


var _mains := {}      # موضع على الطريق البديل ← أقرب موضع ملاصق على الرئيسي (-1 = بعيد)


func _main_near(s: float) -> float:
	if not _mains.has(s):
		var q := -1.0
		for j in joins:
			if s >= float(j.a) and s <= float(j.b):
				q = _gap(s, j.o0, j.o1).y
				break
		_mains[s] = q
	return _mains[s]


## هل تقع نقطة الطريق البديل فوق سطح الطريق الرئيسي؟ هناك يُرسم سطح واحد لا سطحان متراكبان.
func on_main(s: float, x: float) -> bool:
	if s < BR or branches.is_empty():
		return false
	var q := _main_near(s)
	if q < 0.0:
		return false
	var p := center(s) + lateral(s, x)
	var c := center(q)
	var lat := (p - c).dot(right_flat(q))
	if absf(lat) > HALF_W - 0.02 or not solid_at(q, lat):
		return false
	return absf(p.y + deck_h(s, x) - c.y - lateral(q, lat).y - deck_h(q, lat)) < 0.8


## هبوط طفيف لسطح الطريق البديل حيث يغطيه الرئيسي.
func sink(s: float, x: float) -> float:
	return -0.1 if on_main(s, x) else 0.0


## إحداثي الحافة للشيدر: بلا خط حافة حيث يلتصق طريق آخر بهذا الجانب.
func edge_u(s: float, x: float, kx: float) -> float:
	var u := clampf(x * kx, -5.9, 5.9)
	if absf(u) > 4.3 and not joins.is_empty():
		return lerpf(4.3, absf(u), _edge_k(s, signf(x))) * signf(u)
	return u


## الطريق المجاور يمر فوقنا أو تحتنا (جسر) لا بجانبنا.
func over_under(s: float, sd: float) -> bool:
	return _beside(s, sd).y > 1.8


var _sides := {}      # أثناء البناء فقط: (موضع، جهة) ← (المساحة بجانب الطريق، فرق الارتفاع)


func _beside(s: float, sd: float) -> Vector2:
	var key := s * 4.0 + sd
	if not _sides.has(key):
		var v := Vector2(99.0, 0.0)
		for j in joins:
			if float(j.sd) == sd and s >= float(j.a) and s <= float(j.b):
				var g := _gap(s, j.o0, j.o1)
				v = Vector2((g.x - half_w(s) - half_w(j.o0)) * 0.5, absf(center(g.y).y - center(s).y))
				break
		_sides[key] = v
	return _sides[key]


## 1 = حافة عادية، 0 = طريق ملاصق. تتغير بالتدريج كي لا تنكسر آثار العجلات المرسومة على الطريق.
func _edge_k(s: float, sd: float) -> float:
	var k := 1.0
	for i in range(joins.size()):
		var j: Dictionary = joins[i]
		if float(j.sd) != sd or (float(j.a) >= BR) != (s >= BR):
			continue
		if s >= float(j.a) and s <= float(j.b):
			var v := _beside(s, sd)
			if v.y <= 1.8:
				k = minf(k, smoothstep(0.1, 3.2, v.x))
		elif i % 4 == 0 and s < float(j.a):          # قبل المفترق
			k = minf(k, smoothstep(0.0, 14.0, float(j.a) - s))
		elif i % 4 == 1 and s > float(j.b):          # بعد الالتحام
			k = minf(k, smoothstep(0.0, 14.0, s - float(j.b)))
	return k


## رقم النقطة + الكسر في عدد واحد (كانت تعيد مصفوفة جديدة في كل نداء، وهي تُنادى آلاف المرات في الثانية).
func _fi(s: float) -> float:
	if s >= BR:
		var b: Dictionary = branches[int(s / BR) - 1]
		return float(b.base) + clampf(fposmod(s, BR), 0.0, float(b.len) - 0.001)
	return clampf(s / STEP, 0.0, float(count - 1) - 0.001)


func center(s: float) -> Vector3:
	if s < 0.0 and layout == 6:
		return center(s + VolcTrack.L)
	if s < 0.0:      # خلف خط الانطلاق: امتداد مستقيم (بصري فقط)
		return pos[0] + fwd[0] * s
	var v := _fi(s)
	var i := int(v)
	if not _cut.is_empty() and _cut.has(i):
		return pos[i] + fwd[i] * (v - i)
	return pos[i].lerp(pos[i + 1], v - i)


func forward(s: float) -> Vector3:
	if s < 0.0 and layout == 6:
		s += VolcTrack.L
	var v := _fi(s)
	var i := int(v)
	if not _cut.is_empty() and _cut.has(i):
		return fwd[i]
	return (fwd[i].lerp(fwd[i + 1], v - i)).normalized()


## يمين المسار مع ميل المنعطف (كل ما على سطح الطريق يميل معه).
func right(s: float) -> Vector3:
	var r := right_flat(s)
	if layout < 4 or s < 0.0:
		return r
	var b := bank_at(s)
	return (r * cos(b) - Vector3.UP * sin(b)) if absf(b) > 0.0005 else r


func right_flat(s: float) -> Vector3:
	var f := forward(s)
	return Vector3(-f.z, 0.0, f.x).normalized()


func bank_at(s: float) -> float:
	var v := _fi(s)
	var i := int(v)
	if not _cut.is_empty() and _cut.has(i):
		return bank[i]
	return lerpf(bank[i], bank[i + 1], v - i)


func curve_at(s: float) -> float:
	return curv_a[int(_fi(s))]


## إزاحة جانبية: مائلة على الطريق، وأفقية بعد حافته (للمشهد).
func lateral(s: float, x: float) -> Vector3:
	if layout == 7:
		var c := curl(s)
		if c > 0.0005:
			var fr := frame(s)
			return fr.basis.x * (sin(x * c) / c) + fr.basis.y * ((1.0 - cos(x * c)) / c)
	var e := clampf(x, -EDGE, EDGE)
	return right(s) * e + right_flat(s) * (x - e)


## ارتفاع محور الطريق في العالم (مع هبوط القفزات).
func road_y(s: float) -> float:
	return center(s).y + deck_h(s, 0.0) if s >= 0.0 else center(s).y


func frame(s: float) -> Transform3D:
	var f := forward(s)
	var r := right(s)
	var u := r.cross(f).normalized()
	return Transform3D(Basis(r, u, -f), center(s))


## انحناء مقطع الطريق (1/م): 0 مسطح، وفي الأنبوب 1/نصف القطر.
func curl(s: float) -> float:
	for q in curls:
		if s > float(q[0]) and s < float(q[1]):
			return smoothstep(float(q[0]), float(q[0]) + 22.0, s) * smoothstep(float(q[1]), float(q[1]) - 22.0, s) / float(q[2])
	return 0.0


## داخل مقطع طيران؟ (0..1 مع دخول وخروج ناعمين)
func wing_k(s: float) -> float:
	for q in wings:
		if s > float(q[0]) and s < float(q[1]):
			return smoothstep(float(q[0]), float(q[0]) + 10.0, s) * smoothstep(float(q[1]), float(q[1]) - 14.0, s)
	return 0.0


func is_wing(s: float) -> bool:
	for q in wings:
		if s >= float(q[0]) and s < float(q[1]):
			return true
	return false


## إطار الحركة عند إزاحة x: على جدار الأنبوب يميل الجسم مع السطح.
func frame_at(s: float, x: float) -> Transform3D:
	var f := frame(s)
	if layout == 7:
		var c := curl(s)
		if c > 0.0005:
			var a := x * c
			var r := f.basis.x * cos(a) + f.basis.y * sin(a)
			var u := f.basis.y * cos(a) - f.basis.x * sin(a)
			f.basis = Basis(r, u, f.basis.z)
			f.origin += lateral(s, x)
			return f
	f.origin += right(s) * x
	return f


func world(s: float, x: float, y: float = 0.0) -> Vector3:
	if layout == 7 and curl(s) > 0.0005:
		var f := frame_at(s, x)
		var h := base_h(s, 0.0)      # انخفاض الطريق رأسي، وما فوق السطح عمودي على الجدار
		return f.origin + Vector3.UP * h + f.basis.y * (y - h)
	if s >= BR and not joins.is_empty():
		y += lift(s, x)
	return center(s) + right(s) * x + Vector3.UP * y


func ground_y(s: float) -> float:
	return center(s).y


## ارتفاع سطح العمود عند (s, x) نسبةً للخط المركزي. صفر دائمًا في الحلبات المستقرة (سلوك متطابق).
func deck_h(s: float, x: float) -> float:
	if not has_heights:
		return 0.0
	return base_h(s, x) if kickers.is_empty() else base_h(s, x) + kick_h(s, x)


## ارتفاع منحدرات القفز الجليدية (منحدر يغطي مسارًا واحدًا).
func kick_h(s: float, x: float) -> float:
	for k in kickers:
		var q := float(k.s) - s
		if q >= 0.0 and q <= KICK_LEN and absf(x - float(k.x)) <= KICK_W:
			return KICK_H * (1.0 - q / KICK_LEN)
	return 0.0


func base_h(s: float, x: float) -> float:
	if _tab.is_empty() or s < 0.0:
		return _base_h(s, x)
	var tb: PackedFloat32Array = _tab[clampi(int((x + HALF_W) / COL_W), 0, 2)] if s < BR else _tab[2 + int(s / BR)]
	var v := (s if s < BR else fposmod(s, BR)) * 4.0
	var i := int(v)
	if i >= tb.size() - 1:
		return tb[tb.size() - 1]
	return lerpf(tb[i], tb[i + 1], v - i)


## جدول ارتفاعات كل ربع متر، مشترك بين المتسابقين.
var _tab: Array = []
static var _tabs := {}


func _build_height_table() -> void:
	var key := "%d_%.1f" % [layout, short_end]
	if not _tabs.has(key):
		var out: Array = []
		for c in range(3):
			var q := PackedFloat32Array()
			q.resize(int((LENGTH + 40.0) * 4.0) + 1)
			for i in range(q.size()):
				q[i] = _base_h(i * 0.25, COLX[c])
			out.append(q)
		for k in range(branches.size()):
			var q2 := PackedFloat32Array()
			q2.resize(int(float(branches[k].len) * 4.0) + 5)
			for i in range(q2.size()):
				q2[i] = _base_h(BR * (k + 1) + i * 0.25, 0.0)
			out.append(q2)
		_tabs[key] = out
	_tab = _tabs[key]


func _base_h(s: float, x: float) -> float:
	var h := 0.0
	if not common_off.is_empty():
		h = _keys_value(common_off, s) if s < BR else _keys_value(branches[br_of(s)].common, fposmod(s, BR))
	var keys: Array = col_off[col_of(x)] if s < BR else []
	if not keys.is_empty():
		h += _keys_value(keys, s)
	return h


## مستوى السقوط (الهاوية) تحت العمود: يُعدّ اللاعب ساقطًا إن نزل عنه فوق فراغ.
## سطح مائي يُركض عليه (المنحدر المائي وحوض المنصات في وادي الشلالات).
func is_wet(s: float) -> bool:
	return layout == 4 and ((s > 1000.0 and s < 1149.0) or (s > 1164.0 and s < 1232.0))


## مقطع تزلج على اللوح؟
func is_boat(s: float) -> bool:
	for r in boats:
		if s >= float(r[0]) and s < float(r[1]):
			return true
	return false


func is_ride(s: float) -> bool:
	for r in rides:
		if s >= float(r[0]) and s < float(r[1]):
			return true
	return false


## سرعة التزلج: كلما اشتد الانحدار زادت.
func ride_mul(s: float) -> float:
	return 1.07 + clampf(-forward(s).y, 0.0, 0.16) * 1.05


func abyss_y(s: float, x: float) -> float:
	return deck_h(s, x) - 2.2


## سقف النفق عند (s, x) أو +INF إن لم يكن نفقًا (تستعمله الكاميرا).
func ceiling_at(s: float, x: float) -> float:
	if not has_heights:
		return INF
	var c := col_of(x)
	for t in tunnels:
		if int(t.col) == c and s >= t.s0 - 4.0 and s <= t.s1 + 4.0:
			return deck_h(s, x) + float(t.height)
	return INF


## التفرع الذي يشمل المسافة s (أو {}).
func fork_at(s: float, lead := 0.0) -> Dictionary:
	for f in forks:
		if s >= f.s0 - lead and s <= f.s1:
			return f
	return {}


# ------------------------------------------------------------------ الحفر والتحقق من الأرضية
static func col_of(x: float) -> int:
	return clampi(int(floor((x + HALF_W) / COL_W)), 0, 2)


## جسر ضوئي مضاء الآن = أرض صلبة.
func _lit(p: Dictionary) -> bool:
	return p.has("per") and CityTrack.lit(p, now)


# ---- فهرس مكاني: كل متسابق يفحص ما حوله فقط، لا كل ما في الحلبة (كان يستهلك معظم وقت الإطار على الهاتف)
const BIN := 12.0
const NONE := []
var _ob_bin := {}
var _ob_far := {}
var _ob_n := -1
var _pit_bin := {}
var _pit_n := -1
var _coin_bin := {}
var _coin_n := -1
var _pad_bin := {}
var _pad_n := -1


static func _put(map: Dictionary, a: float, b: float, v) -> void:
	for k in range(int(floorf(a / BIN)), int(floorf(b / BIN)) + 1):
		if not map.has(k):
			map[k] = []
		map[k].append(v)


## العوائق حول s (±4 م).
func obs_near(s: float) -> Array:
	if _ob_n != obstacles.size():
		_index_obstacles()
	return _ob_bin.get(int(floorf(s / BIN)), NONE)


## العوائق من s-3 حتى 27 م أمامه (للقيادة الآلية).
func obs_ahead(s: float) -> Array:
	if _ob_n != obstacles.size():
		_index_obstacles()
	return _ob_far.get(int(floorf(s / BIN)), NONE)


func _index_obstacles() -> void:
	_ob_n = obstacles.size()
	_ob_bin = {}
	_ob_far = {}
	for o in obstacles:
		var a := float(o.s0)
		var b := float(o.s1)
		if o.type == "ball":
			a = minf(float(o.a), float(o.b))
			b = maxf(float(o.a), float(o.b))
		_put(_ob_bin, a - 4.0, b + 4.0, o)
		_put(_ob_far, a - 27.0, b + 3.0, o)


func pits_near(s: float) -> Array:
	if _pit_n != pits.size():
		_pit_n = pits.size()
		_pit_bin = {}
		for p in pits:
			_put(_pit_bin, p.s0, p.s1, p)
	return _pit_bin.get(int(floorf(s / BIN)), NONE)


func coins_near(s: float) -> Array:
	if _coin_n != coins.size():
		_coin_n = coins.size()
		_coin_bin = {}
		for i in range(coins.size()):
			var c: Vector3 = coins[i]
			_put(_coin_bin, c.x - 1.5, c.x + 1.5, i)
	return _coin_bin.get(int(floorf(s / BIN)), NONE)


func pads_near(s: float) -> Array:
	if _pad_n != pads.size():
		_pad_n = pads.size()
		_pad_bin = {}
		for p in pads:
			_put(_pad_bin, float(p.s) - 5.0, float(p.s) + 5.0, p)
	return _pad_bin.get(int(floorf(s / BIN)), NONE)


## هل توجد ألواح تحت النقطة (s, x)؟
func solid_at(s: float, x: float) -> bool:
	if s < 0.0:
		return true
	var mask_bit := 1 << col_of(x)
	for p in pits_near(s):
		if s >= p.s0 and s < p.s1 and (int(p.mask) & mask_bit) != 0 and not _lit(p):
			return false
	return true


## كم مترًا أمامك بلا فجوة طويلة (لا تُقفز) على هذا الخط.
func clear_ahead(s: float, x: float, far := 34.0) -> float:
	var bit := 1 << col_of(x)
	var best := far
	for p in pits:
		if (int(p.mask) & bit) != 0 and float(p.s1) - float(p.s0) > 6.0 and float(p.s1) - float(p.s0) < 15.0 and int(p.mask) != 7 and float(p.s1) > s and float(p.s0) - s < best:
			if p.has("per"):      # هل يبقى مضاءً طوال عبوري له؟
				var t1 := now + maxf(float(p.s0) - s - 1.0, 0.0) / 15.5
				if CityTrack.left(p, t1) > (float(p.s1) - maxf(float(p.s0), s) + 1.0) / 15.0:
					continue
			best = maxf(float(p.s0) - s, 0.0)
	return best


func pit_at(s: float, x: float) -> Dictionary:
	var mask_bit := 1 << col_of(x)
	for p in pits_near(s):
		if s >= p.s0 and s < p.s1 and (int(p.mask) & mask_bit) != 0 and not _lit(p):
			return p
	return {}


# ------------------------------------------------------------------ بناء التخطيط
func _pit(s0: float, s1: float, mask: int) -> void:
	pits.append({"s0": s0, "s1": s1, "mask": mask})
	signs.append(s0 - 7.0)


func _log(s: float, x0: float, x1: float) -> void:
	obstacles.append({"type": "log", "s0": s - 0.55, "s1": s + 0.55, "x0": x0, "x1": x1, "y0": 0.0, "y1": 0.9, "alive": true, "s": s})


## كرة ثلج تنحدر على طول الطريق من a إلى b بسرعة v ثم تبدأ من جديد (أبطأ من المتزلج فيلحق بها ويتفاداها).
func _ball(a: float, b: float, x: float, v := 7.0, phase := 0.0) -> void:
	obstacles.append({"type": "ball", "s": a, "s0": a, "s1": b, "a": a, "b": b, "x": x, "v": v, "phase": phase,
		"x0": x - 1.4, "x1": x + 1.4, "y0": 0.0, "y1": 2.7, "radius": 1.4, "alive": true})


static func ball_s(o: Dictionary, t: float) -> float:
	return float(o.a) + fposmod(float(o.v) * t + float(o.phase), float(o.b) - float(o.a))


## حجر بركاني يسقط دوريًا على نقطة معلّمة.
func _meteor(s: float, x: float, period: float, phase: float) -> void:
	obstacles.append({"type": "meteor", "s": s, "s0": s - 1.4, "s1": s + 1.4, "x": x, "x0": x - 1.4, "x1": x + 1.4, "y0": 0.0, "y1": 2.0, "period": period, "phase": phase, "radius": 1.5, "alive": true})


## أشواك ترتفع وتنخفض: اقفز فوقها أو اعبر حين تنخفض.
func _spikes(s: float, x0: float, x1: float, phase: float) -> void:
	obstacles.append({"type": "spikes", "s": s, "s0": s - 1.1, "s1": s + 1.1, "x0": x0, "x1": x1, "phase": phase, "y0": 0.0, "y1": 0.85, "alive": true})


## جدار حجري بفتحة تنزلق يمينًا ويسارًا.
func _door(s: float, phase: float) -> void:
	var w := 3.2 if s < BR else 2.0
	obstacles.append({"type": "door", "s": s, "s0": s - 0.6, "s1": s + 0.6, "x0": -6.0, "x1": 6.0, "amp": w, "phase": phase, "y0": 0.0, "y1": 5.0, "alive": true})


## زوبعة رمل: من يدخلها يطير عاليًا.
func _devil(s: float, cx: float, amp: float, omega: float, phase: float) -> void:
	obstacles.append({"type": "devil", "s": s, "s0": s - 1.2, "s1": s + 1.2, "cx": cx, "amp": amp, "omega": omega, "phase": phase, "x0": cx - amp, "x1": cx + amp, "y0": 0.0, "y1": 3.0, "alive": true})


## سيارة طائرة قادمة عكس الاتجاه على مسار واحد (تُقفز).
func _car(a: float, b: float, x: float, v: float, phase: float) -> void:
	obstacles.append({"type": "ball", "car": true, "s": a, "s0": a, "s1": b, "a": a, "b": b, "x": x, "v": v, "phase": phase,
		"x0": x - 1.2, "x1": x + 1.2, "y0": 0.0, "y1": 1.4, "radius": 0.95, "alive": true})


## ترام يعبر الشارع عرضًا (v سالبة = من اليمين).
func _tram(s: float, v: float, phase: float) -> void:
	obstacles.append({"type": "tram", "s": s, "s0": s - 1.2, "s1": s + 1.2, "v": v, "phase": phase, "x0": -6.0, "x1": 6.0, "y0": 0.0, "y1": 3.0, "alive": true})


## طائرة توصيل تحوم على ارتفاع طيران محدد.
func _drone(s: float, x: float, lv: int) -> void:
	var y: float = CityTrack.LV[lv]
	obstacles.append({"type": "drone", "s": s, "s0": s - 0.7, "s1": s + 0.7, "x": x, "x0": x - 1.4, "x1": x + 1.4, "y0": y + 0.1, "y1": y + 1.5, "lv": lv, "alive": true})


## شعاع إعلانات بعرض الممر على ارتفاع واحد: مر فوقه أو تحته.
func _holo(s: float, lv: int) -> void:
	var y: float = CityTrack.LV[lv]
	obstacles.append({"type": "holo", "s": s, "s0": s - 0.4, "s1": s + 0.4, "x": 0.0, "x0": -8.0, "x1": 8.0, "y0": y + 0.2, "y1": y + 1.4, "lv": lv, "alive": true})


func _gate(s: float, x: float) -> void:
	gates.append({"s": s, "x": x})


## سكة جليدية يُنزلق فوقها: تبدأ من الأرض وترتفع، وعملات على طولها.
func _rail(s0: float, s1: float, x: float) -> void:
	rails_ice.append({"s": s0, "s0": s0, "s1": s1, "x": x})
	var s := s0 + 4.0
	while s <= s1:
		coins.append(Vector3(s, x, RAIL_H + 0.9))
		s += 2.5


static func rail_y(g: Dictionary, s: float) -> float:
	return RAIL_H * smoothstep(float(g.s0) - 0.5, float(g.s0) + 3.0, s)


func _kick(s: float, x: float, v := 12.5) -> void:
	kickers.append({"s": s, "x": x, "v": v})
	for k in range(6):
		var q := float(k) / 5.0
		coins.append(Vector3(s + 3.0 + q * 11.0, x, 2.6 + sin(q * PI) * 1.9 - 0.9 * q))


## صخرة تتدحرج عرض الحلبة ذهابًا وإيابًا (x = cx + amp*sin(omega*t + phase)).
func _roller(s: float, cx := 0.0, amp := 3.2, omega := 1.5, phase := 0.0) -> void:
	obstacles.append({"type": "roller", "s": s, "s0": s - 0.9, "s1": s + 0.9, "cx": cx, "amp": amp, "omega": omega, "phase": phase,
		"x0": cx - amp - 1.0, "x1": cx + amp + 1.0, "y0": 0.0, "y1": 1.6, "radius": 1.02, "alive": true})


func _vine(s: float, x0: float, x1: float) -> void:
	obstacles.append({"type": "vine", "s0": s - 0.45, "s1": s + 0.45, "x0": x0, "x1": x1, "y0": 1.0, "y1": 3.2, "alive": true, "s": s, "posts": [x0, x1].filter(func(q): return absf(q) < 4.0)})


const CRATE_HALF := {0: 0.65, 1: 0.65, 2: 0.65, 3: 0.65, 5: 0.95, 7: 0.64}


func _crate(s: float, xc: float, levels := 1) -> void:
	var hw: float = CRATE_HALF.get(layout, 0.78)      # بعرض الصندوق المرئي في كل حلبة
	obstacles.append({"type": "crate", "s0": s - 0.65, "s1": s + 0.65, "x0": xc - hw, "x1": xc + hw, "y0": 0.0, "y1": 1.25 * levels, "levels": levels, "alive": true, "s": s, "x": xc})


func _hammers(s: float, phase := 0.0, omega := 2.1) -> void:
	for k in range(2):
		var sgn := -1.0 if k == 0 else 1.0
		obstacles.append({"type": "hammer", "s": s, "px": 3.0 * sgn, "phase": phase + (0.0 if k == 0 else PI), "omega": omega, "amp": 0.72, "len": 5.45, "pivot_y": 6.2, "radius": 1.0, "alive": true,
			"s0": s - 1.3, "s1": s + 1.3, "x0": -6.0, "x1": 6.0, "y0": 0.0, "y1": 3.0})


func _coin_line(s0: float, s1: float, x: float, y := 0.9, gap := 3.0) -> void:
	var s := s0
	while s <= s1:
		coins.append(Vector3(s, x, y))
		s += gap


func _coin_arc(s: float, x: float, span := 8.0, peak := 2.2, n := 7) -> void:
	for k in range(n):
		var t := float(k) / float(n - 1)
		coins.append(Vector3(s - span * 0.5 + span * t, x, 0.9 + sin(t * PI) * (peak - 0.9)))


func _pad(s: float, x: float) -> void:
	pads.append({"s": s, "x": x, "used": false})


func _layout() -> void:
	if layout == 9:
		_build_branches()
		ForestTrack.build(self)
		_find_joins()
		_find_choices()
		return
	if layout == 8:
		_build_branches()
		DesertTrack.build(self)
		_find_choices()
		return
	if layout == 7:
		_build_branches()
		CityTrack.build(self)
		_find_joins()
		_find_choices()
		return
	if layout == 6:
		_build_branches()
		VolcTrack.build(self)
		_find_joins()
		_find_choices()
		return
	if layout == 5:
		_build_branches()
		SnowTrack.build(self)
		_find_joins()
		_find_choices()
		return
	if layout == 4:
		_build_branches()
		_layout_valley()
		_layout_branches()
		_find_joins()
		_find_choices()
		return
	if layout == 1:
		_layout_jungle()
		return
	if layout == 2:
		_layout_branch()
		_apply_heights()
		return
	if layout == 3:
		_layout_waterfall()
		_apply_heights()
		return
	var L := COLX[0]
	var M := COLX[1]
	var R := COLX[2]
	# --- منطقة الانطلاق (سهلة)
	_coin_line(40, 70, M)
	_crate(82, M)
	_coin_arc(82, M, 7.0, 2.4, 5)
	_log(108, -6.0, 2.0)
	_coin_line(100, 118, R)
	_pad(128, R)
	_coin_line(135, 150, M)
	# --- غابة العقبات
	_vine(170, -6.0, 6.0)
	_coin_line(164, 176, M, 0.5, 2.0)
	_crate(196, L)
	_crate(196, M)
	_coin_line(188, 205, R)
	_log(218, -6.0, 6.0)
	_coin_arc(218, M, 9.0, 2.5)
	_pit(238, 244, 1)
	_coin_line(232, 250, M)
	_crate(262, M, 2)
	_coin_line(252, 272, R)
	_vine(282, -6.0, 2.0)
	_coin_line(278, 288, R)
	_log(298, -2.0, 2.0)
	_pit(310, 318, 6)
	_coin_line(304, 322, L)
	# --- الجسر (حفر ومطارق)
	canyon.append([335.0, 560.0])
	_pit(346, 352, 7)
	_coin_arc(349, M, 11.0, 2.6, 7)
	_hammers(384, 0.0)
	_coin_line(372, 396, R, 0.9, 3.5)
	_pit(414, 420, 5)
	_coin_line(406, 428, M)
	_crate(442, L)
	_crate(442, M)
	_crate(442, R)
	_hammers(474, 1.2)
	_vine(500, -6.0, 6.0)
	_coin_line(494, 506, M, 0.5, 2.0)
	_pit(520, 526, 3)
	_coin_line(514, 534, R)
	# --- منطقة الفوضى
	_crate(548, L)
	_crate(548, M)
	_crate(562, M)
	_crate(562, R)
	_crate(576, L)
	_crate(576, R)
	_coin_line(540, 586, M, 0.9, 5.0)
	_log(600, -6.0, 2.0)
	_pit(612, 618, 2)
	_coin_line(604, 624, R)
	_hammers(644, 2.4, 2.4)
	_pad(664, M)
	_pit(676, 684, 7)
	_coin_arc(680, M, 13.0, 2.8, 8)
	_vine(704, -2.0, 6.0)
	_crate(722, M, 2)
	_coin_line(712, 740, L)
	# --- الاندفاع الأخير
	_pad(780, M)
	_coin_line(786, 820, M, 0.9, 3.0)
	_log(800, -6.0, -1.0)
	_log(800, 1.0, 6.0)
	_pad(836, R)
	_hammers(862, 0.6, 2.2)
	_pit(900, 905, 5)
	_coin_arc(902, M, 9.0, 2.4, 6)
	_crate(930, L)
	_crate(930, R)
	_pad(950, M)
	_coin_line(955, 990, M, 0.9, 3.0)


## أصغر مسافة أفقية بين نقطتين من المسار تفصل بينهما مسافة قوسية ≥ arc_gap (للتحقق من عدم اقتراب المسار من نفسه).
func min_self_distance(arc_gap := 120.0) -> float:
	var best := 1e9
	var i := 0
	while i < count:
		var j := i + int(arc_gap / STEP)
		while j < count:
			var d := Vector2(pos[i].x - pos[j].x, pos[i].z - pos[j].z).length()
			best = minf(best, d)
			j += 3
		i += 3
	return best


## أقصى انحناء مطلق (1/م) على الخط المركزي.
func max_curvature() -> float:
	var m := 0.0
	for i in range(1, count - 1):
		if _cut.has(i) or _cut.has(i - 1) or (has_warps() and i > int(LENGTH) - 2):
			continue
		var a := Vector2(fwd[i - 1].x, fwd[i - 1].z).normalized()
		var b := Vector2(fwd[i + 1].x, fwd[i + 1].z).normalized()
		m = maxf(m, absf(a.angle_to(b)) / (2.0 * STEP))
	return m


## مجموع تغيّر الاتجاه (درجات، موجب = يمين) بين بداية المسار ونهايته.
func total_turn_deg() -> float:
	var a := Vector2(fwd[0].x, fwd[0].z).normalized()
	var b := Vector2(fwd[count - 2].x, fwd[count - 2].z).normalized()
	return rad_to_deg(a.angle_to(b))


## ترتيب العقبات للحلبة المتعرجة «غابة» (تجريبي): 8 مقاطع بإيقاع مقصود، انظر docs/art/JUNGLE_TRACK_DESIGN.md.
## القواعد: أقصر فجوة 6–8 م، ≥ 9 م بين أي خطرين متتاليين، ولا خطر بعد s=910 (الخط الأخير نظيف).
func _layout_jungle() -> void:
	var L := COLX[0]
	var M := COLX[1]
	var R := COLX[2]
	# 1) بوابة الغابة: سهل
	_coin_line(40, 70, M)
	_crate(84, M)
	_coin_arc(84, M, 7.0, 2.4, 5)
	_coin_line(98, 116, R)
	_pad(122, R)
	# 2) ممر الجذور (منعطف يمين): جذوع تعلّم القفز ثم الانحناء
	_log(150, -6.0, 2.0)
	_coin_line(140, 158, R)
	_log(168, -2.0, 6.0)
	_coin_arc(168, M, 9.0, 2.5)
	_vine(190, -6.0, 6.0)
	_coin_line(182, 198, M, 0.5, 2.0)
	_crate(212, L)
	_crate(212, M)
	_coin_line(206, 224, R)
	_log(236, -6.0, 6.0)
	_pad(250, M)
	# 3) معبد الأطلال (منعطف يسار): مطارق وصناديق بين الأعمدة
	_hammers(284, 0.0)
	_coin_line(272, 298, M, 0.9, 3.5)
	_crate(310, R, 2)
	_coin_line(302, 322, L)
	_vine(330, -6.0, 2.0)
	_coin_line(326, 336, R)
	# 4) الوادي والشلال: جسر فيه فجوات
	canyon.append([345.0, 560.0])
	_pit(360, 366, 7)
	_coin_arc(363, M, 11.0, 2.6, 7)
	_hammers(392, 1.2)
	_coin_line(380, 404, R, 0.9, 3.5)
	_pit(420, 426, 5)
	_coin_line(412, 434, M)
	_crate(446, L)
	_crate(446, M)
	_crate(446, R)
	_pit(468, 474, 3)
	_coin_line(458, 480, R)
	_hammers(498, 2.4, 2.4)
	_vine(522, -6.0, 6.0)
	_coin_line(516, 528, M, 0.5, 2.0)
	_pad(540, M)
	# 5) منعطف الصخور (يمين 120°): سرعة ثم صناديق متناثرة
	_crate(574, L)
	_crate(574, R)
	_crate(590, M)
	_coin_line(566, 604, M, 0.9, 5.0)
	_log(612, -6.0, 2.0)
	_pit(626, 632, 2)
	_coin_line(618, 640, R)
	# 6) جسر الحبال (يسار 70°): عقبات يسار/يمين متبادلة
	_log(656, 1.0, 6.0)
	_log(672, -6.0, -1.0)
	_pad(688, M)
	_pit(700, 708, 7)
	_coin_arc(704, M, 13.0, 2.8, 8)
	_vine(722, -2.0, 6.0)
	_crate(738, M, 2)
	_coin_line(728, 760, L)
	# 7) الدرب المضيء (يمين 55°): مطارق وصناديق متراصّة
	_pad(774, M)
	_coin_line(780, 812, M, 0.9, 3.0)
	_log(800, -6.0, -1.0)
	_log(800, 1.0, 6.0)
	_hammers(832, 0.6, 2.2)
	_pad(850, R)
	_pit(866, 872, 5)
	_coin_arc(869, M, 9.0, 2.4, 6)
	_crate(892, L)
	_crate(892, R)
	# 8) الخط الأخير: نظيف
	_pad(930, M)
	_coin_line(936, 990, M, 0.9, 3.0)


## يضيف ارتفاع السطح لكل عملة وعائق (إحداثيات y مطلقة نسبةً للخط المركزي).
func _apply_heights() -> void:
	if not has_heights:
		return
	for i in range(coins.size()):
		var c: Vector3 = coins[i]
		coins[i] = Vector3(c.x, c.y, c.z + deck_h(c.x, c.y))
	for o in obstacles:
		var xc := 0.5 * (float(o.x0) + float(o.x1))
		var h := deck_h(float(o.s), xc)
		o["y0"] = float(o.y0) + h
		o["y1"] = float(o.y1) + h
		o["base_h"] = h
		if o.type == "hammer":
			o["pivot_y"] = float(o.pivot_y) + h


## تفرع: عمود علوي (ridge) وعمود سفلي (نفق) يفصل بينهما فراغ، مع ممر هبوط وعتبة مهارة وسرعة مكافأة.
## side = -1 العلوي يسار، +1 العلوي يمين. يضيف الفراغ والعتبة والمسرّعات والنفق والعملات.
func _fork(id: String, s0: float, side: int, hi: float) -> void:
	var hc := 0 if side < 0 else 2
	var lc := 2 if side < 0 else 0
	var hx: float = COLX[hc]
	var lx: float = COLX[lc]
	var sg := float(side)
	# العمود العلوي: يصعد خلال 38 م ويبقى ثم ينزل خلال 41 م
	col_off[hc] = [[0.0, 0.0], [s0, 0.0], [s0 + 38.0, hi], [s0 + 112.0, hi], [s0 + 153.0, 0.0], [LENGTH + 20.0, 0.0]]
	# الفراغ الفاصل (العمود الأوسط) مع نافذة هبوط/عبور بين s0+78 و s0+98
	_pit(s0, s0 + 78.0, 2)
	signs.append(s0 - 14.0)
	_pit(s0 + 98.0, s0 + 158.0, 2)
	# عتبة المهارة: ثلم 6 م في المسار العلوي ثم مسرّعان
	_pit(s0 + 56.0, s0 + 62.0, 1 << hc)
	_coin_arc(s0 + 59.0, hx, 10.0, 2.8, 7)
	_pad(s0 + 70.0, hx)
	_pad(s0 + 92.0, hx)
	_coin_line(s0 + 36.0, s0 + 52.0, hx)
	_coin_line(s0 + 66.0, s0 + 76.0, hx)
	# النفق السفلي
	tunnels.append({"s0": s0 + 25.0, "s1": s0 + 140.0, "col": lc, "height": 7.5})
	_crate(s0 + 42.0, lx)
	_log(s0 + 60.0, lx - 1.8, lx + 1.8)
	_vine(s0 + 82.0, lx - 1.8, lx + 1.8)
	_crate(s0 + 104.0, lx, 2)
	_log(s0 + 122.0, lx - 1.8, lx + 1.8)
	_coin_line(s0 + 30.0, s0 + 138.0, lx, 0.9, 6.0)
	# ممر الهبوط (الفراغ مغلق): عملات على العمود الأوسط
	_coin_line(s0 + 80.0, s0 + 96.0, COLX[1], 0.9, 4.0)
	# كتل الجبل للرسم
	mounds.append({"s0": s0 + 20.0, "s1": s0 + 145.0, "x0": 2.2 if lc == 2 else -14.0, "x1": 14.0 if lc == 2 else -2.2, "top": 13.0})
	forks.append({"id": id, "s0": s0, "s1": s0 + 158.0, "high_col": hc, "low_col": lc, "side": side, "hi": hi})


func _layout_branch() -> void:
	has_heights = true
	var M := COLX[1]
	var R := COLX[2]
	var L := COLX[0]
	# 1) انطلاق سهل
	_coin_line(40, 70, M)
	_crate(84, M)
	_coin_arc(84, M, 7.0, 2.4, 5)
	_coin_line(98, 116, R)
	_pad(122, R)
	# 2) مرتفع صاعد بعقبات خفيفة
	_log(152, -6.0, 2.0)
	_coin_line(142, 160, R)
	_log(176, -2.0, 6.0)
	_vine(204, -6.0, 6.0)
	_coin_line(190, 230, M, 0.9, 4.0)
	# 3) تفرع A (العلوي يسار، 262 → 420)
	_fork("A", 262.0, -1, 7.0)
	# 4) وادٍ هابط ثم قفزة الوادي 592→600 (كامل العرض) بمنحدر إقلاع وهبوط أخفض
	_coin_line(450, 500, M, 0.9, 4.0)
	_crate(470, L)
	_crate(470, R)
	_log(500, -6.0, 2.0)
	_vine(526, -6.0, 6.0)
	_pad(560, M)
	_pit(592.0, 600.0, 7)
	signs.append(578.0)
	_coin_arc(596.0, M, 12.0, 3.4, 8)
	common_off = [[0.0, 0.0], [594.0, 0.0], [596.5, -2.2], [LENGTH + 20.0, -2.2]]
	_pad(606, M)
	# 5) هبوط ثم تفرع B (العلوي يمين) 700 → 858 مع عودة الارتفاع للصفر
	_crate(640, M)
	_log(656, 1.0, 6.0)
	_log(672, -6.0, -1.0)
	_fork("B", 700.0, 1, 6.0)
	# 6) النهاية
	_crate(880, L)
	_crate(880, R)
	_pad(900, M)
	_vine(918, -6.0, 6.0)
	_coin_line(936, 990, M, 0.9, 3.0)


## حلبة الشلالات (layout 3): عشرة مقاطع مطابقة لخريطة التصميم.
func _layout_waterfall() -> void:
	has_heights = true
	var M := COLX[1]
	var R := COLX[2]
	var L := COLX[0]
	# 1) انطلاق سهل
	_coin_line(40, 70, M)
	_crate(84, M)
	_coin_arc(84, M, 7.0, 2.4, 5)
	_coin_line(96, 114, R)
	# 2) تفرع (العلوي يسار): الطريق العلوي أقصر وأسرع لكنه محفوف بثلمة، والسفلي نفق آمن أطول
	_fork("A", 125.0, -1, 7.0)
	# بين التفرع والقفزة: منعطف لطيف وعقبات خفيفة
	_pad(300.0, M)
	_log(318, -6.0, 2.0)
	_coin_line(308, 326, R)
	_vine(346, -6.0, 6.0)
	_coin_line(336, 380, M, 0.9, 4.0)
	_crate(372, L)
	_crate(372, R)
	# 3) القفزة الأولى فوق الشلال (416→424، كامل العرض) بمنحدر إقلاع وهبوط أخفض
	_pit(416.0, 424.0, 7)
	signs.append(402.0)
	_coin_arc(420.0, M, 12.0, 3.4, 8)
	_pad(430.0, M)
	common_off = [[0.0, 0.0], [418.0, 0.0], [420.5, -2.2], [560.0, -2.2], [660.0, 0.0], [912.0, 0.0], [915.5, -2.2], [LENGTH + 20.0, -2.2]]
	# 4) الجسر الأول فوق الوادي: مطرقتان وعوائق
	canyon.append([436.0, 560.0])
	_hammers(462, 0.0)
	_coin_line(446, 478, R, 0.9, 3.5)
	_crate(490, L)
	_crate(490, M)
	_coin_line(480, 500, R)
	_hammers(514, 1.2)
	_crate(540, M, 2)
	_coin_line(528, 552, R)
	# 6) اللولب الصاعد (570→730) مع عقبات متباعدة وعملات حلزونية
	_log(595, -6.0, 2.0)
	_roller(611, 0.0, 3.2, 1.5, 0.0)
	_coin_line(585, 612, R, 0.9, 4.0)
	_vine(628, -6.0, 6.0)
	_crate(650, L)
	_crate(650, R)
	_coin_line(640, 690, M, 0.9, 5.0)
	_log(676, -2.0, 6.0)
	_pad(700.0, M)
	# 7) المنعطف الحاد (745→840)
	_roller(740, 0.0, 3.4, 1.7, 1.6)
	_crate(767, M)
	_coin_arc(767, M, 7.0, 2.4, 5)
	_log(795, -6.0, 2.0)
	_coin_line(785, 815, R, 0.9, 4.0)
	_vine(821, -6.0, 6.0)
	# 8) الجسر الثاني عريض فوق النهر
	canyon.append([850.0, 905.0])
	_hammers(868, 0.6)
	_coin_line(854, 884, M, 0.9, 4.0)
	_crate(888, L)
	_crate(888, R)
	# 9) القفزة الثانية (913→923) أطول
	_pit(913.0, 923.0, 7)
	signs.append(899.0)
	_coin_arc(918.0, M, 14.0, 3.8, 9)
	# 10) النهاية
	_pad(935.0, M)
	_coin_line(944, 990, M, 0.9, 3.0)


## طريق جرف مرتفع على جانب واحد؛ العمودان الآخران طريق سفلي واسع. النزول ممكن في أي لحظة، والصعود من أوله فقط.
func _ledge(id: String, s0: float, s1: float, side: int, hi: float) -> void:
	var hc := 0 if side < 0 else 2
	var hx: float = COLX[hc]
	if col_off[hc].is_empty():
		col_off[hc] = [[0.0, 0.0]]
	col_off[hc].append_array([[s0, 0.0], [s0 + 24.0, hi], [s1 - 26.0, hi], [s1, 0.0]])
	forks.append({"id": id, "s0": s0, "s1": s1, "high_col": hc, "low_col": 2 - hc, "side": side, "hi": hi, "open": true})
	# ثغرتان تُقفزان، ومكافأة: مسرّعان وعملات
	var mid := 0.5 * (s0 + s1)
	_pit(mid - 14.0, mid - 9.5, 1 << hc)
	_pit(mid + 8.0, mid + 12.5, 1 << hc)
	_coin_arc(mid - 11.7, hx, 9.0, 2.6, 6)
	_coin_arc(mid + 10.2, hx, 9.0, 2.6, 6)
	_pad(mid - 2.0, hx)
	_pad(s1 - 30.0, hx)
	if s1 - s0 > 100.0:      # خارج المنعطف أطول: مسرّع إضافي يعوضه
		_pad(s0 + 28.0, hx)


## منصة إطلاق: الطريق يرتفع 1.3 م ثم فجوة كاملة العرض، والهبوط أخفض بمقدار drop.
func _launch(s: float, g1: float, drop: float, v := 14.0) -> void:
	if common_off.is_empty():
		common_off = [[0.0, 0.0]]
	var c: float = common_off[common_off.size() - 1][1]
	common_off.append_array([[s - 6.0, c], [s + 3.0, c + 1.3], [g1 - 1.5, c - drop]])
	_pit(s + 3.0, g1, 7)
	launches.append({"s": s + 1.5, "v": v, "g1": g1})
	for x in COLX:
		pads.append({"s": s, "x": x, "used": false, "ramp": true})
	for k in range(9):       # قوس عملات على مسار الطيران (نسبةً لسطح الطريق المتغير تحته)
		var q := float(k) / 8.0
		var cs := lerpf(s + 5.0, g1 - 1.0, q)
		coins.append(Vector3(cs, 0.0, c + 2.4 + sin(q * PI) * 2.6 - (drop + 1.3) * q - _keys_value(common_off, cs)))


## وادي الشلالات (layout 4)
func _layout_valley() -> void:
	has_heights = true
	var M: float = COLX[1]
	var R: float = COLX[2]
	var L: float = COLX[0]
	# 1) الغابة العملاقة 0-214: منعطفان مائلان نزولًا
	_coin_line(30, 50, M)
	_crate(72, R)
	_crate(72, M)
	_coin_line(78, 90, R, 0.9, 3.5)
	_log(102, -2.0, 6.0)
	_coin_line(94, 114, L, 0.9, 3.5)
	_crate(128, M, 2)
	_coin_arc(128, M, 8.0, 3.0, 5)
	_vine(150, -6.0, 6.0)
	_coin_line(156, 174, L, 0.9, 3.5)
	_roller(186, 0.0, 3.4, 1.5, 0.0)
	_launch(216, 231, 0.4)
	# 2) جسر الشلالات حتى 330
	canyon.append([219.0, 330.0])
	_pit(246.0, 249.5, 3)
	_coin_line(240, 254, R, 0.9, 3.5)
	_pit(262.0, 265.5, 6)
	_coin_line(258, 270, L, 0.9, 3.5)
	_crate(280, M)
	_coin_line(294, 314, M, 0.9, 3.5)
	_pit(320.0, 323.5, 5)
	# 3) اللولب حول الشجرة العملاقة 338-556
	_crate(362, R)
	_crate(362, M)
	_coin_line(354, 372, L, 0.9, 3.5)
	_log(384, -2.0, 6.0)
	_pad(400, L)
	_pit(414.0, 418.0, 6)
	_coin_line(406, 424, L, 0.9, 3.5)
	_hammers(438, 0.0)
	_crate(458, L)
	_crate(458, M)
	_coin_line(450, 468, R, 0.9, 3.5)
	_pit(476.0, 480.0, 3)
	_vine(498, -6.0, 6.0)
	_roller(518, 0.0, 3.4, 1.6, 0.6)
	_coin_line(526, 546, L, 0.9, 3.5)
	# 4) قمم الأشجار 556-706: ثلاث قفزات متتالية نزولًا
	_coin_line(566, 580, M, 0.9, 3.5)
	_crate(586, L)
	_crate(586, R)
	_launch(606, 621, 2.5)
	_crate(636, M)
	_launch(650, 666, 3.0)
	_pit(679.0, 682.5, 5)
	_launch(694, 709, 1.0)
	# 5) طريق الجرف 722-866 (العلوي يسار) حول منعطف كامل
	_ledge("A", 722.0, 866.0, -1, 4.6)
	_crate(744, M)
	_log(760, -1.8, 2.0)
	_coin_line(752, 770, R, 0.9, 3.5)
	_roller(782, 2.0, 2.4, 1.5, 0.0)
	_vine(802, -2.0, 6.0)
	_coin_line(790, 816, M, 0.9, 4.0)
	_crate(824, R, 2)
	_log(844, -2.0, 2.0)
	# 6) الكهف المتعرج 880-990
	for c in range(3):
		tunnels.append({"s0": 896.0, "s1": 942.0, "col": c, "height": 8.2, "cave": true})
	_pad(873, M)
	_coin_line(886, 902, M, 0.9, 3.5)
	_hammers(910, 0.0)
	_crate(926, L)
	_crate(926, M)
	_coin_line(918, 934, R, 0.9, 3.5)
	_log(941, -6.0, 2.0)
	_hammers(956, 1.2)
	_coin_line(966, 986, L, 0.9, 3.5)
	# 7) المنحدر المائي 1000-1149 ثم قفزة إلى النهر
	_coin_line(1002, 1016, L, 0.9, 3.5)
	_roller(1048, 0.0, 3.4, 1.5, 0.0)
	_pad(1040, R)
	_log(1064, -6.0, 1.0)
	_crate(1082, R)
	_crate(1082, M)
	_coin_line(1074, 1092, L, 0.9, 3.5)
	_roller(1104, 0.0, 3.4, 1.7, 1.4)
	_vine(1124, -6.0, 6.0)
	_launch(1146, 1163, 2.5)
	# 8) منصات النهر حتى 1232
	canyon.append([1149.0, 1232.0])
	for ps in [1178.0, 1196.0, 1215.0]:
		_pit(ps, ps + 4.0, 7)
		_coin_arc(ps + 2.0, M, 9.0, 2.7, 5)
	# 9) الأطلال 1240-1320 مع ممشى علوي يمين
	_ledge("B", 1240.0, 1320.0, 1, 3.8)
	_crate(1254, M)
	_log(1268, -6.0, -1.0)
	_coin_line(1258, 1278, M, 0.9, 3.5)
	_vine(1284, -6.0, 2.0)
	_crate(1302, L)
	# 10) القفزة الكبرى ثم الخط الأخير
	_pad(1327, M)
	_launch(1342, 1364, 5.0, 15.5)
	common_off.append([LENGTH + 40.0, common_off[common_off.size() - 1][1]])
	_pad(1378, M)
	_coin_line(1386, 1424, M, 0.9, 3.0)


func _br_launch(k: int, l: float, g1: float, v := 13.0) -> void:
	(branches[k].common as Array).append_array([[l - 6.0, 0.0], [l + 3.0, 1.3], [g1 - 1.5, 0.0]])
	var s := br_s(k, l)
	_pit(s + 3.0, br_s(k, g1), 7)
	launches.append({"s": s + 1.5, "v": v, "g1": br_s(k, g1)})
	for x in [-2.1, 2.1]:
		pads.append({"s": s, "x": x, "used": false, "ramp": true})
	for i in range(7):
		var q := float(i) / 6.0
		var l2 := lerpf(l + 5.0, g1 - 1.0, q)
		coins.append(Vector3(br_s(k, l2), 0.0, 2.3 + sin(q * PI) * 2.4 - 1.3 * q - _keys_value(branches[k].common, l2)))


## محتوى الطرق البديلة. المواضع محلية (متر من المفترق).
func _layout_branches() -> void:
	for s in [168.0, 298.0, 428.0, 541.0, 716.0, 856.0, 973.0, 1092.0, 1235.0, 1330.0, 1374.0]:
		for x in [-4.2, -1.4, 1.4, 4.2]:
			boxes.append({"s": s, "x": x})
	for q in [[0, 108.0], [0, 148.0], [1, 112.0], [2, 72.0], [3, 110.0]]:
		for x in [-2.6, 0.0, 2.6]:
			boxes.append({"s": br_s(q[0], q[1]), "x": x})
	# أ) وادي الفطر: ممر غابة ضيق وقفزتان فوق جدولين
	var a := br_s(0, 0.0)
	_coin_line(a + 44, a + 58, 0.0, 0.9, 3.5)
	_crate(a + 66, -2.6)
	_crate(a + 66, 0.0)
	_br_launch(0, 86.0, 99.0)
	_log(a + 118, -4.4, 1.0)
	_coin_line(a + 112, a + 126, 2.8, 0.9, 3.5)
	_roller(a + 138, 0.0, 2.2, 1.7, 0.4)
	_br_launch(0, 160.0, 174.0)
	_crate(a + 192, 2.6)
	_crate(a + 192, 0.0)
	_vine(a + 208, -4.4, 4.4)
	_coin_line(a + 214, a + 232, 0.0, 0.9, 3.5)
	# ب) درب الجبل: أقصر بكثير من اللولب لكنه صعود شاق يبطئ الجميع
	var b := br_s(1, 0.0)
	branches[1]["mul"] = 0.77
	_coin_line(b + 36, b + 50, 0.0, 0.9, 3.5)
	_roller(b + 62, 0.0, 2.2, 1.6, 0.0)
	_log(b + 80, -1.0, 4.4)
	_roller(b + 98, 0.0, 2.2, 1.9, 1.3)
	_coin_line(b + 104, b + 118, -2.6, 0.9, 3.5)
	_br_launch(1, 132.0, 145.0)
	_crate(b + 160, -2.6)
	_crate(b + 160, 0.0)
	_vine(b + 176, -4.4, 4.4)
	# ج) المرج المشمس: أطول من الكهف لكنه مفتوح وفيه مسرّعان
	var c := br_s(2, 0.0)
	branches[2]["mul"] = 1.07       # أرض معشبة صلبة ومنحدرة
	_pad(c + 34, 0.0)
	_coin_line(c + 38, c + 54, 1.5, 0.9, 3.5)
	_crate(c + 62, 2.6)
	_roller(c + 80, 0.0, 2.2, 1.5, 0.8)
	_pad(c + 94, 0.0)
	_log(c + 112, -4.4, 0.6)
	_coin_line(c + 104, c + 118, 2.6, 0.9, 3.5)
	# د) جسر المغامرين: خط شبه مستقيم فوق المنحدر، ضيق ومليء بالفجوات
	var e := br_s(3, 0.0)
	branches[3]["mul"] = 0.95       # ألواح مهتزة
	_pit(e + 50, e + 53.5, 7)
	_coin_arc(e + 51.7, 0.0, 9.0, 2.7, 5)
	_pit(e + 68, e + 72, 3)
	_coin_line(e + 62, e + 74, 3.0, 0.9, 3.5)
	_br_launch(3, 88.0, 102.0)
	_vine(e + 118, -4.4, 4.4)
	_pit(e + 132, e + 135.5, 7)
	_coin_arc(e + 133.7, 0.0, 9.0, 2.7, 5)
	_br_launch(3, 148.0, 161.0)
	if gold >= 0:
		var g := br_s(gold, 0.0)
		branches[gold]["mul"] += 0.05
		var ls: Array = [[44.0, 128.0, 204.0], [54.0, 122.0, 152.0], [72.0, 104.0, 122.0], [60.0, 110.0, 126.0]][gold]
		for l in ls:
			_pad(g + float(l), 0.0)
			for x in [-1.6, 1.6]:
				_coin_line(g + float(l) + 3.0, g + float(l) + 9.0, x, 0.9, 2.0)


## أصغر فجوة بين خطرين متتاليين (حفر/عقبات) بعد ترتيبهما على المحور s، وآخر خطر.
func hazard_stats() -> Dictionary:
	var ss: Array = []
	for p in pits:
		if p.s0 < BR:
			ss.append(float(p.s0))
	for o in obstacles:
		if o.type == "hammer" or o.type == "log" or o.type == "vine" or o.type == "crate" or o.type == "roller":
			if o.s >= BR:
				continue
			ss.append(float(o.s))
	ss.sort()
	var mn := 1e9
	for i in range(1, ss.size()):
		if ss[i] - ss[i - 1] > 0.5:
			mn = minf(mn, ss[i] - ss[i - 1])
	var maxpit := 0.0
	for p in pits:
		maxpit = maxf(maxpit, float(p.s1) - float(p.s0))
	return {"min_gap": mn, "last": ss[ss.size() - 1], "max_pit": maxpit}
