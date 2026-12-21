extends Control
## In-game HUD: top status bar, speed buttons, bottom tool bar, toast messages, optional FPS counter.

const D = preload("res://scripts/core/data.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const Save = preload("res://scripts/systems/save.gd")

signal menu_pressed
signal speed_pressed(index: int)
signal tool_pressed(tool_id: String)

var stage: Dictionary = {}
var tool_buttons := {}
var speed_buttons: Array = []
var lbl_name: Label
var lbl_time: Label
var lbl_served: Label
var lbl_money: Label
var lbl_crash: Label
var lbl_angry: Label
var lbl_cars: Label
var lbl_toast: Label
var lbl_fps: Label
var toast_t := 0.0


func setup(stage_def: Dictionary) -> void:
	stage = stage_def
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Ui.theme()
	_build_top()
	_build_bottom()
	_build_overlays()


func _stat(w: float, color: Color) -> Label:
	var l := Ui.label("", 17, color)
	l.custom_minimum_size = Vector2(w, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func _build_top() -> void:
	var top := PanelContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.custom_minimum_size = Vector2(0, 46)
	top.add_theme_stylebox_override("panel", Ui.box(Ui.C_PANEL, 0))
	add_child(top)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	top.add_child(hb)
	var bmenu := Ui.button(Tr.t("hud.menu"), Vector2(84, 36))
	bmenu.pressed.connect(func(): menu_pressed.emit())
	hb.add_child(bmenu)
	lbl_name = _stat(190, Ui.C_ACCENT)
	var sid: int = stage["id"]
	lbl_name.text = ("%d  %s" % [sid, Tr.t("stage.%d.name" % sid)]) if sid > 0 else Tr.t("stage.0.name")
	hb.add_child(lbl_name)
	lbl_time = _stat(125, Ui.C_TEXT)
	hb.add_child(lbl_time)
	lbl_served = _stat(135, Ui.C_GOOD)
	hb.add_child(lbl_served)
	lbl_money = _stat(80, Color(1.0, 0.85, 0.35))
	hb.add_child(lbl_money)
	lbl_crash = _stat(105, Ui.C_TEXT)
	hb.add_child(lbl_crash)
	lbl_angry = _stat(105, Ui.C_TEXT)
	hb.add_child(lbl_angry)
	lbl_cars = _stat(105, Ui.C_DIM)
	hb.add_child(lbl_cars)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sp)
	var names := ["II", "1x", "2x", "3x"]
	for i in 4:
		var b := Ui.button(names[i], Vector2(46, 36))
		b.toggle_mode = true
		b.pressed.connect(func(): speed_pressed.emit(i))
		hb.add_child(b)
		speed_buttons.append(b)


func _build_bottom() -> void:
	var bottom := PanelContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.custom_minimum_size = Vector2(0, 66)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.add_theme_stylebox_override("panel", Ui.box(Ui.C_PANEL, 0))
	add_child(bottom)
	var bh := HBoxContainer.new()
	bh.alignment = BoxContainer.ALIGNMENT_CENTER
	bh.add_theme_constant_override("separation", 6)
	bottom.add_child(bh)
	var group := ButtonGroup.new()
	for tid in stage["tools"]:
		var info := tool_info(tid)
		var b := Ui.button("%s\n%s" % [info["label"], info["cost"]], Vector2(80, 56), info["color"])
		b.toggle_mode = true
		b.button_group = group
		b.add_theme_font_size_override("font_size", 14)
		b.tooltip_text = info["tip"]
		b.pressed.connect(func(): tool_pressed.emit(tid))
		bh.add_child(b)
		tool_buttons[tid] = b


func _build_overlays() -> void:
	lbl_toast = Ui.label("", 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_toast.position = Vector2(240, 58)
	lbl_toast.size = Vector2(800, 30)
	lbl_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	lbl_toast.add_theme_constant_override("outline_size", 6)
	lbl_toast.modulate.a = 0.0
	add_child(lbl_toast)
	lbl_fps = Ui.label("", 14, Color(1, 1, 1, 0.8))
	lbl_fps.position = Vector2(40, 54)
	lbl_fps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lbl_fps)


static func tool_info(tid: String) -> Dictionary:
	match tid:
		"road":
			return {"label": Tr.t("tool.road"), "cost": "$2", "color": Color(0.6, 0.65, 0.75), "tip": Tr.t("tip.road")}
		"avenue":
			return {"label": Tr.t("tool.avenue"), "cost": "$5", "color": Color(1.0, 0.85, 0.3), "tip": Tr.t("tip.avenue")}
		"signal":
			return {"label": Tr.t("tool.signal"), "cost": "$%d" % D.TOOL_INFO["signal"]["cost"], "color": Color(0.4, 0.9, 0.5), "tip": Tr.t("tip.signal")}
		"round":
			return {"label": Tr.t("tool.round"), "cost": "$%d" % D.TOOL_INFO["round"]["cost"], "color": Color(0.3, 0.8, 0.9), "tip": Tr.t("tip.round")}
		"bridge":
			return {"label": Tr.t("tool.bridge"), "cost": "$%d" % D.TOOL_INFO["bridge"]["cost"], "color": Color(0.75, 0.55, 0.3), "tip": Tr.t("tip.bridge")}
		"erase":
			return {"label": Tr.t("tool.erase"), "cost": Tr.t("tool.refund"), "color": Color(1.0, 0.4, 0.35), "tip": Tr.t("tip.erase")}
		"bay":
			return {"label": Tr.t("tool.bay"), "cost": "$%d+" % D.BAY_COST[0], "color": Color(0.55, 0.6, 1.0), "tip": Tr.t("tip.bay")}
		"turbo":
			return {"label": Tr.t("tool.turbo"), "cost": "$%d+" % D.TURBO_COST[0], "color": Color(1.0, 0.6, 0.2), "tip": Tr.t("tip.turbo")}
	if tid.begins_with("g"):
		var ti := int(tid.substr(1))
		var t: Dictionary = D.TYPES[ti]
		var nm := Tr.t("type.%d" % ti)
		return {"label": nm, "cost": "$%d" % t["cost"], "color": t["color"], "tip": Tr.t("tip.garage", [nm])}
	return {"label": tid, "cost": "", "color": Color.GRAY, "tip": ""}


static func tool_money(tid: String) -> int:
	if tid == "bay":
		return D.BAY_COST[0]
	if tid == "turbo":
		return D.TURBO_COST[0]
	if D.TOOL_INFO.has(tid):
		return D.TOOL_INFO[tid]["cost"]
	if tid.begins_with("g"):
		return D.TYPES[int(tid.substr(1))]["cost"]
	return 0


func set_tool(tid: String) -> void:
	if tool_buttons.has(tid):
		tool_buttons[tid].set_pressed_no_signal(true)


func set_speed(i: int) -> void:
	for k in speed_buttons.size():
		speed_buttons[k].set_pressed_no_signal(k == i)


func toast(text: String, secs: float = 2.6) -> void:
	lbl_toast.text = Tr.t(text)
	toast_t = secs


func update_hud(sim, delta: float) -> void:
	var h: float = sim.hour()
	var clock := "%02d:%02d" % [int(h), int((h - floor(h)) * 60.0)]
	if int(stage["duration"]) > 0:
		var left := maxi(0, int(stage["duration"] - sim.time))
		lbl_time.text = "%s  (%d:%02d)" % [clock, left / 60, left % 60]
		lbl_time.add_theme_color_override("font_color", Ui.C_BAD if left < 30 else Ui.C_TEXT)
	else:
		lbl_time.text = clock
	if int(stage["goal"]) > 0:
		lbl_served.text = Tr.t("hud.served", [sim.served, stage["goal"]])
	else:
		lbl_served.text = Tr.t("hud.served_n", [sim.served])
	lbl_money.text = "$%d" % sim.money
	lbl_crash.text = Tr.t("hud.crash", [sim.accidents, stage["max_acc"]])
	lbl_crash.add_theme_color_override("font_color", Ui.C_BAD if sim.accidents >= int(stage["max_acc"]) - 1 and sim.accidents > 0 else Ui.C_TEXT)
	lbl_angry.text = Tr.t("hud.angry", [sim.angry, stage["max_angry"]])
	lbl_angry.add_theme_color_override("font_color", Ui.C_BAD if sim.angry >= int(stage["max_angry"]) - 2 and sim.angry > 0 else Ui.C_TEXT)
	lbl_cars.text = Tr.t("hud.cars", [sim.cars.size(), stage["max_cars"]])
	lbl_cars.add_theme_color_override("font_color", Ui.C_BAD if sim.cars.size() >= int(stage["max_cars"]) - 8 else Ui.C_DIM)
	for tid in tool_buttons:
		tool_buttons[tid].modulate = Color(1, 1, 1, 1) if sim.money >= tool_money(tid) else Color(1, 1, 1, 0.5)
	if toast_t > 0.0:
		toast_t -= delta
		lbl_toast.modulate.a = clampf(toast_t * 2.0, 0.0, 1.0)
	else:
		lbl_toast.modulate.a = 0.0
	lbl_fps.text = ("FPS %d" % Engine.get_frames_per_second()) if Save.get_setting("show_fps") else ""
