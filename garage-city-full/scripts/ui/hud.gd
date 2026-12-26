extends Control
## In-game HUD: top status bar with icon chips and progress strips, speed buttons, zoom buttons,
## bottom tool bar with icons, tool hint pill, toast messages and an optional FPS counter.

const D = preload("res://scripts/core/data.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const SimRules = preload("res://scripts/core/sim.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const Save = preload("res://scripts/systems/save.gd")
const W = preload("res://scripts/ui/widgets.gd")

signal menu_pressed
signal speed_pressed(index: int)
signal plan_confirm
signal plan_cancel
signal power_fix
signal power_generator
signal tool_pressed(tool_id: String)
signal zoom_pressed(dir: int)   # +1 in, -1 out, 0 = fit whole map

var stage: Dictionary = {}
var tool_buttons := {}
var tool_scroll: ScrollContainer
var tool_arrows: Array = []
var lbl_event: Label
var btn_fix: Button                 # "restore power now" (only during a power cut)
var btn_gen: Button                 # buy a generator (stages with power cuts); two taps to confirm
var lbl_gen: Label                  # shown once the generator is installed
var _gen_arm := 0.0
var speed_buttons: Array = []
var chip_time
var chip_served
var chip_money
var chip_crash
var chip_angry
var chip_cars
var lbl_name: Label
var lbl_toast: Label
var lbl_fps: Label
var lbl_hint: Label
var hint_panel: PanelContainer
var strip: Control
var _prog := 0.0
var _time_frac := 0.0
var toast_t := 0.0
var _hint_t := 0.0
var plan_ok: Button
var plan_no: Button
var plan_text := ""


func setup(stage_def: Dictionary) -> void:
	stage = stage_def
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR   # the HUD keeps one fixed layout in both languages
	theme = Ui.theme()
	_build_top()
	_build_bottom()
	_build_overlays()


func _bar_style(top: bool) -> StyleBoxFlat:
	var s := Ui.box(Color(0.165, 0.205, 0.265, 0.97), 0)
	s.border_color = Color(0.4, 0.5, 0.75, 0.3)
	if top:
		s.border_width_bottom = 2
	else:
		s.border_width_top = 2
	s.shadow_size = 8
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_offset = Vector2(0, 3 if top else -3)
	return s


func _build_top() -> void:
	var top := Panel.new()          # fixed height: a tall font (Arabic) must never push the bar taller
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 56
	top.clip_contents = true
	top.add_theme_stylebox_override("panel", _bar_style(true))
	add_child(top)
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 10
	hb.offset_right = -10
	hb.add_theme_constant_override("separation", 8)
	top.add_child(hb)
	var bmenu := W.RoundBtn.new("menu", 52, 44)
	bmenu.pressed.connect(func(): menu_pressed.emit())
	hb.add_child(bmenu)
	lbl_name = Ui.label("", Ui.hs(18), Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_LEFT, false)
	lbl_name.custom_minimum_size = Vector2(150, 0)
	lbl_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_name.clip_text = true
	var sid: int = stage["id"]
	lbl_name.text = ("%d  %s" % [sid, Tr.t("stage.%d.name" % sid)]) if sid > 0 else Tr.t("stage.0.name")
	hb.add_child(lbl_name)
	chip_time = W.Chip.new("clock", Tr.t("hud.cap.time"), 134, Color(0.75, 0.85, 1.0))
	chip_served = W.Chip.new("flag", Tr.t("hud.cap.served"), 118, Ui.C_GOOD)
	chip_money = W.Chip.new("coin", Tr.t("hud.cap.money"), 106)
	chip_crash = W.Chip.new("crash", Tr.t("hud.cap.crash"), 96)
	chip_angry = W.Chip.new("angry", Tr.t("hud.cap.angry"), 96)
	chip_cars = W.Chip.new("car", Tr.t("hud.cap.cars"), 104, Color(0.55, 0.8, 1.0))
	for c in [chip_time, chip_served, chip_money, chip_crash, chip_angry, chip_cars]:
		hb.add_child(c)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(sp)
	# road plan: build / cancel (only while a plan is drawn); the price is shown in the hint line below
	plan_ok = Ui.button("✔", Vector2(50, 44), Color(0.3, 0.8, 0.45))
	plan_ok.add_theme_font_size_override("font_size", 24)
	plan_ok.visible = false
	plan_ok.pressed.connect(func(): plan_confirm.emit())
	hb.add_child(plan_ok)
	plan_no = Ui.button("✖", Vector2(50, 44), Color(0.9, 0.35, 0.3))
	plan_no.add_theme_font_size_override("font_size", 24)
	plan_no.visible = false
	plan_no.pressed.connect(func(): plan_cancel.emit())
	hb.add_child(plan_no)
	# no pause button: the clock only runs at 1x, 2x or 3x
	var icons := ["play", "ff2", "ff3"]
	for i in 3:
		var b := W.RoundBtn.new(icons[i], 48, 44)
		b.toggle_mode = true
		b.pressed.connect(func(): speed_pressed.emit(i + 1))
		hb.add_child(b)
		speed_buttons.append(b)
	# thin progress strips under the bar: served (green) and time used (amber)
	strip = W.Painter.new(_paint_strip)
	strip.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	strip.offset_top = 56
	strip.offset_bottom = 60
	add_child(strip)


func _paint_strip(ci: Control) -> void:
	var w: float = ci.size.x
	ci.draw_rect(Rect2(0, 0, w, 2), Color(0, 0, 0, 0.35))
	ci.draw_rect(Rect2(0, 0, w * _prog, 2), Color(0.4, 0.9, 0.55))
	ci.draw_rect(Rect2(0, 2, w, 2), Color(0, 0, 0, 0.35))
	var tc := Color(1.0, 0.78, 0.25).lerp(Color(1.0, 0.3, 0.25), clampf((_time_frac - 0.75) * 4.0, 0.0, 1.0))
	ci.draw_rect(Rect2(0, 2, w * _time_frac, 2), tc)


func _build_bottom() -> void:
	var bottom := PanelContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.custom_minimum_size = Vector2(0, 94)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.add_theme_stylebox_override("panel", _bar_style(false))
	add_child(bottom)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 4)
	bottom.add_child(bh)
	var group := ButtonGroup.new()
	group.allow_unpress = true     # tapping the chosen tool again puts it back
	var n: int = stage["tools"].size()
	# 90..104 px per tool; when they do not all fit, the bar scrolls sideways (drag, wheel or the arrows)
	var fit_w: float = (1236.0 - float(n - 1) * 5.0) / float(maxi(n, 1))
	var bw: float = clampf(fit_w, 90.0, 104.0)
	var scrolls: bool = fit_w < 90.0
	tool_arrows.clear()
	if scrolls:
		var al := _scroll_arrow(-1)
		bh.add_child(al)
		tool_arrows.append(al)
	tool_scroll = ScrollContainer.new()
	tool_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	tool_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tool_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tool_scroll.custom_minimum_size = Vector2(0, 88)
	tool_scroll.gui_input.connect(_on_tool_scroll_input)
	bh.add_child(tool_scroll)
	var inner := HBoxContainer.new()
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 5)
	tool_scroll.add_child(inner)
	for tid in stage["tools"]:
		var info := tool_info(tid)
		var b := W.ToolBtn.new(tid, info["icon"], info["label"], info["cost"], info["color"], bw)
		b.button_group = group
		b.pressed.connect(func(): tool_pressed.emit(tid))
		inner.add_child(b)
		tool_buttons[tid] = b
	if scrolls:
		var ar := _scroll_arrow(1)
		bh.add_child(ar)
		tool_arrows.append(ar)


