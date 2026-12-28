extends Control
## In-game HUD: top status bar with icon chips and progress strips, speed buttons, zoom buttons,
## bottom tool bar with icons, tool hint pill, toast messages and an optional FPS counter.

const D = preload("res://scripts/core/data.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const Save = preload("res://scripts/systems/save.gd")
const W = preload("res://scripts/ui/widgets.gd")
const Icons = preload("res://scripts/ui/icons.gd")

signal menu_pressed
signal speed_pressed(index: int)
signal plan_confirm
signal plan_cancel
signal plan_undo
signal power_fix
signal power_generator
signal tool_pressed(tool_id: String)
signal heat_toggled(on: bool)
signal zoom_pressed(dir: int)   # +1 in, -1 out, 0 = fit whole map

var stage: Dictionary = {}
var tool_buttons := {}
var tool_scroll: ScrollContainer
var tool_arrows: Array = []
var event_pill
## Power (only on stages with power cuts): one small round button in the top bar; what it offers opens below it on demand.
var btn_power: Button
var btn_heat: Button
var power_box: PanelContainer
var btn_fix: Button                 # restore the power now (only during a cut)
var btn_gen: Button                 # generator: no more cuts in this stage
var lbl_power: Label                # what is going on, first line of the box
var _power_state := ""
var _pulse := 0.0
var speed_buttons: Array = []
var chip_time
var chip_served
var chip_money
var chip_crash
var chip_angry
var chip_cars
var toast_pill
var pills: VBoxContainer
var _event := ""
var lbl_fps: Label
var lbl_hint: Label
var hint_panel: PanelContainer
var strip: Control
var _prog := 0.0
var _time_frac := 0.0
const PILL_Y := 70.0
var toast_t := 0.0
var _hint_t := 0.0
var plan_ok: Button
var plan_no: Button
var plan_un: Button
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
	var sid: int = stage["id"]
	if sid > 0:                      # only the number: the full name is in the intro and in the menu
		var num := Ui.label(str(sid), Ui.hs(20), Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER, false)
		num.custom_minimum_size = Vector2(38, 34)
		num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		num.add_theme_stylebox_override("normal", Ui.box(Color(1.0, 0.78, 0.25, 0.14), 9, Color(1.0, 0.78, 0.25, 0.55), 1))
		hb.add_child(num)
	chip_time = W.Chip.new("clock", Tr.t("hud.cap.time"), 134, Color(0.75, 0.85, 1.0))
	chip_served = W.Chip.new("flag", Tr.t("hud.cap.served"), 118, Ui.C_GOOD)
	chip_money = W.Chip.new("coin", Tr.t("hud.cap.money"), 106)
	chip_crash = W.Chip.new("crash", Tr.t("hud.cap.crash"), 96)
	chip_angry = W.Chip.new("angry", Tr.t("hud.cap.angry"), 96)
	chip_cars = W.Chip.new("car", Tr.t("hud.cap.cars"), 104, Color(0.55, 0.8, 1.0))
	for c in [chip_time, chip_served, chip_money, chip_crash, chip_angry, chip_cars]:
		hb.add_child(c)
	if bool(stage["power_cut"]):
		btn_power = PowerBtn.new()
		btn_power.pressed.connect(_toggle_power)
		hb.add_child(btn_power)
	if sid <= 0 or sid >= 3:              # the traffic view: on and off, up here so it never covers the map
		btn_heat = W.RoundBtn.new("heat", 48, 44)
		btn_heat.icon_scale = 0.56
		btn_heat.toggle_mode = true
		btn_heat.tooltip_text = Tr.t("tip.heat")
		btn_heat.toggled.connect(func(on: bool): heat_toggled.emit(on))
		hb.add_child(btn_heat)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(sp)
	# road plan: build / cancel (only while a plan is drawn); the price is shown in the hint line below
	plan_un = W.RoundBtn.new("undo", 48, 44)
	plan_un.visible = false
	plan_un.pressed.connect(func(): plan_undo.emit())
	hb.add_child(plan_un)
	plan_ok = _act_btn("check", Color(0.16, 0.6, 0.32))
	plan_ok.pressed.connect(func(): plan_confirm.emit())
	hb.add_child(plan_ok)
	plan_no = _act_btn("cross", Color(0.74, 0.24, 0.2))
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
	for b0 in [bmenu, btn_power, btn_heat, plan_un, plan_ok, plan_no] + speed_buttons:
		if b0 != null:
			(b0 as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# thin progress strips under the bar: served (green) and time used (amber)
	strip = W.Painter.new(_paint_strip)
	strip.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	strip.offset_top = 56
	strip.offset_bottom = 60
	add_child(strip)


## Filled button for the two decisions about a plan.
func _act_btn(icon: String, col: Color) -> Button:
	var b := W.RoundBtn.new(icon, 54, 44)
	b.icon_scale = 0.6
	b.add_theme_stylebox_override("normal", Ui.box(col, 10, Color(1, 1, 1, 0.55), 2))
	b.add_theme_stylebox_override("hover", Ui.box(col.lightened(0.15), 10, Color(1, 1, 1, 0.8), 2))
	b.add_theme_stylebox_override("pressed", Ui.box(col.darkened(0.15), 10, Color.WHITE, 2))
	b.add_theme_stylebox_override("disabled", Ui.box(Color(0.33, 0.36, 0.41), 10, Color(1, 1, 1, 0.15), 2))
	b.visible = false
	return b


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
	cc.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	cc.offset_top = -134
	cc.offset_bottom = -98
	cc.add_child(hint_panel)
	add_child(cc)

	pills = VBoxContainer.new()
	pills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pills.set_anchors_preset(Control.PRESET_CENTER_TOP)
	pills.offset_left = -500
	pills.offset_right = 500
	pills.offset_top = PILL_Y
	pills.add_theme_constant_override("separation", 6)
	add_child(pills)
	event_pill = W.Pill.new(Ui.hs(20))
	event_pill.visible = false
	pills.add_child(event_pill)
	toast_pill = W.Pill.new(Ui.hs(20))
	toast_pill.visible = false
	pills.add_child(toast_pill)
	_build_power()
	lbl_fps = Ui.label("", 16, Color(1, 1, 1, 0.8), -1, false)
	lbl_fps.position = Vector2(40, 66)
	lbl_fps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lbl_fps)


## The round power button: a bolt whose ring shows the state (grey = normal, pulsing amber = power cut, green = generator).
class PowerBtn extends Button:
	var state := "on"
	var pulse := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(44, 44)
		focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		add_child(W.Painter.new(_paint))

	func show_state(s: String, p: float) -> void:
		if s != state or s == "cut":
			state = s
			pulse = p
			get_child(0).queue_redraw()

	func _paint(ci: Control) -> void:
		var c: Vector2 = ci.size * 0.5
		var ring := Color(0.62, 0.68, 0.78)
		var bolt := Color(1.0, 0.84, 0.3)
		var fill := Color(0.267, 0.325, 0.4)
		match state:
			"cut":
				ring = Color(1.0, 0.72, 0.15)
				fill = Color(0.75, 0.2, 0.12).lerp(Color(0.95, 0.45, 0.1), pulse)
				bolt = Color.WHITE
				ci.draw_circle(c, 21.0, Color(1.0, 0.6, 0.1, 0.35 * pulse), true, -1.0, true)
			"gen":
				ring = Color(0.4, 0.95, 0.55)
				fill = Color(0.12, 0.42, 0.24)
		ci.draw_circle(c, 18.5, ring, true, -1.0, true)
		ci.draw_circle(c, 16.0, fill, true, -1.0, true)
		Icons.draw(ci, "power", c, 11.0, bolt)


func _build_power() -> void:
	if btn_power == null:
		return
	power_box = PanelContainer.new()
	power_box.layout_direction = Control.LAYOUT_DIRECTION_LTR
	power_box.add_theme_stylebox_override("panel", Ui.box(Color(0.12, 0.15, 0.2, 0.97), 14, Color(1.0, 0.8, 0.3, 0.5), 2))
	power_box.visible = false
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10)
	power_box.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)
	lbl_power = Ui.label("", Ui.hs(15), Ui.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, false)
	lbl_power.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_power.custom_minimum_size = Vector2(268, 0)
	v.add_child(lbl_power)
	btn_fix = Ui.button("", Vector2(268, 46), Color(1.0, 0.8, 0.25))
	btn_fix.pressed.connect(func():
		power_fix.emit()
		power_box.visible = false)
	v.add_child(btn_fix)
	btn_gen = Ui.button("", Vector2(268, 46), Color(0.4, 0.85, 0.55))
	btn_gen.pressed.connect(func():
		power_generator.emit()
		power_box.visible = false)
	v.add_child(btn_gen)
	add_child(power_box)


