extends RefCounted
## Tiny localisation layer: English + Arabic. Use Tr.t("key") / Tr.t("key", [args]).
## Keys that are missing simply return themselves (so raw text such as "+$12" passes through).

const Save = preload("res://scripts/systems/save.gd")
const X = preload("res://scripts/systems/i18n_extra.gd")
const Lv = preload("res://scripts/core/levels.gd")

static var _font_ar: Font = null

const EN := {
	"menu.tagline": "Build roads. Serve cars. Keep the city moving.",
	"menu.play": "Play", "menu.howto": "How to play", "menu.settings": "Settings", "menu.quit": "Quit",
	"menu.back": "Back",
	"menu.locked": "Finish stage %d to unlock",
	"menu.best": "Best score: %d",
	"tool.road": "Road", "tool.avenue": "Avenue", "tool.signal": "Signal", "tool.round": "Roundabout",
	"tool.bridge": "Bridge", "tool.erase": "Demolish", "tool.bay": "+Bay", "tool.turbo": "Turbo",
	"tool.refund": "refund",
	"tip.signal": "Traffic light for a junction (no crashes)",
	"tip.round": "Roundabout for a junction (no crashes, keeps flowing)",
	"tip.garage": "Build a %s garage (2x2)",
	"type.0": "Repair", "type.1": "Fuel", "type.2": "Charge", "type.3": "Body", "type.4": "Wash", "type.5": "Emergency",
	"short.0": "R", "short.1": "F", "short.2": "C", "short.3": "B", "short.4": "W", "short.5": "+",
	"modal.start": "Start", "modal.paused": "Paused", "modal.resume": "Resume", "modal.restart": "Restart",
	"modal.menu": "Menu", "modal.next": "Next stage", "modal.retry": "Retry",
	"modal.stage_title": "Stage %d: %s", "modal.endless_title": "Endless City",
	"modal.complete": "Stage complete!", "modal.failed": "Stage failed", "modal.gameover": "Game over",
	"modal.stats": "Served: %d    Crashes: %d    Angry: %d\nAverage wait: %.1fs",
	"modal.score": "Score: %d cars served   (best %d)",
	"modal.star2": "2 stars: no crashes and at most 2 angry drivers",
	"modal.star3": "3 stars: no crashes, at most %d angry driver, avg wait <= %ds",
	"set.title": "Settings", "set.language": "Language", "set.sfx": "Sound effects", "set.music": "Music",
	"set.tune": "Tune", "set.tune.0": "Still Lake", "set.tune.1": "Soft Rain", "set.tune.2": "Evening Breeze",
	"set.finger": "Build above my finger", "set.finger_hint": "Places roads a little above your fingertip so it doesn't hide the spot.",
	"set.fps": "Show FPS", "set.reset": "Reset progress", "set.reset_sure": "Tap again to confirm",
	"set.reset_done": "Progress reset", "set.on": "ON", "set.off": "OFF", "set.close": "Close",
	"err.rock": "Rock in the way", "err.water": "Use a Bridge to cross water", "err.money": "Not enough money",
	"err.junction_road": "Place it on a road junction", "err.not_bridge": "Not on a bridge",
	"err.junction_3": "Only on junctions (3+ roads)", "err.bridge_where": "Bridges go over water or on a road",
	"err.bridge_shape": "Bridges go on straight roads or crossings", "err.house": "Houses can't be removed",
	"err.working": "Work in progress here", "err.tap_garage": "Tap a garage", "err.max_bays": "Garage already has max bays",
	"err.max_turbo": "Turbo already maxed", "err.space": "Not enough free space here (needs 2x2)",
	"toast.roadworks": "Roadworks! A street is closed for a while", "toast.newhouse": "A new house is going up!",
	"toast.crash_tip": "Crash! Use a Signal or Roundabout on busy junctions",
	"pop.roadworks": "Roadworks", "pop.newhouse": "Building site", "pop.househome": "House ready", "pop.newgarage": "New garage",
	"pop.angry": "Angry!", "pop.missed": "MISSED! x2", "pop.crash": "CRASH!",
	"lose.acc": "Too many accidents", "lose.angry": "Drivers lost their patience",
	"lose.gridlock": "Gridlock - too many cars on the road", "lose.time": "Time's up",
	"stage.0.name": "Endless City",
	"hud.cap.time": "Time", "hud.cap.served": "Served", "hud.cap.money": "Money", "hud.cap.crash": "Crashes",
	"hud.cap.angry": "Angry", "hud.cap.cars": "On road",
	"help.next": "Next", "help.prev": "Back", "help.done": "Done",
	"set.fx": "Cinematic look", "set.fx_hint": "Lighting, colour grading, swaying trees and moving water. Off by default: turn it on if your device is fast enough.",
	"intro.goal": "Serve %d cars in %d:%02d", "intro.goal_endless": "Survive and serve as many cars as you can",
	"intro.crash": "Lose at %d crashes", "intro.angry": "Lose at %d angry drivers",
	"intro.gridlock": "Lose if more than %d cars clog the roads",
	"weather.rain": "Rain", "weather.fog": "Fog", "weather.night": "Night",
	"card.goal": "Goal: %d cars",
}