func _scroll_arrow(dir: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(46, 82)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", Ui.box(Color(0.321, 0.403, 0.512, 0.95), 12, Color(1, 1, 1, 0.18), 2))
	b.add_theme_stylebox_override("hover", Ui.box(Color(0.470, 0.585, 0.736, 1.0), 12, Color(1, 1, 1, 0.4), 2))
	b.add_theme_stylebox_override("pressed", Ui.box(Color(0.3, 0.38, 0.58, 1.0), 12, Color(1, 1, 1, 0.5), 2))
	b.add_child(W.Painter.new(func(ci: Control) -> void:
		var c: Vector2 = ci.size * 0.5
		var d: float = float(dir) * 7.0
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-d * 0.6, -13), c + Vector2(-d * 0.6, 13), c + Vector2(d * 1.3, 0)]), Color(1, 1, 1, 0.95))))
	b.get_child(0).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.get_child(0).mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.pressed.connect(func(): _scroll_tools(dir))
	return b


func _scroll_tools(dir: int) -> void:
	var target: float = clampf(float(tool_scroll.scroll_horizontal) + float(dir) * 360.0, 0.0, maxf(0.0, tool_scroll.get_h_scroll_bar().max_value - tool_scroll.get_h_scroll_bar().page))
	var tw := create_tween()
	tw.tween_property(tool_scroll, "scroll_horizontal", int(target), 0.22).set_trans(Tween.TRANS_SINE)


