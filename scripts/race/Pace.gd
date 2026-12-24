class_name Pace
extends RefCounted
## إيقاع السباق: يبدأ أهدأ ثم يتصاعد بالتساوي للجميع حتى ذروته. المحاكاة نفسها لا تتغير، بل سرعة مرور زمنها،
## فتبقى القفزات والمسافات والتوازن كما هي. الصيغ مغلقة كي تحسبها كل الهواتف بالنتيجة نفسها في سباق الأصدقاء.

const CURVE := [[0.62, 0.74], [0.75, 0.90], [0.88, 1.02]]      # هادئة، متوسطة، سريعة: [البداية، الذروة]
const RISE := 60.0             # ثوانٍ حقيقية من «انطلق!» حتى الذروة

var a := 0.8
var b := 0.96


func _init(k := 1) -> void:
	a = CURVE[clampi(k, 0, 2)][0]
	b = CURVE[clampi(k, 0, 2)][1]


## سرعة مرور الزمن بعد tau ثانية حقيقية من الانطلاق.
func at(tau: float) -> float:
	return lerpf(a, b, clampf(tau / RISE, 0.0, 1.0))


## زمن حقيقي -> زمن المحاكاة
func sim(tau: float) -> float:
	if tau <= RISE:
		return a * tau + (b - a) * tau * tau / (2.0 * RISE)
	return (a + b) * 0.5 * RISE + b * (tau - RISE)


## زمن المحاكاة -> زمن حقيقي يراه اللاعب
func real(t: float) -> float:
	var top := (a + b) * 0.5 * RISE
	if t >= top:
		return RISE + (t - top) / b
	var q := (b - a) / (2.0 * RISE)
	return t / a if q < 0.00001 else (sqrt(a * a + 4.0 * q * maxf(t, 0.0)) - a) / (2.0 * q)