const AR := {
	"menu.tagline": "ابنِ الطرق، اخدم السيارات، وأبقِ المدينة تتحرك.",
	"menu.play": "ابدأ اللعب", "menu.howto": "طريقة اللعب", "menu.settings": "الإعدادات", "menu.quit": "خروج",
	"menu.back": "رجوع",
	"menu.locked": "أكمل المرحلة %d لفتحها",
	"menu.best": "أفضل نتيجة: %d",
	"tool.road": "طريق", "tool.avenue": "شارع سريع", "tool.signal": "إشارة", "tool.round": "دوّار",
	"tool.bridge": "جسر", "tool.erase": "هدم", "tool.bay": "+ مكان", "tool.turbo": "تسريع",
	"tool.refund": "استرجاع",
	"tip.signal": "إشارة مرور للتقاطع (بدون حوادث)",
	"tip.round": "دوّار للتقاطع (بدون حوادث ويبقي السير منتظماً)",
	"tip.garage": "ابنِ كراج %s (2×2)",
	"type.0": "صيانة", "type.1": "وقود", "type.2": "شحن", "type.3": "هيكل", "type.4": "غسيل", "type.5": "طوارئ",
	"short.0": "ص", "short.1": "و", "short.2": "ش", "short.3": "هـ", "short.4": "غ", "short.5": "+",
	"modal.start": "ابدأ", "modal.paused": "إيقاف مؤقت", "modal.resume": "متابعة", "modal.restart": "إعادة",
	"modal.menu": "القائمة", "modal.next": "المرحلة التالية", "modal.retry": "حاول مجدداً",
	"modal.stage_title": "المرحلة %d: %s", "modal.endless_title": "مدينة بلا نهاية",
	"modal.complete": "أحسنت! أنهيت المرحلة", "modal.failed": "فشلت المرحلة", "modal.gameover": "انتهت اللعبة",
	"modal.stats": "خُدمت: %d    حوادث: %d    غاضبون: %d\nمتوسط الانتظار: %.1f ث",
	"modal.score": "النتيجة: %d سيارة   (الأفضل %d)",
	"modal.star2": "نجمتان: بدون حوادث وبحد أقصى سائقين غاضبين",
	"modal.star3": "3 نجوم: بدون حوادث، وغاضب واحد كحد أقصى (%d)، ومتوسط انتظار ≤ %d ث",
	"set.title": "الإعدادات", "set.language": "اللغة", "set.sfx": "المؤثرات الصوتية", "set.music": "الموسيقى",
	"set.tune": "النغمة", "set.tune.0": "بحيرة ساكنة", "set.tune.1": "مطر ناعم", "set.tune.2": "نسيم المساء",
	"set.finger": "البناء فوق إصبعي", "set.finger_hint": "يضع الطريق أعلى مكان اللمس قليلاً حتى لا يغطيه إصبعك.",
	"set.fps": "إظهار معدل الإطارات", "set.reset": "مسح التقدم", "set.reset_sure": "اضغط مرة أخرى للتأكيد",
	"set.reset_done": "تم مسح التقدم", "set.on": "مفعّل", "set.off": "متوقف", "set.close": "إغلاق",
	"err.rock": "صخرة تعترض الطريق", "err.water": "استخدم جسراً لعبور الماء", "err.money": "المال لا يكفي",
	"err.junction_road": "ضعها على تقاطع طرق", "err.not_bridge": "لا يمكن وضعها على جسر",
	"err.junction_3": "فقط على التقاطعات (3 طرق أو أكثر)", "err.bridge_where": "الجسور فوق الماء أو على طريق",
	"err.bridge_shape": "الجسور على طرق مستقيمة أو تقاطعات", "err.house": "لا يمكن إزالة البيوت",
	"err.working": "هناك عمل جارٍ هنا", "err.tap_garage": "اضغط على كراج", "err.max_bays": "الكراج وصل للحد الأقصى من الأماكن",
	"err.max_turbo": "التسريع وصل للحد الأقصى", "err.space": "لا توجد مساحة كافية هنا (يحتاج 2×2)",
	"toast.roadworks": "أعمال طرق! أُغلق شارع لفترة", "toast.newhouse": "بدأ بناء بيت جديد!",
	"toast.crash_tip": "حادث! استخدم إشارة أو دوّاراً على التقاطعات المزدحمة",
	"pop.roadworks": "أعمال طرق", "pop.newhouse": "موقع بناء", "pop.househome": "البيت جاهز", "pop.newgarage": "كراج جديد",
	"pop.angry": "غاضب!", "pop.missed": "فاتته! ×2", "pop.crash": "حادث!",
	"lose.acc": "حوادث كثيرة", "lose.angry": "نفد صبر السائقين",
	"lose.gridlock": "اختناق مروري - سيارات كثيرة على الطرق", "lose.time": "انتهى الوقت",
	"stage.0.name": "مدينة بلا نهاية",
	"hud.cap.time": "الوقت", "hud.cap.served": "خُدمت", "hud.cap.money": "المال", "hud.cap.crash": "حوادث",
	"hud.cap.angry": "غاضبون", "hud.cap.cars": "على الطريق",
	"help.next": "التالي", "help.prev": "السابق", "help.done": "تم",
	"set.fx": "المظهر السينمائي", "set.fx_hint": "إضاءة وتدرج ألوان وأشجار تتمايل وماء يتحرك. مطفأ في البداية: فعّله إذا كان جهازك سريعاً.",
	"intro.goal": "اخدم %d سيارة خلال %d:%02d", "intro.goal_endless": "اصمد واخدم أكبر عدد ممكن من السيارات",
	"intro.crash": "تخسر عند %d حوادث", "intro.angry": "تخسر عند %d سائقين غاضبين",
	"intro.gridlock": "تخسر إذا زادت السيارات على %d وسدّت الطرق",
	"weather.rain": "مطر", "weather.fog": "ضباب", "weather.night": "ليل",
	"card.goal": "الهدف: %d سيارة",
}