func _on_tool_scroll_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and (ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		tool_scroll.scroll_horizontal += (-140 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 140)
		tool_scroll.accept_event()


func _build_overlays() -> void:
	hint_panel = PanelContainer.new()
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_panel.add_theme_stylebox_override("panel", Ui.box(Color(0.100, 0.126, 0.160, 0.78), 14, Color(1, 1, 1, 0.12), 1))
	lbl_hint = Ui.label("", Ui.hs(15), Color(0.96, 0.98, 1.0), HORIZONTAL_ALIGNMENT_CENTER, false)
	lbl_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_panel.add_child(lbl_hint)
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.position = Vector2(0, 586)
	cc.size = Vector2(1280, 36)
	cc.add_child(hint_panel)
	add_child(cc)

	lbl_toast = Ui.label("", Ui.hs(23), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, false)
	lbl_toast.position = Vector2(200, 70)
	lbl_toast.size = Vector2(880, 34)
	lbl_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	lbl_toast.add_theme_constant_override("outline_size", 7)
	lbl_toast.modulate.a = 0.0
	add_child(lbl_toast)
	lbl_event = Ui.label("", Ui.hs(24), Color(1.0, 0.85, 0.3), HORIZONTAL_ALIGNMENT_CENTER, false)
	lbl_event.position = Vector2(290, 106)
	lbl_event.size = Vector2(700, 34)
	lbl_event.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_event.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	lbl_event.add_theme_constant_override("outline_size", 7)
	add_child(lbl_event)
	_build_power()
	lbl_fps = Ui.label("", 16, Color(1, 1, 1, 0.8), -1, false)
	lbl_fps.position = Vector2(40, 66)
	lbl_fps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lbl_fps)


## Power buttons. Layout direction is fixed so Arabic does not mirror the positions.
func _build_power() -> void:
	btn_fix = Ui.button(Tr.t("power.fix", [SimRules.POWER_FIX_COST]), Vector2(300, 52), Color(1.0, 0.8, 0.25))
	btn_fix.layout_direction = Control.LAYOUT_DIRECTION_LTR
	btn_fix.position = Vector2(490, 146)
	btn_fix.size = Vector2(300, 52)
	btn_fix.visible = false
	btn_fix.pressed.connect(func(): power_fix.emit())
	add_child(btn_fix)
	btn_gen = Ui.button("", Vector2(250, 46), Color(0.4, 0.85, 0.55))
	btn_gen.layout_direction = Control.LAYOUT_DIRECTION_LTR
	btn_gen.position = Vector2(1280 - 250 - 14, 68)
	btn_gen.size = Vector2(250, 46)
	btn_gen.visible = false
	btn_gen.pressed.connect(_on_generator)
	add_child(btn_gen)
	lbl_gen = Ui.label(Tr.t("power.gen_on"), 17, Color(0.6, 1.0, 0.7), HORIZONTAL_ALIGNMENT_CENTER, false)
	lbl_gen.layout_direction = Control.LAYOUT_DIRECTION_LTR
	lbl_gen.position = Vector2(1280 - 250 - 14, 70)
	lbl_gen.size = Vector2(250, 30)
	lbl_gen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_gen.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	lbl_gen.add_theme_constant_override("outline_size", 6)
	lbl_gen.visible = false
	add_child(lbl_gen)


func _on_generator() -> void:
	if _gen_arm > 0.0:
		_gen_arm = 0.0
		power_generator.emit()
	else:
		_gen_arm = 3.0               # an expensive purchase: the second tap confirms


func _update_power(sim, delta: float) -> void:
	_gen_arm = maxf(0.0, _gen_arm - delta)
	var has_cuts: bool = sim.has_power_cuts()
	btn_gen.visible = has_cuts and not sim.has_generator
	lbl_gen.visible = has_cuts and sim.has_generator
	btn_fix.visible = has_cuts and sim.is_blackout()
	if btn_gen.visible:
		btn_gen.text = Tr.t("power.gen_confirm" if _gen_arm > 0.0 else "power.gen", [sim.GENERATOR_COST])
		btn_gen.modulate.a = 1.0 if sim.money >= sim.GENERATOR_COST else 0.55
	if btn_fix.visible:
		btn_fix.modulate.a = 1.0 if sim.money >= sim.POWER_FIX_COST else 0.55


