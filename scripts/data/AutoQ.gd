class_name AutoQ
extends RefCounted
## الجودة تلقائية بالكامل: اللعبة تقيس الهاتف أثناء السباق وتجد أوضح صورة يلحق بها، ولا يُسأل اللاعب عن شيء.
## الترتيب: 60 إطارًا بصورة واضحة أولًا؛ فإن لم تكفِ 60 إلا بصورة ضبابية فـ30 ثابتة بصورة حادة.
## أثناء السباق تتحرك الدقة وحدها (وتنزل المؤثرات عند الضرورة)، والمؤثرات لا ترتفع إلا بين سباقين لأن تجهيزها يُحدث وقفة.

const WINDOW := 1.2                          # ثواني كل قياس
const MIN_L := [400.0, 540.0, 620.0]         # أقل أسطر مقبولة لكل جودة عند 60
const MAX_L := [800.0, 900.0, 1080.0]
const FLOOR := 320.0                         # الحد الأخير لهاتف لا يلحق حتى بـ30
const FIXED := 0.35                          # جزء من زمن الإطار لا يتعلق بعدد النقاط

var s: Object                # الإعدادات: quality, slow, fps_cap, px, qmax, tries60, clean, climb
var screen := 720.0          # أسطر الشاشة
var bad := 0
var calm := 0
var since_up := 99
var prev := 0.0              # الدقة قبل آخر رفع
var ceiling := 1e9           # دقة جُرّبت في هذا السباق ولم يلحق بها الهاتف
var drop := []               # [الدقة قبل الخفض، زمن الإطار]: خفض لم ينفع يعني أن العائق ليس النقاط
var late_race := false
var stuck := false
var proven := false          # ركض مرتاحًا بهذه الدرجة قبل هذا السباق


func _init(settings: Object, lines: float) -> void:
	s = settings
	proven = s.clean > 0
	screen = maxf(lines, 240.0)
	s.px = clampf(s.px, minf(FLOOR, screen), top())


func top() -> float:
	return minf(MAX_L[s.quality], screen)


func low() -> float:
	return minf(FLOOR if s.fps_cap == 30 else MIN_L[s.quality], screen)


func goal() -> float:
	return 33.4 if s.fps_cap == 30 else 16.7


## ms متوسط زمن الإطار في النافذة بلا الوقفات العابرة، p90 أبطأ عُشر. يعيد ما تغيّر: "" أو res أو quality أو slow أو cap.
func window(ms: float, p90: float) -> String:
	var g := goal()
	since_up += 1
	if ms <= g * 1.09:
		bad = 0
		drop = []
		calm = calm + 1 if ms <= g * 1.05 and p90 <= g * 1.2 else 0
		if calm < 3:
			return ""
		var up := minf(minf(s.px * 1.1, top()), ceiling * 0.96)
		if up < s.px * 1.02:
			return ""
		calm = 0
		since_up = 0
		prev = s.px
		s.px = up
		return "res"
	calm = 0
	if since_up <= 2 and prev > 0.0:      # الرفع الأخير زاد عن طاقته: نعود ولا نعيد المحاولة في هذا السباق
		ceiling = s.px
		s.px = prev
		prev = 0.0
		bad = 0
		return "res"
	late_race = true      # محاولة رفع لم تنجح (أعلاه) ليست تعثرًا
	if stuck and ms < g * 1.45:      # المعالج هو العائق ولا شيء بقي ليُخفَّف
		return ""
	bad += 1
	if bad < (4 if proven else 2):      # هاتف أثبت أنه يلحق بهذه الصورة: وقفة ثانيتين (إشعار، تحميل) لا تُسقطها
		return ""
	bad = 0
	if not drop.is_empty() and ms > drop[1] * 0.95:      # نقاط أقل ولم يتحسن شيء: نعيد الوضوح ونخفف العمل نفسه
		s.px = drop[0]
		drop = []
		var st := _lever(ms)
		if st == "":
			stuck = true
			return "res"
		return st
	drop = []
	var f := clampf((g * 0.93 / ms - FIXED) / (1.0 - FIXED), 0.30, 0.92)
	var want: float = s.px * sqrt(f)
	if want < low() and s.px > low() * 1.06 and ms < g * 1.45:
		want = low()
	if want >= low():
		drop = [s.px, ms] if want < s.px * 0.9 else []
		s.px = want
		return "res"
	return _lever(ms)


func _lever(ms: float) -> String:
	if s.quality > 0:
		s.quality = 0 if ms > goal() * 1.9 else s.quality - 1
		if s.quality < s.qmax and not proven:      # لم يرتح في هذه الدرجة قط: ينتظر أطول قبل إعادة تجربتها
			s.climb = mini(s.climb * 2, 16)
		s.qmax = s.quality
		s.clean = 0
		s.px = clampf(s.px, low(), top())
		return "quality"
	if not s.slow:
		s.slow = true
		s.px = clampf(s.px, low(), top())
		return "slow"
	if s.fps_cap != 30:
		if ms < goal() * 1.3:      # 47 إطارًا فأكثر أفضل من تثبيتها على 30
			return ""
		s.fps_cap = 30
		s.px = clampf(s.px * 1.25, low(), top())      # ضعف الوقت لكل إطار: صورة أوضح
		return "cap"
	if s.px > low() * 1.03:
		s.px = maxf(s.px * 0.85, low())
		return "res"
	return ""


## نهاية السباق: من ركض مرتاحًا بأوضح صورة يصعد درجة في السباق القادم. درجة فشلت من قبل تُعاد بعد سباقات مرتاحة،
## فقد يكون الفشل عابرًا: كانت تُحذف إلى الأبد فيبقى هاتف قوي على أدنى صورة.
func finish() -> bool:
	if late_race:
		s.clean = 0
		return false
	s.clean = mini(s.clean + 1, 99)
	if s.px < top() * 0.97:
		return false
	if s.fps_cap == 30:
		if s.tries60 <= 0:
			return false
		s.tries60 -= 1
		s.fps_cap = 0
		s.px = clampf(s.px * 0.7, low(), top())
		return true
	if s.slow:
		if s.tries60 <= 0:
			return false
		s.tries60 -= 1
		s.slow = false
		return true
	if s.quality >= s.qmax and s.qmax < 2 and s.clean >= s.climb:
		s.qmax += 1
	if s.quality < mini(s.qmax, 2):
		s.clean = 0
		s.quality += 1
		s.px = clampf(s.px * 0.8, low(), top())
		return true
	return false


## أول تشغيل: بداية آمنة حسب الهاتف، والقياس يتكفل بالباقي. [الجودة، بطيء، الأسطر]
static func start(weak: bool, very_weak: bool, strong: bool) -> Array:
	if weak:
		return [0, very_weak, 440.0 if very_weak else 500.0]
	return [2, false, 680.0] if strong else [1, false, 640.0]


static func strong_gpu(n: String) -> bool:
	n = n.to_lower()
	if "adreno" in n:
		var d := ""
		for ch in n:
			if ch >= "0" and ch <= "9":
				d += ch
		return int(d) >= 640 and int(d) < 1000
	for k in ["mali-g71", "mali-g72", "mali-g76", "mali-g77", "mali-g78", "mali-g61", "mali-g71", "immortalis", "xclipse"]:
		if k in n and not "mc2" in n:
			return true
	return false