static func is_ar() -> bool:
	return Save.get_setting("lang") == "ar"

static func t(key: String, args: Array = []) -> String:
	var table: Dictionary = AR if is_ar() else EN
	var extra: Dictionary = X.AR if is_ar() else X.EN
	var s: String
	if extra.has(key):
		s = extra[key]
	elif table.has(key) and not (key.begins_with("stage.") and key != "stage.0.name"):
		s = table[key]
	elif key.begins_with("stage."):
		s = _stage_text(key)
	else:
		s = table.get(key, EN.get(key, key))
	if args.is_empty():
		return s
	return s % args

## Level names / tips come from the level table; tips fall back to the region tip.
static func _stage_text(key: String) -> String:
	var parts := key.split(".")
	if parts.size() != 3:
		return key
	var id := int(parts[1])
	if parts[2] == "name":
		if id == 0:
			return "مدينة بلا نهاية" if is_ar() else "Endless City"
		if Lv.LV.has(id):
			return Lv.LV[id][1] if is_ar() else Lv.LV[id][0]
		return key
	var rid := Lv.region_of(maxi(id, 1))
	return t("region.%d.tip" % rid)

## Font for the current language (Arabic mode uses a bundled Noto Sans Arabic with the default font as fallback).
static func font() -> Font:
	if not is_ar():
		return ThemeDB.fallback_font
	return font_ar()

## The Arabic font regardless of the current language (used for the "العربية" button).
static func font_ar() -> Font:
	if _font_ar == null:
		var f = load("res://fonts/NotoSansArabic.ttf")
		if f is FontFile:
			var ff: FontFile = f.duplicate()
			ff.fallbacks = [ThemeDB.fallback_font]
			_font_ar = ff
		else:
			_font_ar = ThemeDB.fallback_font
	return _font_ar

static func text_dir() -> int:
	return Control.TEXT_DIRECTION_RTL if is_ar() else Control.TEXT_DIRECTION_LTR

## Alignment for "start of the line" text (left in English, right in Arabic).
static func start_align() -> int:
	return HORIZONTAL_ALIGNMENT_RIGHT if is_ar() else HORIZONTAL_ALIGNMENT_LEFT