static func tool_info(tid: String) -> Dictionary:
	match tid:
		"road":
			return {"icon": "road", "label": Tr.t("tool.road"), "cost": "$2", "color": Color(0.6, 0.65, 0.75), "tip": Tr.t("tip.road")}
		"avenue":
			return {"icon": "avenue", "label": Tr.t("tool.avenue"), "cost": "$5", "color": Color(1.0, 0.85, 0.3), "tip": Tr.t("tip.avenue")}
		"signal":
			return {"icon": "signal", "label": Tr.t("tool.signal"), "cost": "$%d" % D.TOOL_INFO["signal"]["cost"], "color": Color(0.4, 0.9, 0.5), "tip": Tr.t("tip.signal")}
		"round":
			return {"icon": "round", "label": Tr.t("tool.round"), "cost": "$%d" % D.TOOL_INFO["round"]["cost"], "color": Color(0.3, 0.8, 0.9), "tip": Tr.t("tip.round")}
		"bridge":
			return {"icon": "bridge", "label": Tr.t("tool.bridge"), "cost": "$%d" % D.TOOL_INFO["bridge"]["cost"], "color": Color(0.75, 0.55, 0.3), "tip": Tr.t("tip.bridge")}
		"oneway":
			return {"icon": "oneway", "label": Tr.t("tool.oneway"), "cost": "$1", "color": Color(0.9, 0.9, 0.95), "tip": Tr.t("tip.oneway")}
		"erase":
			return {"icon": "erase", "label": Tr.t("tool.erase"), "cost": Tr.t("tool.refund"), "color": Color(1.0, 0.4, 0.35), "tip": Tr.t("tip.erase")}
		"bay":
			return {"icon": "bay", "label": Tr.t("tool.bay"), "cost": "$%d+" % D.BAY_COST[0], "color": Color(0.55, 0.6, 1.0), "tip": Tr.t("tip.bay")}
		"turbo":
			return {"icon": "turbo", "label": Tr.t("tool.turbo"), "cost": "$%d+" % D.TURBO_COST[0], "color": Color(1.0, 0.6, 0.2), "tip": Tr.t("tip.turbo")}
	if tid.begins_with("g"):
		var ti := int(tid.substr(1))
		var t: Dictionary = D.TYPES[ti]
		var nm := Tr.t("type.%d" % ti)
		return {"icon": "t%d" % ti, "label": nm, "cost": "$%d" % t["cost"], "color": t["color"], "tip": Tr.t("tip.garage", [nm])}
	return {"icon": "", "label": tid, "cost": "", "color": Color.GRAY, "tip": ""}


## The toolbar price after the skill-tree discounts ("" = no discount, keep the normal text).
static func _price_text(sim, tid: String) -> String:
	var kind := ""
	var base := 0.0
	var plus := ""
	match tid:
		"road":
			kind = "road"
			base = float(D.TOOL_INFO["road"]["cost"])
		"avenue":
			kind = "road"
			base = float(D.TOOL_INFO["avenue"]["cost"])
		"bridge":
			kind = "bridge"
			base = float(D.TOOL_INFO["bridge"]["cost"])
		"bay":
			kind = "bay"
			base = float(D.BAY_COST[0])
			plus = "+"
		"turbo":
			kind = "turbo"
			base = float(D.TURBO_COST[0])
			plus = "+"
		_:
			if tid.begins_with("g"):
				kind = "garage"
				base = float(D.TYPES[int(tid.substr(1))]["cost"])
	if kind == "" or float(sim.price_k[kind]) >= 0.9999:
		return ""
	var eff: float = base * float(sim.price_k[kind])
	return "$%s%s" % [String.num(eff, 1).trim_suffix(".0") if eff < 10.0 else str(int(round(eff))), plus]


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
	if tid == "":
		for k in tool_buttons:
			tool_buttons[k].set_pressed_no_signal(false)
		lbl_hint.text = Tr.t("hint.pointer")
		_hint_t = 4.0
		return
	if tool_buttons.has(tid):
		tool_buttons[tid].set_pressed_no_signal(true)
		if tool_scroll != null and not tool_arrows.is_empty():
			tool_scroll.ensure_control_visible.call_deferred(tool_buttons[tid])
	var info := tool_info(tid)
	lbl_hint.text = "%s  -  %s" % [info["label"], info["tip"]]
	_hint_t = 5.0


