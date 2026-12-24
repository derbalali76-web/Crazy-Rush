class_name RunnerInput
extends RefCounted
## مدخلات اللاعب. steer مستمر (-1..1)، والباقي أحداث لحظية يستهلكها Runner.

var steer := 0.0
var jump := false
var slide := false
var punch := false
var special := false
var item := false
var route := 0                 # لمسة على لافتة المفترق: إلى المسار الخارجي على تلك الجهة مباشرة
var swipe := 0                 # سحبة أفقية سريعة: -1 يسار، +1 يمين (اختيار الطريق عند المفترق)


var drag := 0.0                # إزاحة الإصبع أفقيًا منذ الخطوة السابقة، بوحدة «مسار» (1 = من الوسط إلى الجانب)


var hold := 0.0                # توجيه بالضغط أو العصا أو الإمالة: -1..1 ما دام الإصبع على الشاشة (لا يُمسح كل خطوة)
var hold_tap := false          # النقرة القصيرة تنقله خطوة كاملة
var hold_cut := false          # تحولت اللمسة إلى قفز أو انزلاق: ألغِ خطوة النقرة


func clear_events() -> void:
	hold_cut = false
	jump = false
	slide = false
	punch = false
	special = false
	swipe = 0
	route = 0
	drag = 0.0