func _toggle_power() -> void:
	power_box.visible = not power_box.visible
	if power_box.visible:
		_power_state = ""
		power_box.reset_size()
		var x: float = btn_power.get_global_rect().get_center().x - power_box.size.x * 0.5
		power_box.position = Vector2(clampf(x, 8.0, size.x - 8.0 - power_box.size.x), 66.0)


## A tap on the map closes the power box again.
func close_popups() -> void:
	if power_box != null:
		power_box.visible = false


func _update_power(sim, delta: float) -> void:
	if btn_power == null:
		return
	_pulse += delta
	var cut: bool = sim.is_blackout()
	var state: String = "cut" if cut else ("gen" if sim.has_generator else "on")
	btn_power.show_state(state, 0.5 + 0.5 * sin(_pulse * 6.0))
	if not power_box.visible:
		return
	if state != _power_state:
		_power_state = state
		lbl_power.text = Tr.t("power.info." + state)
		btn_fix.text = Tr.t("power.fix", [sim.POWER_FIX_COST])
		btn_gen.text = Tr.t("power.gen", [sim.GENERATOR_COST])
		btn_fix.visible = cut
		btn_gen.visible = not sim.has_generator
		power_box.reset_size()
	btn_fix.disabled = sim.money < sim.POWER_FIX_COST
	btn_gen.disabled = sim.money < sim.GENERATOR_COST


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
		"radar", "rail", "stop", "tram":
			var col: Color = {"radar": Color(1.0, 0.8, 0.3), "rail": Color(0.75, 0.8, 0.88), "stop": Color(0.4, 0.78, 0.95), "tram": Color(1.0, 0.42, 0.36)}[tid]
			return {"icon": tid, "label": Tr.t("tool." + tid), "cost": "$%d" % D.TOOL_INFO[tid]["cost"], "color": col, "tip": Tr.t("tip." + tid)}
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
	var plus := "+" if tid == "bay" or tid == "turbo" else ""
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
			base = float(_next_step(sim, D.BAY_COST, true))
		"turbo":
			kind = "turbo"
			base = float(_next_step(sim, D.TURBO_COST, false))
		_:
			if tid.begins_with("g"):
				kind = "garage"
				base = float(D.TYPES[int(tid.substr(1))]["cost"])
	if kind == "" or (float(sim.price_k[kind]) >= 0.9999 and plus == ""):
		return ""
	var eff: float = base * float(sim.price_k[kind])
	return "$%s%s" % [String.num(eff, 1).trim_suffix(".0") if eff < 10.0 else str(int(round(eff))), plus]


