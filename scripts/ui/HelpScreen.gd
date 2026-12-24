class_name HelpScreen
extends ScreenBase
## شاشة «المساعدة»: صورة بلا نصوص + نصوص حقيقية بلغة اللعبة.


func _init() -> void:
	bg_path = "res://assets/ui/c_help.webp"


func _build() -> void:
	topbar(Rect2(1439, 28, 54, 36), Rect2(1693, 29, 54, 35), Rect2(1750, 0, 113, 100))
	txt(Loc.t("المساعدة"), Rect2(660, 14, 480, 82), 64, Color.WHITE, Color("2a0a4a"), 9)
	var cards := [
		[Rect2(165, 190, 355, 70), "القدرة الخاصة"],
		[Rect2(568, 190, 347, 70), "اللكمة"],
		[Rect2(962, 190, 343, 70), "للأعلى قفز، للأسفل انزلاق"],
		[Rect2(1355, 190, 345, 70), ["المس يمين الشاشة أو يسارها", "حرّك إبهامك الأيسر", "أمل الهاتف للتوجيه"][Settings.control]],
	]
	for c in cards:
		txt(Loc.t(c[1]), c[0], 46, Color.WHITE, Color("0a1a5a"), 8)
	txt(Loc.t("فهمت"), Rect2(700, 726, 460, 100), 66, Color.WHITE, Color("0b4a12"), 8)
	hit(Rect2(635, 722, 605, 108), _close)
	# إعادة السباق التدريبي في أي وقت
	var r := Rect2(1330, 734, 400, 84)
	box(r, Color("2f6fe8"), Color.WHITE, 40, 4)
	txt(Loc.t("السباق التدريبي"), r, 40, Color.WHITE, Color("0a1a5a"), 7)
	hit(r, _train)


func _train() -> void:
	Settings.tutorial_done = false
	Settings.save_settings()
	var main := get_tree().current_scene
	if main.has_method("_start_race"):
		main._start_race()
