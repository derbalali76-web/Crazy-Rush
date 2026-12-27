class_name Extras
extends RefCounted
## آثار الركض والتعابير: قوائم مشتركة بين كل الشخصيات. الخانة 0 مجانية دائمًا.

## الاسم، السعر، لونا الشريط، شكل الحبيبات، النمط (0 سادة، 1 قوس قزح، 2 لهب، 3 متعرج)
const TRAILS := [
	{"name": "بلا أثر", "price": 0},
	{"name": "غبار النجوم", "price": 1500, "a": Color("ffe45a"), "b": Color("ff9a1a"), "p": "star", "mode": 0},
	{"name": "فقاعات", "price": 1500, "a": Color("9af0ff"), "b": Color("3a9aff"), "p": "bubble", "mode": 0},
	{"name": "قلوب", "price": 1800, "a": Color("ff9ad0"), "b": Color("ff3a7a"), "p": "heart", "mode": 0},
	{"name": "رقاقات الثلج", "price": 2000, "a": Color("f0fcff"), "b": Color("5ac8ff"), "p": "snow", "mode": 0},
	{"name": "لهب", "price": 2200, "a": Color("ffe04a"), "b": Color("ff3a0a"), "p": "flame", "mode": 2},
	{"name": "قوس قزح", "price": 2600, "a": Color("ffffff"), "b": Color("ffffff"), "p": "star", "mode": 1},
	{"name": "برق نيون", "price": 3000, "a": Color("8affff"), "b": Color("a03aff"), "p": "bolt", "mode": 3},
]
const EMOTES := [
	{"name": "حركته الخاصة", "price": 0, "len": 2.6},
	{"name": "تلويح", "price": 800, "len": 2.2},
	{"name": "تصفيق", "price": 1000, "len": 2.2},
	{"name": "ضحكة", "price": 1200, "len": 2.4},
	{"name": "رقصة النصر", "price": 1600, "len": 3.2},
	{"name": "لفة البطل", "price": 1800, "len": 2.4},
	{"name": "موجة الذراعين", "price": 1800, "len": 3.0},
	{"name": "شقلبة خلفية", "price": 2400, "len": 2.2},
]


static func list(kind: String) -> Array:
	return TRAILS if kind == "trail" else EMOTES


static func label(kind: String, k: int) -> String:
	return Loc.t(str(list(kind)[k].name))


static func icon(kind: String, k: int) -> Texture2D:
	return load("res://assets/ui/trails/%d.webp" % k) if kind == "trail" else null      # صور التعابير تُلتقط من الشخصية نفسها في المتجر


static func emote_len(k: int) -> float:
	return float(EMOTES[clampi(k, 0, EMOTES.size() - 1)].len)
