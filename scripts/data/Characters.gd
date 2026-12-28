class_name Characters
extends RefCounted
## سجلّ الشخصيات (12). كل شخصية: اسم كامل، اسم قصير، صورة عرض، وجه دائري، وهل يمكن اللعب بها.
## «playable» = لها نموذج ثلاثي الأبعاد وقدرة داخل السباق. الاثنتا عشرة كلها قابلة للعب.

const LIST := {
	"fox": {"name": "فوكسي الثعلب", "short": "فوكسي", "playable": true},
	"bombo": {"name": "بومبو الملاكم", "short": "بومبو", "playable": true},
	"ziko": {"name": "زيكو النينجا", "short": "زيكو", "playable": true},
	"robo": {"name": "روبو الروبوت", "short": "روبو", "playable": true},
	"lulu": {"name": "لولو الساحرة", "short": "لولو", "playable": true},
	"dino": {"name": "دينو الديناصور", "short": "دينو", "playable": true},
	"bibo": {"name": "بيبو الأرنب", "short": "بيبو", "playable": true},
	"batboot": {"name": "بطبوط القبطان", "short": "بطبوط", "playable": true},
	"kung": {"name": "كونغ الباندا", "short": "كونغ", "playable": true},
	"sosu": {"name": "سوسو العنقاء", "short": "سوسو", "playable": true},
	"zain": {"name": "زين البرق", "short": "زين", "playable": true},
	"arthur": {"name": "آرثر ملك الجليد", "short": "آرثر", "playable": true},
}
## قدرة كل شخصية (من ملف التصميم): عنوان + وصف قصير
const ABILITY := {
	"fox": ["الخدعة الوهمية", "ترك نسخة وهمية تربك المنافسين مع اندفاع سريع"],
	"bombo": ["اللكمة الخارقة", "لكمة قوية تدفع الخصم بعيدًا"],
	"ziko": ["اندفاع النينجا", "اندفاع قصير سريع للمراوغة"],
	"robo": ["القفزة الصاروخية", "قفزة صاروخية فوق العقبات"],
	"lulu": ["الفخ السحري", "فخ سحري يجعل الأرض زلقة خلفها"],
	"dino": ["الدوسة الأرضية", "دوسة قوية تُبطئ المنافسين القريبين"],
	"bibo": ["قفزة الأرنب", "وثبتان متتاليتان: قصيرة ثم أعلى وأبعد"],
	"batboot": ["الانزلاق الصاروخي", "انزلاق سريع مع مقاومة مؤقتة للدفع"],
	"kung": ["الدفاع المضاد", "يصد الضربة ويردّ الدفع على الخصم"],
	"sosu": ["الاندفاع الناري", "اندفاع ناري قصير"],
	"zain": ["التحول البرقي", "تحول برقي قصير يتجاوز عوائق محددة"],
	"arthur": ["العاصفة الجليدية", "عاصفة جليدية تُبطئ المنافسين القريبين"],
}
## الأسطورية الأربع أعلى قليلًا: نقطة سرعة (+1%) وقدرة تُشحن أسرع 10% (Runner.LEGEND_POWER).
## [السرعة، التسارع، التحكم، القوة] من 6. السرعة المعروضة تطابق السرعة الفعلية (اختبار آلي)؛ من سرعته أقل تعوّضه قدرته وميزته.
const STATS := {
	"fox": [4, 5, 5, 5],
	"bombo": [6, 4, 5, 6],
	"ziko": [4, 6, 6, 3],
	"robo": [6, 4, 4, 6],
	"lulu": [5, 5, 6, 5],
	"dino": [5, 5, 5, 6],
	"bibo": [5, 5, 6, 4],
	"batboot": [5, 4, 5, 5],
	"kung": [5, 4, 6, 6],
	"sosu": [5, 6, 4, 6],
	"zain": [6, 6, 4, 5],
	"arthur": [6, 3, 5, 6],
}
## الميزة الدائمة: تعوّض نقطة ضعف الشخصية (تعمل وحدها بلا زر).
const TRAIT := {
	"fox": ["جاذب العملات", "يلتقط العملات من بعيد فتزيد سرعته أسرع"],
	"bombo": ["جسد صلب", "ينهض من التعثر في نصف الوقت"],
	"ziko": ["خفة الظل", "المرور قرب العوائق يعطيه دفعة أقوى"],
	"robo": ["محركات إضافية", "منصات السرعة تدفعه مدة أطول"],
	"lulu": ["ركوب الريح", "السحب الهوائي خلف الخصم يكتمل أسرع ويدوم أطول"],
	"dino": ["محطم الصناديق", "يكسر الصناديق دون أن يتعثر"],
	"bibo": ["نوابض", "كل قفزة فوق حفرة تعطيه دفعة سرعة"],
	"batboot": ["ابن البحر", "أسرع على الماء ويعود من السقوط بسرعة"],
	"kung": ["تركيز الباندا", "كلما طال ركضه دون تعثر زادت سرعته"],
	"sosu": ["نهوض العنقاء", "بعد التعثر أو السقوط ينطلق بدفعة نارية"],
	"zain": ["شحن بالعملات", "كل عملة تسرّع شحن قدرته"],
	"arthur": ["درع الجليد", "يصد أول ضربة أو تعثر ثم يتجدد الدرع"],
}
const DEFAULT := "fox"
## من يمكن أن يظهر منافسًا
const ROSTER := ["bombo", "ziko", "robo", "lulu", "dino", "bibo", "batboot", "kung", "sosu", "zain", "arthur", "fox"]