func set_plan(active: bool, text: String, can_afford: bool) -> void:
	plan_ok.visible = active
	plan_no.visible = active
	plan_ok.disabled = not can_afford
	plan_text = text if active else ""
	if not active:
		_hint_t = 0.0


func set_speed(i: int) -> void:
	for k in speed_buttons.size():
		speed_buttons[k].set_pressed_no_signal(k + 1 == i)


func toast(text: String, secs: float = 2.6) -> void:
	lbl_toast.text = Tr.t(text)
	toast_t = secs


func update_hud(sim, delta: float) -> void:
	var h: float = sim.hour()
	var clock := "%02d:%02d" % [int(h), int((h - floor(h)) * 60.0)]
	if int(stage["duration"]) > 0:
		var left := maxi(0, int(stage["duration"] - sim.time))
		chip_time.set_value("%s  (%d:%02d)" % [clock, left / 60, left % 60], Ui.C_BAD if left < 30 else Color(0.93, 0.95, 1.0))
		_time_frac = clampf(float(sim.time) / float(stage["duration"]), 0.0, 1.0)
	else:
		chip_time.set_value(clock)
		_time_frac = 0.0
	if int(stage["goal"]) > 0:
		chip_served.set_value("%d/%d" % [sim.served, stage["goal"]], Ui.C_GOOD)
		_prog = clampf(float(sim.served) / float(stage["goal"]), 0.0, 1.0)
	else:
		chip_served.set_value("%d" % sim.served, Ui.C_GOOD)
		_prog = 0.0
	strip.queue_redraw()
	chip_money.set_value("$%d" % sim.money, Color(1.0, 0.85, 0.35))
	var hot_c: bool = sim.accidents >= int(stage["max_acc"]) - 1 and sim.accidents > 0
	chip_crash.set_value("%d/%d" % [sim.accidents, stage["max_acc"]], Ui.C_BAD if hot_c else Color(0.93, 0.95, 1.0))
	var hot_a: bool = sim.angry >= int(stage["max_angry"]) - 2 and sim.angry > 0
	chip_angry.set_value("%d/%d" % [sim.angry, stage["max_angry"]], Ui.C_BAD if hot_a else Color(0.93, 0.95, 1.0))
	var hot_k: bool = sim.cars.size() >= int(stage["max_cars"]) - 8
	chip_cars.set_value("%d/%d" % [sim.cars.size(), stage["max_cars"]], Ui.C_BAD if hot_k else Ui.C_DIM)
	for tid in tool_buttons:
		var nfree: int = sim.free_uses(tid)
		tool_buttons[tid].set_free(nfree, Tr.t("tool.free"))
		var pt: String = _price_text(sim, tid)
		if pt != "":
			tool_buttons[tid].set_base_cost(pt)
		tool_buttons[tid].modulate = Color(1, 1, 1, 1) if (nfree > 0 or sim.money >= tool_money(tid)) else Color(1, 1, 1, 0.5)
	if tool_arrows.size() == 2:
		var hb: HScrollBar = tool_scroll.get_h_scroll_bar()
		tool_arrows[0].modulate.a = 1.0 if tool_scroll.scroll_horizontal > 2 else 0.35
		tool_arrows[1].modulate.a = 1.0 if tool_scroll.scroll_horizontal < hb.max_value - hb.page - 2.0 else 0.35
	if toast_t > 0.0:
		toast_t -= delta
		lbl_toast.modulate.a = clampf(toast_t * 2.0, 0.0, 1.0)
	else:
		lbl_toast.modulate.a = 0.0
	if plan_text != "":
		lbl_hint.text = plan_text
		hint_panel.modulate.a = 1.0
	elif _hint_t > 0.0:
		_hint_t -= delta
		hint_panel.modulate.a = clampf(_hint_t, 0.0, 1.0)
	else:
		hint_panel.modulate.a = 0.0
	_update_power(sim, delta)
	if sim.is_blackout():
		lbl_event.text = "%s  %ds" % [Tr.t("hud.blackout"), int(ceil(sim.blackout_until - sim.time))]
		lbl_event.add_theme_color_override("font_color", Color(1.0, 0.8, 0.25))
	elif sim.is_festival():
		lbl_event.text = "%s  %ds" % [Tr.t("hud.festival"), int(ceil(sim.festival_until - sim.time))]
		lbl_event.add_theme_color_override("font_color", Color(1.0, 0.55, 0.9))
	else:
		lbl_event.text = ""
	lbl_fps.text = ("FPS %d" % Engine.get_frames_per_second()) if Save.get_setting("show_fps") else ""
