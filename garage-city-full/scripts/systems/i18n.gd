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
	"menu.stars": "Stars: %d / %d", "menu.choose": "Choose a stage", "menu.back": "Back",
	"menu.stage": "STAGE %d", "menu.endless": "ENDLESS",
	"menu.locked": "Finish stage %d to unlock", "menu.locked_endless": "Finish stage 3 to unlock",
	"menu.best": "Best score: %d",
	"help.title": "How to play",
	"help.body": "- Houses send out cars. Each car needs a garage of the SAME colour (Repair, Fuel, Charge, Body, Wash, Emergency).\n- DRAG with your finger or mouse to draw roads from houses to garages. The Erase tool (or right-click on PC) removes roads.\n- Cars have PATIENCE (the ring around them). Too many angry drivers and you lose.\n- Junctions without a Signal or Roundabout can cause CRASHES. A crashed car blocks the road for a few seconds.\n- Garages serve a limited number of cars at once. Add bays (+Bay), speed them up (Turbo) or build more garages.\n- Bridges cross water - and they also let one road cross another with no junction at all.\n- Earn money for every car served and spend it wisely. Time cannot be stopped; use the speed buttons to fast-forward.\n- Earn up to 3 stars per stage: 1 = complete it, 2 = no crashes and few angry drivers, 3 = also at most 1 angry driver and a very fast average service.",
	"hud.menu": "Menu", "hud.served": "Served %d/%d", "hud.served_n": "Served %d",
	"hud.crash": "Crash %d/%d", "hud.angry": "Angry %d/%d", "hud.cars": "Cars %d/%d",
	"tool.road": "Road", "tool.avenue": "Avenue", "tool.signal": "Signal", "tool.round": "Roundabout",
	"tool.bridge": "Bridge", "tool.erase": "Erase", "tool.bay": "+Bay", "tool.turbo": "Turbo",
	"tool.refund": "refund",
	"tip.road": "Drag to draw streets", "tip.avenue": "Fast roads (also upgrades streets)",
	"tip.signal": "Traffic light for a junction (no crashes)",
	"tip.round": "Roundabout for a junction (no crashes, keeps flowing)",
	"tip.bridge": "Cross water, or cross another road without a junction",
	"tip.erase": "Remove roads (tap a garage to sell it)",
	"tip.bay": "Add a service bay to a garage", "tip.turbo": "Faster service for a garage",
	"tip.garage": "Build a %s garage (2x2)",
	"type.0": "Repair", "type.1": "Fuel", "type.2": "Charge", "type.3": "Body", "type.4": "Wash", "type.5": "Emergency",
	"short.0": "R", "short.1": "F", "short.2": "C", "short.3": "B", "short.4": "W", "short.5": "+",
	"modal.start": "Start", "modal.paused": "Paused", "modal.resume": "Resume", "modal.restart": "Restart",
	"modal.menu": "Menu", "modal.next": "Next stage", "modal.retry": "Retry",
	"modal.stage_title": "Stage %d: %s", "modal.endless_title": "Endless City",
	"modal.complete": "Stage complete!", "modal.failed": "Stage failed", "modal.gameover": "Game over",
	"modal.goal": "Goal: serve %d cars in %d:%02d",
	"modal.goal_endless": "Goal: survive and serve as many cars as you can",
	"modal.limits": "Lose at %d crashes, %d angry drivers, or a traffic gridlock",
	"modal.stats": "Served: %d    Crashes: %d    Angry: %d\nAverage wait: %.1fs",
	"modal.score": "Score: %d cars served   (best %d)",
	"modal.star2": "2 stars: no crashes and at most 2 angry drivers",
	"modal.star3": "3 stars: no crashes, at most %d angry driver, avg wait <= %ds",
	"controls.touch": "Pick a tool at the bottom, then drag your finger on the map to build.",
	"controls.pc": "Pick a tool at the bottom, then drag with the mouse. Right-click erases. Wheel zooms; drag the empty map to move it.",
	"set.title": "Settings", "set.language": "Language", "set.sfx": "Sound effects", "set.music": "Music",
	"set.tune": "Tune", "set.tune.0": "Still Lake", "set.tune.1": "Soft Rain", "set.tune.2": "Evening Breeze",
	"set.finger": "Build above my finger", "set.finger_hint": "Places roads a little above your fingertip so it doesn't hide the spot.",
	"set.fps": "Show FPS", "set.reset": "Reset progress", "set.reset_sure": "Tap again to confirm",
	"set.reset_done": "Progress reset", "set.on": "ON", "set.off": "OFF", "set.close": "Close",
	"err.rock": "Rock in the way", "err.water": "Use a Bridge to cross water", "err.money": "Not enough money",
	"err.junction_road": "Place it on a road junction", "err.not_bridge": "Not on a bridge",
	"err.junction_3": "Only on junctions (3+ roads)", "err.bridge_where": "Bridges go over water or on a road",
	"err.bridge_shape": "Bridges go on straight roads or crossings", "err.house": "Houses can't be removed",
	"err.busy": "Garage is busy", "err.tap_garage": "Tap a garage", "err.max_bays": "Garage already has max bays",
	"err.max_turbo": "Turbo already maxed", "err.space": "Not enough free space here (needs 2x2)",
	"toast.roadworks": "Roadworks! A street is closed for a while", "toast.newhouse": "A new house appeared!",
	"toast.crash_tip": "Crash! Use a Signal or Roundabout on busy junctions",
	"pop.roadworks": "Roadworks", "pop.newhouse": "New house", "pop.newgarage": "New garage",
	"pop.angry": "Angry!", "pop.missed": "MISSED! x2", "pop.crash": "CRASH!",
	"lose.acc": "Too many accidents", "lose.angry": "Drivers lost their patience",
	"lose.gridlock": "Gridlock - too many cars on the road", "lose.time": "Time's up",
	"stage.0.name": "Endless City", "stage.1.name": "Quiet District", "stage.2.name": "Market Street",
	"stage.3.name": "River Crossing", "stage.4.name": "Foggy Night", "stage.5.name": "Express Lane", "stage.6.name": "Rush Hour",
	"stage.0.tip": "No goal - survive as long as you can! Every car served scores a point.",
	"stage.1.tip": "Cars appear at houses and need a garage of the SAME colour.\nDrag to draw roads from each house to the blue Repair garage.\nYellow triangles mark junctions where cars can CRASH - keep them simple.\nKeep cars moving - patient drivers don't last forever!",
	"stage.2.tip": "Fuel cars are quick, repair cars slow. Junctions without signals can cause CRASHES.\nPlace a Signal on a busy junction. Use +Bay and Turbo to speed up garages.",
	"stage.3.tip": "A river splits the city! Build BRIDGES over water.\nA bridge also lets one road cross another with no crash risk.\nRain makes roads slippery - be careful.",
	"stage.4.tip": "Low visibility: accidents are more likely. ROUNDABOUTS never crash and keep traffic flowing.\nRoadworks may block a street - plan a second route!",
	"stage.5.tip": "AVENUES are fast roads. Plan long express routes around the lake.\nA second garage of a busy colour beats an overloaded one!",
	"stage.6.tip": "EMERGENCY cars (white) have right of way at signals but very little patience - missing one costs 2 strikes.\nAll garages, rain, roadworks and rush hours. Good luck!",
	"hud.cap.time": "Time", "hud.cap.served": "Served", "hud.cap.money": "Money", "hud.cap.crash": "Crashes",
	"hud.cap.angry": "Angry", "hud.cap.cars": "On road",
	"hud.zoom_hint": "Pinch or scroll to zoom",
	"help.p1.t": "Cars need garages",
	"help.p1.b": "Houses send out cars. Every car wants a garage of the SAME colour.\nConnect each house to the right garage with roads.",
	"help.p2.t": "Draw roads",
	"help.p2.b": "Pick the Road tool and drag from a house to a garage to PLAN the street (blue blueprint). Then press Build: a bulldozer, an asphalt truck and a roller arrive and pave it in seconds.\nCancel throws the plan away; Erase removes finished roads. Plan quickly: the clock keeps running.\nTrees cost $5 to clear and rocks $25: an excavation crew (excavator, rock breaker) clears them first, rocks take a little longer, then the road crew paves.\nEvery tool is used once and then let go: after you build something the mouse is a normal pointer again, so pick the tool again to build more. Drag the empty map to move it.",
	"help.p3.t": "Keep drivers happy",
	"help.p3.b": "Every car has a patience ring. When it runs out the driver gets ANGRY and leaves.\nToo many angry drivers and you lose, so keep the cars moving!",
	"help.p4.t": "Junctions and bridges",
	"help.p4.b": "Cars from different directions can CRASH in the middle of a junction.\nAdd a Signal or a Roundabout. A Bridge lets one road cross another with no junction at all.",
	"help.p5.t": "Upgrade your garages",
	"help.p5.b": "A garage serves only a few cars at once. Add Bays, add Turbo for faster service, or build more garages of the busy colours.",
	"help.p6.t": "Camera, goals and stars",
	"help.p6.b": "ZOOM in and out: pinch with two fingers, or use the mouse wheel (the + and - keys work too).\nMOVE the camera left, right, up and down: drag the empty map with one finger or the mouse, or use the arrow keys / WASD. Double-tap (double-click) the empty map to jump between the whole map and a close-up; key 0 shows the whole map.\nServe the goal number of cars before time runs out. Stars: 1 = win, 2 = no crashes and few angry drivers, 3 = also fast service.",
	"help.next": "Next", "help.prev": "Back", "help.done": "Done",
	"set.fx": "Cinematic look", "set.fx_hint": "Lighting, colour grading, swaying trees and moving water. Off by default: turn it on if your device is fast enough.",
	"intro.goal": "Serve %d cars in %d:%02d", "intro.goal_endless": "Survive and serve as many cars as you can",
	"intro.crash": "Lose at %d crashes", "intro.angry": "Lose at %d angry drivers",
	"intro.gridlock": "Lose if more than %d cars clog the roads",
	"intro.tip": "Tip", "intro.garages": "Garages in this stage",
	"weather.rain": "Rain", "weather.fog": "Fog", "weather.night": "Night",
	"card.goal": "Goal: %d cars",
}

