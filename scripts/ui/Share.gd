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


const INVITE := "user://invite.txt"
const INVITE_LIFE := 600.0      # ثوانٍ: دعوة أقدم من ذلك انتهت غرفتها غالبًا


## رمز الغرفة إن ضغط اللاعب رابط دعوة (تكتبه ci/android/InviteActivity.java). يُقرأ مرة واحدة.
static func invite() -> String:
	if not FileAccess.file_exists(INVITE):
		return ""
	var t := FileAccess.get_file_as_string(INVITE).strip_edges().split(" ")
	DirAccess.remove_absolute(INVITE)
	if t.size() != 2 or absf(Time.get_unix_time_from_system() - float(t[1])) > INVITE_LIFE:
		return ""
	return t[0] if t[0].length() == 5 and t[0].is_valid_int() and int(t[0]) >= 10000 else ""


static func report() -> String:
	var mem := OS.get_memory_info()
	var out := ["Crazy Rush %s" % ProjectSettings.get_setting("application/config/version"),
		"%s | %s %s" % [OS.get_model_name(), OS.get_name(), OS.get_version()],
		"%s | %d cores | RAM %.1f GB" % [RenderingServer.get_video_adapter_name(), OS.get_processor_count(), float(mem.get("physical", 0)) / 1073741824.0],
		"%dx%d @%.0f Hz | q%d%s res %.2f cap%d" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y, DisplayServer.screen_get_refresh_rate(), Settings.quality, " slow" if Settings.slow else "", Settings.res_k, Settings.fps_cap]]
	for r in Settings.perf_log:
		out.append("%s: %d fps, p95 %d ms (%s)" % r)
	return "\n".join(out)
