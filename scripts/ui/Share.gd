class_name Share
extends RefCounted
## مشاركة نص بقائمة أندرويد، والدعوات التي تفتح اللعبة برابط، وتقرير الأداء.

const LINK := "https://crazy-rush-rooms.derbalali76.workers.dev/r/%s"


## تعيد true إن فُتحت قائمة المشاركة، وإلا فالنص نُسخ فقط.
static func text(t: String) -> bool:
	DisplayServer.clipboard_set(t)
	var rt := _runtime()
	if rt == null:
		return false
	var cls: Object = JavaClassWrapper.wrap("android.content.Intent")
	var it: Object = cls.Intent()
	it.setAction("android.intent.action.SEND")
	it.setType("text/plain")
	it.putExtra("android.intent.extra.TEXT", t)
	rt.getActivity().startActivity(cls.createChooser(it, "Crazy Rush"))
	return JavaClassWrapper.get_exception() == null


static func _runtime() -> Object:
	return Engine.get_singleton("AndroidRuntime") if Engine.has_singleton("AndroidRuntime") else null


## رمز الغرفة إن فُتحت اللعبة من رابط دعوة. يُقرأ مرة واحدة.
static func invite() -> String:
	var rt := _runtime()
	if rt == null:
		return ""
	var act: Object = rt.getActivity()
	var it: Object = act.getIntent() if act else null
	if it == null:
		return ""
	var d: Variant = it.getDataString()
	if JavaClassWrapper.get_exception() != null or d == null or str(d) == "":
		return ""
	var c := code_of(str(d))
	it.setAction("android.intent.action.MAIN")      # حتى لا يعود إلى الغرفة كلما رجع إلى اللعبة
	it.setData(null)
	JavaClassWrapper.get_exception()
	return c


## crazyrush://room/12345
static func code_of(url: String) -> String:
	if not url.begins_with("crazyrush://room/"):
		return ""
	var c := url.trim_prefix("crazyrush://room/").left(5)
	return c if c.length() == 5 and c.is_valid_int() and int(c) >= 10000 else ""


static func report() -> String:
	var mem := OS.get_memory_info()
	var out := ["Crazy Rush %s" % ProjectSettings.get_setting("application/config/version"),
		"%s | %s %s" % [OS.get_model_name(), OS.get_name(), OS.get_version()],
		"%s | %d cores | RAM %.1f GB" % [RenderingServer.get_video_adapter_name(), OS.get_processor_count(), float(mem.get("physical", 0)) / 1073741824.0],
		"%dx%d @%.0f Hz | q%d%s res %.2f cap%d" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y, DisplayServer.screen_get_refresh_rate(), Settings.quality, " slow" if Settings.slow else "", Settings.res_k, Settings.fps_cap]]
	for r in Settings.perf_log:
		out.append("%s: %d fps, p95 %d ms (%s)" % r)
	return "\n".join(out)