## منافسو السباق: n شخصيات مختلفة ليس بينها اللاعب. seed_v < 0 يعطي أول القائمة (ثابت للاختبار)، وإلا خلط عشوائي.
static func rivals_for(player_id: String, n: int, seed_v := -1) -> Array:
	var out: Array = ROSTER.duplicate()
	out.erase(player_id)
	if seed_v >= 0:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_v
		for i in range(out.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = out[i]
			out[i] = out[j]
			out[j] = tmp
	return out.slice(0, n)


static func get_def(id: String) -> Dictionary:
	return LIST.get(id, LIST[DEFAULT])


static func portrait(id: String) -> Texture2D:
	if id == "fox" or not LIST.has(id):      # صورة فوكسي الكاملة وهو يركض كبقية الأبطال
		return load("res://assets/characters/fox_menu.png") as Texture2D
	return load("res://assets/characters/%s_portrait.png" % (id if LIST.has(id) else DEFAULT)) as Texture2D


## صورة الشخصية بزيّها (الأساسي = الصورة المرسومة).
static func look(id: String, costume := 0) -> Texture2D:
	var p := "res://assets/characters/costumes/%s_%d.webp" % [id, costume]
	return load(p) as Texture2D if costume > 0 and ResourceLoader.exists(p) else portrait(id)


## وجه الشخصية بزيّها للجداول.
static func face(id: String, costume := 0) -> Texture2D:
	if costume <= 0:
		return icon(id)
	var a := AtlasTexture.new()
	a.atlas = look(id, costume)
	a.region = Rect2(76, 14, 206, 206)
	return a


static func icon(id: String) -> Texture2D:
	var p := "res://assets/characters/%s_icon.png" % (id if LIST.has(id) else DEFAULT)
	return load(p) as Texture2D if ResourceLoader.exists(p) else portrait(id)


static func character_name(id: String) -> String:
	return Loc.t(get_def(id).name)


static func short_name(id: String) -> String:
	return Loc.t(get_def(id).short)


static func is_playable(id: String) -> bool:
	return bool(get_def(id).playable)


static func id_from_short(short_name_: String) -> String:
	for k in LIST:
		if LIST[k].short == short_name_ or Loc.t(LIST[k].short) == short_name_:
			return k
	return DEFAULT


static func ability(id: String) -> Array:
	var a: Array = ABILITY.get(id, ABILITY[DEFAULT])
	return [Loc.t(a[0]), Loc.t(a[1])]


static func trait_of(id: String) -> Array:
	var a: Array = TRAIT.get(id, TRAIT[DEFAULT])
	return [Loc.t(a[0]), Loc.t(a[1])]


static func stats(id: String) -> Array:
	return STATS.get(id, STATS[DEFAULT])