## The cheapest upgrade any garage can get next (bays and turbo levels cost more each time).
static func _next_step(sim, steps: Array, bays: bool) -> int:
	var best := -1
	for g in sim.garages:
		var lvl: int = g.bays - 1 if bays else g.turbo
		if lvl < steps.size() and (best < 0 or int(steps[lvl]) < best):
			best = int(steps[lvl])
	return best if best >= 0 else int(steps[0])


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
	for k in tool_buttons:
		tool_buttons[k].set_pressed_no_signal(k == tid)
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
		plan_un.visible = false
		_hint_t = 0.0


func set_undo(on: bool) -> void:
	plan_un.visible = on


func set_speed(i: int) -> void:
	for k in speed_buttons.size():
		speed_buttons[k].set_pressed_no_signal(k + 1 == i)


## A short message under the top bar. `kind`: "info", "good" or "error".
func toast(text: String, secs: float = 2.6, kind: String = "info") -> void:
	toast_pill.lbl.text = Tr.t(text)
	var look: Array = {"info": ["flag", Color(0.5, 0.75, 1.0)], "good": ["check", Ui.C_GOOD], "work": ["gear", Color(1.0, 0.78, 0.3)], "error": ["warn", Color(1.0, 0.5, 0.42)]}[kind]
	toast_pill.set_look(look[0], look[1])
	toast_pill.visible = true
	toast_t = secs


func _show_event(id: String, icon: String, col: Color, until: float, now: float) -> void:
	if _event != id:
		_event = id
		event_pill.visible = id != ""
		if id != "":
			event_pill.set_look(icon, col)
	if id != "":
		event_pill.lbl.text = "%s  %s" % [Tr.t(id), Tr.t("hud.secs", [int(ceil(until - now))])]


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
	var hot_k: bool = sim.traffic() >= int(stage["max_cars"]) - 8
	chip_cars.set_value("%d/%d" % [sim.traffic(), stage["max_cars"]], Ui.C_BAD if hot_k else Ui.C_DIM)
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
		toast_pill.modulate.a = clampf(toast_t * 3.0, 0.0, 1.0)
		if toast_t <= 0.0:
			toast_pill.visible = false
	if plan_text != "":
		lbl_hint.text = plan_text
		hint_panel.modulate.a = 1.0
	elif _hint_t > 0.0:
		_hint_t -= delta
		hint_panel.modulate.a = clampf(_hint_t, 0.0, 1.0)
	else:
		hint_panel.modulate.a = 0.0
	_update_power(sim, delta)
	var box_open: bool = power_box != null and power_box.visible
	pills.position.y = power_box.position.y + power_box.size.y + 8.0 if box_open else PILL_Y
	var em = sim.emergency()
	if em != null and not em.late and (em.state == "go" or em.state == "call"):
		_show_event("hud." + em.kind + ("_road" if em.state == "call" else ""), "ambulance" if em.kind == "amb" else "firetruck", Color(1.0, 0.36, 0.32), sim.time + em.left, sim.time)
	elif sim.is_blackout() and not box_open:
		_show_event("hud.blackout", "bolt", Color(1.0, 0.8, 0.25), sim.blackout_until, sim.time)
	elif sim.is_festival():
		_show_event("hud.festival", "party", Color(1.0, 0.55, 0.9), sim.festival_until, sim.time)
	elif sim.commute.phase != "":
		_show_event("hud.rush_" + sim.commute.phase, "car", Color(1.0, 0.72, 0.35), sim.time + sim.commute.ends_in(sim), sim.time)
	else:
		_show_event("", "", Color.WHITE, 0.0, 0.0)
	lbl_fps.text = ("FPS %d" % Engine.get_frames_per_second()) if Save.get_setting("show_fps") else ""
