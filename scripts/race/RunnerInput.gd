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


func clear_events() -> void:
	jump = false
	slide = false
	punch = false
	special = false
	swipe = 0
	route = 0
	drag = 0.0
