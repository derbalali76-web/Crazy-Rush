class_name AboutScreen
extends ScreenBase

const PRIVACY := "https://github.com/derbalali76-web/Crazy-Rush/blob/main/PRIVACY.md"
## شاشة «حول اللعبة».


func _init() -> void:
	bg_path = "res://assets/ui/c_about.webp"


func _build() -> void:
	topbar(Rect2(1419, 27, 55, 37), Rect2(1669, 28, 55, 36), Rect2(1745, 0, 118, 100))
	txt(Loc.t("حول اللعبة"), Rect2(640, 20, 520, 70), 52, Color.WHITE, Color("5a2a00"), 8)
	txt("%s \u2066%s\u2069" % [Loc.t("الإصدار"), ProjectSettings.get_setting("application/config/version", "1.0")], Rect2(715, 338, 425, 62), 38, Color.WHITE, Color("0a1a5a"), 6)
	txt(Loc.t("لعبة سباق مجانية للجميع"), Rect2(728, 414, 400, 52), 28, Color("ffe45a"), Color("0a1a5a"), 5)
	txt(Loc.t("رجوع"), Rect2(700, 725, 360, 90), 56, Color.WHITE, Color("5a0a10"), 8)
	box(Rect2(1290, 728, 420, 78), Color(0.03, 0.12, 0.45, 0.92), Color("5ad0ff"), 39, 4)
	txt(Loc.t("سياسة الخصوصية"), Rect2(1290, 728, 420, 78), 34, Color.WHITE, Color("0a1a5a"), 6)
	hit(Rect2(1280, 712, 440, 110), func(): OS.shell_open(PRIVACY))
	hit(Rect2(605, 705, 590, 120), _close)