const AR := {
	"menu.tagline": "ابنِ الطرق، اخدم السيارات، وأبقِ المدينة تتحرك.",
	"menu.play": "ابدأ اللعب", "menu.howto": "طريقة اللعب", "menu.settings": "الإعدادات", "menu.quit": "خروج",
	"menu.stars": "النجوم: %d / %d", "menu.choose": "اختر مرحلة", "menu.back": "رجوع",
	"menu.stage": "المرحلة %d", "menu.endless": "بلا نهاية",
	"menu.locked": "أكمل المرحلة %d لفتحها", "menu.locked_endless": "أكمل المرحلة 3 لفتحها",
	"menu.best": "أفضل نتيجة: %d",
	"help.title": "طريقة اللعب",
	"help.body": "- البيوت ترسل سيارات، وكل سيارة تحتاج كراجاً بنفس لونها (صيانة، وقود، شحن، هيكل، غسيل، طوارئ).\n- اسحب بإصبعك أو بالماوس لرسم الطرق من البيوت إلى الكراجات. أداة المسح (أو الضغط بالزر الأيمن على الكمبيوتر) تزيل الطرق.\n- لكل سيارة صبر (الحلقة حولها). إذا غضب سائقون كثيرون تخسر.\n- التقاطعات بدون إشارة أو دوّار قد تسبب حوادث، والسيارة المتحطمة تسد الطريق لثوانٍ.\n- الكراج يخدم عدداً محدوداً من السيارات معاً. أضف أماكن (+ مكان)، سرّعه (تسريع) أو ابنِ كراجات أكثر.\n- الجسور تعبر الماء، وتسمح أيضاً لطريق بالعبور فوق طريق آخر بدون تقاطع.\n- تربح مالاً عن كل سيارة تُخدم، فأنفقه بحكمة. لا يمكن إيقاف الوقت؛ استخدم أزرار السرعة للتسريع.\n- احصل على حتى 3 نجوم: 1 = إكمال المرحلة، 2 = بدون حوادث وبقليل من الغاضبين، 3 = مع متوسط انتظار سريع.",
	"hud.menu": "القائمة", "hud.served": "خُدمت %d/%d", "hud.served_n": "خُدمت %d",
	"hud.crash": "حوادث %d/%d", "hud.angry": "غاضب %d/%d", "hud.cars": "سيارات %d/%d",
	"tool.road": "طريق", "tool.avenue": "شارع سريع", "tool.signal": "إشارة", "tool.round": "دوّار",
	"tool.bridge": "جسر", "tool.erase": "مسح", "tool.bay": "+ مكان", "tool.turbo": "تسريع",
	"tool.refund": "استرجاع",
	"tip.road": "اسحب لرسم الشوارع", "tip.avenue": "طرق سريعة (وترقّي الشوارع العادية)",
	"tip.signal": "إشارة مرور للتقاطع (بدون حوادث)",
	"tip.round": "دوّار للتقاطع (بدون حوادث ويبقي السير منتظماً)",
	"tip.bridge": "اعبر الماء أو اعبر طريقاً آخر بدون تقاطع",
	"tip.erase": "إزالة الطرق (اضغط على كراج لبيعه)",
	"tip.bay": "أضف مكان خدمة للكراج", "tip.turbo": "خدمة أسرع للكراج",
	"tip.garage": "ابنِ كراج %s (2×2)",
	"type.0": "صيانة", "type.1": "وقود", "type.2": "شحن", "type.3": "هيكل", "type.4": "غسيل", "type.5": "طوارئ",
	"short.0": "ص", "short.1": "و", "short.2": "ش", "short.3": "هـ", "short.4": "غ", "short.5": "+",
	"modal.start": "ابدأ", "modal.paused": "إيقاف مؤقت", "modal.resume": "متابعة", "modal.restart": "إعادة",
	"modal.menu": "القائمة", "modal.next": "المرحلة التالية", "modal.retry": "حاول مجدداً",
	"modal.stage_title": "المرحلة %d: %s", "modal.endless_title": "مدينة بلا نهاية",
	"modal.complete": "أحسنت! أنهيت المرحلة", "modal.failed": "فشلت المرحلة", "modal.gameover": "انتهت اللعبة",
	"modal.goal": "الهدف: اخدم %d سيارة خلال %d:%02d",
	"modal.goal_endless": "الهدف: اصمد واخدم أكبر عدد ممكن من السيارات",
	"modal.limits": "تخسر عند %d حوادث، أو %d سائقين غاضبين، أو اختناق مروري",
	"modal.stats": "خُدمت: %d    حوادث: %d    غاضبون: %d\nمتوسط الانتظار: %.1f ث",
	"modal.score": "النتيجة: %d سيارة   (الأفضل %d)",
	"modal.star2": "نجمتان: بدون حوادث وبحد أقصى سائقين غاضبين",
	"modal.star3": "3 نجوم: بدون حوادث، وغاضب واحد كحد أقصى (%d)، ومتوسط انتظار ≤ %d ث",
	"controls.touch": "اختر أداة من الأسفل ثم اسحب بإصبعك على الخريطة للبناء.",
	"controls.pc": "اختر أداة من الأسفل ثم اسحب بالماوس. الزر الأيمن يمسح. العجلة تقرّب وتبعّد، واسحب الخريطة الفارغة لتحريكها.",
	"set.title": "الإعدادات", "set.language": "اللغة", "set.sfx": "المؤثرات الصوتية", "set.music": "الموسيقى",
	"set.tune": "النغمة", "set.tune.0": "بحيرة ساكنة", "set.tune.1": "مطر ناعم", "set.tune.2": "نسيم المساء",
	"set.finger": "البناء فوق إصبعي", "set.finger_hint": "يضع الطريق أعلى مكان اللمس قليلاً حتى لا يغطيه إصبعك.",
	"set.fps": "إظهار معدل الإطارات", "set.reset": "مسح التقدم", "set.reset_sure": "اضغط مرة أخرى للتأكيد",
	"set.reset_done": "تم مسح التقدم", "set.on": "مفعّل", "set.off": "متوقف", "set.close": "إغلاق",
	"err.rock": "صخرة تعترض الطريق", "err.water": "استخدم جسراً لعبور الماء", "err.money": "المال لا يكفي",
	"err.junction_road": "ضعها على تقاطع طرق", "err.not_bridge": "لا يمكن وضعها على جسر",
	"err.junction_3": "فقط على التقاطعات (3 طرق أو أكثر)", "err.bridge_where": "الجسور فوق الماء أو على طريق",
	"err.bridge_shape": "الجسور على طرق مستقيمة أو تقاطعات", "err.house": "لا يمكن إزالة البيوت",
	"err.busy": "الكراج مشغول", "err.tap_garage": "اضغط على كراج", "err.max_bays": "الكراج وصل للحد الأقصى من الأماكن",
	"err.max_turbo": "التسريع وصل للحد الأقصى", "err.space": "لا توجد مساحة كافية هنا (يحتاج 2×2)",
	"toast.roadworks": "أعمال طرق! أُغلق شارع لفترة", "toast.newhouse": "ظهر بيت جديد!",
	"toast.crash_tip": "حادث! استخدم إشارة أو دوّاراً على التقاطعات المزدحمة",
	"pop.roadworks": "أعمال طرق", "pop.newhouse": "بيت جديد", "pop.newgarage": "كراج جديد",
	"pop.angry": "غاضب!", "pop.missed": "فاتته! ×2", "pop.crash": "حادث!",
	"lose.acc": "حوادث كثيرة", "lose.angry": "نفد صبر السائقين",
	"lose.gridlock": "اختناق مروري - سيارات كثيرة على الطرق", "lose.time": "انتهى الوقت",
	"stage.0.name": "مدينة بلا نهاية", "stage.1.name": "الحي الهادئ", "stage.2.name": "شارع السوق",
	"stage.3.name": "عبور النهر", "stage.4.name": "ليل وضباب", "stage.5.name": "الطريق السريع", "stage.6.name": "ساعة الذروة",
	"stage.0.tip": "لا يوجد هدف، اصمد أطول وقت ممكن! كل سيارة تُخدم تعطيك نقطة.",
	"stage.1.tip": "تظهر السيارات عند البيوت وتحتاج كراجاً بنفس لونها.\nاسحب لرسم طريق من كل بيت إلى كراج الصيانة الأزرق.\nالمثلثات الصفراء تعني تقاطعاً قد يسبب حادثاً، فاجعل الطرق بسيطة.\nأبقِ السيارات تتحرك، فصبر السائقين محدود!",
	"stage.2.tip": "سيارات الوقود سريعة وسيارات الصيانة بطيئة. التقاطعات بدون إشارة قد تسبب حوادث.\nضع إشارة مرور على التقاطع المزدحم. استخدم + مكان وتسريع لتسريع الكراجات.",
	"stage.3.tip": "نهر يقسم المدينة! ابنِ جسوراً فوق الماء.\nالجسر يسمح أيضاً لطريق بالعبور فوق طريق آخر بدون خطر الحوادث.\nالمطر يجعل الطرق زلقة، فكن حذراً.",
	"stage.4.tip": "الرؤية ضعيفة والحوادث أكثر احتمالاً. الدوّارات لا تسبب حوادث وتبقي السير منتظماً.\nقد تغلق أعمال الطرق شارعاً، فجهّز طريقاً بديلاً!",
	"stage.5.tip": "الشوارع السريعة أسرع بكثير. خطط لطرق سريعة طويلة حول البحيرة.\nكراج ثانٍ من اللون المزدحم أفضل من كراج واحد مثقل!",
	"stage.6.tip": "سيارات الطوارئ (البيضاء) لها أولوية عند الإشارات لكن صبرها قليل جداً، وإفشالها يحسب ضربتين.\nكل الكراجات، المطر، أعمال الطرق وساعات الذروة. بالتوفيق!",
	"hud.cap.time": "الوقت", "hud.cap.served": "خُدمت", "hud.cap.money": "المال", "hud.cap.crash": "حوادث",
	"hud.cap.angry": "غاضبون", "hud.cap.cars": "على الطريق",
	"hud.zoom_hint": "قرّب بإصبعين أو بعجلة الماوس",
	"help.p1.t": "السيارات تحتاج كراجات",
	"help.p1.b": "البيوت ترسل سيارات، وكل سيارة تريد كراجاً بنفس لونها.\nصِل كل بيت بالكراج المناسب بالطرق.",
	"help.p2.t": "ارسم الطرق",
	"help.p2.b": "اختر أداة الطريق ثم اسحب من البيت إلى الكراج لتخطيط الشارع (مخطط أزرق). بعدها اضغط ابنِ: تصل جرافة وشاحنة زفت ومدحلة وتعبّده خلال ثوانٍ.\nزر إلغاء يتخلص من المخطط، وأداة المسح تزيل الطرق المنتهية. خطّط بسرعة: الوقت يمضي دائماً.\nإزالة الشجرة تكلّف 5$ والصخرة 25$: ورشة الحفريات (حفّارة وكسّارة صخور) تزيلها أولاً، والصخور تأخذ وقتاً أطول قليلاً، ثم يأتي طاقم التعبيد.\nكل أداة تُستخدم مرة واحدة ثم تُترك: بعد أن تبني شيئاً يعود الماوس مؤشراً عادياً، فاختر الأداة من جديد لتبني المزيد. اسحب الخريطة الفارغة لتحريكها.",
	"help.p3.t": "أبقِ السائقين راضين",
	"help.p3.b": "لكل سيارة حلقة صبر. عندما تفرغ يغضب السائق ويغادر.\nإذا غضب سائقون كثيرون تخسر، فأبقِ السيارات تتحرك!",
	"help.p4.t": "التقاطعات والجسور",
	"help.p4.b": "السيارات القادمة من اتجاهات مختلفة قد تتصادم في وسط التقاطع.\nضع إشارة مرور أو دوّاراً. والجسر يسمح لطريق بالعبور فوق آخر بدون تقاطع.",
	"help.p5.t": "طوّر كراجاتك",
	"help.p5.b": "الكراج يخدم عدداً قليلاً من السيارات معاً. أضف أماكن، أو تسريعاً لخدمة أسرع، أو ابنِ كراجات أكثر للألوان المزدحمة.",
	"help.p6.t": "الكاميرا والأهداف والنجوم",
	"help.p6.b": "التقريب والتبعيد: اقرص بإصبعين، أو استخدم عجلة الماوس (ومفتاحا + و − أيضاً).\nتحريك الكاميرا يميناً ويساراً وفوق وتحت: اسحب الخريطة الفارغة بإصبع واحد أو بالماوس، أو استخدم الأسهم / WASD. اضغط مرتين على الخريطة الفارغة للتبديل بين الخريطة كاملة والتقريب منها، ومفتاح 0 يعرض الخريطة كاملة.\nاخدم عدد السيارات المطلوب قبل انتهاء الوقت. النجوم: 1 = فوز، 2 = بدون حوادث وبقليل من الغاضبين، 3 = مع خدمة سريعة.",
	"help.next": "التالي", "help.prev": "السابق", "help.done": "تم",
	"set.fx": "المظهر السينمائي", "set.fx_hint": "إضاءة وتدرج ألوان وأشجار تتمايل وماء يتحرك. مطفأ في البداية: فعّله إذا كان جهازك سريعاً.",
	"intro.goal": "اخدم %d سيارة خلال %d:%02d", "intro.goal_endless": "اصمد واخدم أكبر عدد ممكن من السيارات",
	"intro.crash": "تخسر عند %d حوادث", "intro.angry": "تخسر عند %d سائقين غاضبين",
	"intro.gridlock": "تخسر إذا زادت السيارات على %d وسدّت الطرق",
	"intro.tip": "نصيحة", "intro.garages": "كراجات هذه المرحلة",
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
