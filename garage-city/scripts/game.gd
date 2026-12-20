extends Node2D
## The playable stage: rendering, input, HUD and modal panels around a Sim.

const D = preload("res://scripts/data.gd")
const Sim = preload("res://scripts/sim.gd")
const Ui = preload("res://scripts/ui.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Save = preload("res://scripts/save.gd")

signal exit_menu
signal go_stage(id: int)

const MAP_OFF := Vector2(32, 48)
const CELL := D.CELL
const COLS := D.COLS
const ROWS := D.ROWS
const NC := D.COLS * D.ROWS
const MAP_W := D.COLS * D.CELL
const MAP_H := D.ROWS * D.CELL

const C_OUT := Color(0.106, 0.129, 0.188)
const C_GRASS := Color(0.80, 0.88, 0.70)
const C_GRASS2 := Color(0.77, 0.86, 0.67)
const C_WATER := Color(0.42, 0.68, 0.90)
const C_WATER2 := Color(0.55, 0.78, 0.95)
const C_ROAD := Color(0.27, 0.31, 0.38)
const C_AVE := Color(0.19, 0.22, 0.29)
const C_CURB := Color(0.62, 0.67, 0.76)
const C_LANE := Color(0.72, 0.76, 0.84, 0.8)
const HOUSE_COLS := [Color(0.95, 0.80, 0.62), Color(0.93, 0.72, 0.72), Color(0.78, 0.86, 0.95), Color(0.88, 0.85, 0.66), Color(0.82, 0.76, 0.92)]
const DRAG_TOOLS := ["road", "avenue", "erase", "bridge"]

var stage_id := 1
var stage: Dictionary = {}
var sim
var tool := "road"
var speed := 1
var phase := "intro"   # intro | play | result
var hover := Vector2i(-1, -1)
var dragging := false
var drag_tool := ""
var last_cell := Vector2i(-1, -1)
var popups: Array = []
var fx: Array = []
var shake := 0.0
var shake_off := Vector2.ZERO
var anim_t := 0.0
var night := false
var fog := false
var rain := false
var modal: Control = null
var _font: Font
var _sb := StyleBoxFlat.new()
var _last_msg := ""
var _last_msg_t := -10.0
var _first_crash := true
var _first_angry := true

# ui refs
var ui_root: Control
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
var toast_t := 0.0
var btn_snd: Button
var players: Array = []
var _player_i := 0


func _ready() -> void:
	Save.load_data()
	_font = ThemeDB.fallback_font
	stage = D.stage_by_id(stage_id)
	sim = Sim.new()
	sim.setup(stage, randi())
	sim.popup.connect(_on_popup)
	sim.sfx.connect(_play)
	sim.toast.connect(_toast)
	sim.crashed.connect(_on_crash)
	var w: String = stage["weather"]
	night = w == "night" or w == "nightfog"
	fog = w == "fog" or w == "nightfog"
	rain = w == "rain"
	tool = stage["tools"][0]
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	_build_ui()
	_select_tool(tool)
	_show_intro()


# ------------------------------------------------------------------ audio / fx
func _play(sfx_name: String) -> void:
	if Save.muted():
		return
	var p: AudioStreamPlayer = players[_player_i]
	_player_i = (_player_i + 1) % players.size()
	p.stream = Sfx.get_sound(sfx_name)
	p.play()


func _on_popup(pos: Vector2, text: String, color: Color) -> void:
	popups.append({"pos": pos, "text": text, "color": color, "age": 0.0})


func _on_crash(pos: Vector2) -> void:
	fx.append({"pos": pos, "age": 0.0})
	shake = 0.35
	if _first_crash:
		_first_crash = false
		_toast("Crash! Use a Signal or Roundabout on busy junctions")


func _toast(text: String, secs: float = 2.6) -> void:
	lbl_toast.text = text
	toast_t = secs


# ------------------------------------------------------------------ ui
func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui_root = Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.theme = Ui.theme()
	layer.add_child(ui_root)

	# top bar
	var top := PanelContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.custom_minimum_size = Vector2(0, 46)
	top.add_theme_stylebox_override("panel", Ui.box(Ui.C_PANEL, 0))
	ui_root.add_child(top)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	top.add_child(hb)
	var bmenu := Ui.button("Menu", Vector2(64, 36))
	bmenu.pressed.connect(_on_menu_pressed)
	hb.add_child(bmenu)
	lbl_name = _stat("", 190, Ui.C_ACCENT)
	lbl_name.text = ("%d  %s" % [stage["id"], stage["name"]]) if stage["id"] > 0 else stage["name"]
	hb.add_child(lbl_name)
	lbl_time = _stat("", 125, Ui.C_TEXT)
	hb.add_child(lbl_time)
	lbl_served = _stat("", 125, Ui.C_GOOD)
	hb.add_child(lbl_served)
	lbl_money = _stat("", 90, Color(1.0, 0.85, 0.35))
	hb.add_child(lbl_money)
	lbl_crash = _stat("", 100, Ui.C_TEXT)
	hb.add_child(lbl_crash)
	lbl_angry = _stat("", 100, Ui.C_TEXT)
	hb.add_child(lbl_angry)
	lbl_cars = _stat("", 100, Ui.C_DIM)
	hb.add_child(lbl_cars)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sp)
	var names := ["II", "1x", "2x", "3x"]
	for i in 4:
		var b := Ui.button(names[i], Vector2(44, 36))
		b.toggle_mode = true
		b.pressed.connect(_set_speed.bind(i))
		hb.add_child(b)
		speed_buttons.append(b)
	btn_snd = Ui.button("Mute", Vector2(76, 36))
	btn_snd.pressed.connect(_toggle_sound)
	hb.add_child(btn_snd)
	_refresh_speed_buttons()
	_refresh_snd()

	# bottom toolbar
	var bottom := PanelContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.custom_minimum_size = Vector2(0, 64)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.add_theme_stylebox_override("panel", Ui.box(Ui.C_PANEL, 0))
	ui_root.add_child(bottom)
	var bh := HBoxContainer.new()
	bh.alignment = BoxContainer.ALIGNMENT_CENTER
	bh.add_theme_constant_override("separation", 6)
	bottom.add_child(bh)
	var group := ButtonGroup.new()
	for tid in stage["tools"]:
		var info := _tool_info(tid)
		var b := Ui.button("%s\n%s" % [info["label"], info["cost"]], Vector2(78, 54), info["color"])
		b.toggle_mode = true
		b.button_group = group
		b.add_theme_font_size_override("font_size", 14)
		b.tooltip_text = info["tip"]
		b.pressed.connect(_select_tool.bind(tid))
		bh.add_child(b)
		tool_buttons[tid] = b

	lbl_toast = Ui.label("", 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_toast.position = Vector2(340, 58)
	lbl_toast.size = Vector2(600, 30)
	lbl_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	lbl_toast.add_theme_constant_override("outline_size", 6)
	ui_root.add_child(lbl_toast)


func _stat(text: String, w: float, color: Color) -> Label:
	var l := Ui.label(text, 17, color)
	l.custom_minimum_size = Vector2(w, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func _tool_info(tid: String) -> Dictionary:
	match tid:
		"road":
			return {"label": "Road", "cost": "$2", "color": Color(0.6, 0.65, 0.75), "tip": "Drag to draw streets"}
		"avenue":
			return {"label": "Avenue", "cost": "$5", "color": Color(1.0, 0.85, 0.3), "tip": "Fast roads (also upgrades streets)"}
		"signal":
			return {"label": "Signal", "cost": "$25", "color": Color(0.4, 0.9, 0.5), "tip": "Traffic light for a junction (no crashes)"}
		"round":
			return {"label": "Roundabout", "cost": "$50", "color": Color(0.3, 0.8, 0.9), "tip": "Roundabout for a junction (no crashes, keeps flowing)"}
		"bridge":
			return {"label": "Bridge", "cost": "$60", "color": Color(0.75, 0.55, 0.3), "tip": "Cross water, or cross another road without a junction"}
		"erase":
			return {"label": "Erase", "cost": "refund", "color": Color(1.0, 0.4, 0.35), "tip": "Remove roads (click a garage to sell it)"}
		"bay":
			return {"label": "+Bay", "cost": "$70+", "color": Color(0.55, 0.6, 1.0), "tip": "Add a service bay to a garage"}
		"turbo":
			return {"label": "Turbo", "cost": "$80+", "color": Color(1.0, 0.6, 0.2), "tip": "Faster service for a garage"}
	if tid.begins_with("g"):
		var t: Dictionary = D.TYPES[int(tid.substr(1))]
		return {"label": t["name"], "cost": "$%d" % t["cost"], "color": t["color"], "tip": "Build a %s garage (2x2)" % t["name"]}
	return {"label": tid, "cost": "", "color": Color.GRAY, "tip": ""}


func _select_tool(tid: String) -> void:
	tool = tid
	if tool_buttons.has(tid):
		tool_buttons[tid].set_pressed_no_signal(true)
	_play("click")


func _set_speed(i: int) -> void:
	speed = i
	_refresh_speed_buttons()
	_play("click")


func _refresh_speed_buttons() -> void:
	for i in speed_buttons.size():
		speed_buttons[i].set_pressed_no_signal(i == speed)


func _toggle_sound() -> void:
	Save.set_muted(not Save.muted())
	_refresh_snd()


func _refresh_snd() -> void:
	btn_snd.text = "Mute" if not Save.muted() else "Unmute"


func _on_menu_pressed() -> void:
	if phase == "play":
		_show_pause()


func _modal(title: String, body: String, buttons: Array, extra: Control = null) -> void:
	_close_modal()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(600, 0)
	center.add_child(panel)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 26)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)
	v.add_child(Ui.label(title, 36, Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	if body != "":
		var l := Ui.label(body, 19, Ui.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(540, 0)
		v.add_child(l)
	if extra != null:
		v.add_child(extra)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 12)
	for bd in buttons:
		var b := Ui.button(bd[0], Vector2(150, 52))
		b.pressed.connect(bd[1])
		hb.add_child(b)
	v.add_child(hb)
	ui_root.add_child(dim)
	modal = dim


func _close_modal() -> void:
	if modal != null:
		modal.queue_free()
		modal = null


func _goal_text() -> String:
	var s := ""
	if int(stage["goal"]) > 0:
		s += "Goal: serve %d cars" % int(stage["goal"])
		s += " in %d:%02d" % [int(stage["duration"]) / 60, int(stage["duration"]) % 60]
	else:
		s += "Goal: survive and serve as many cars as you can"
	s += "\nLose at %d crashes, %d angry drivers, or a traffic gridlock" % [int(stage["max_acc"]), int(stage["max_angry"])]
	return s


func _show_intro() -> void:
	phase = "intro"
	var title: String = ("Stage %d: %s" % [stage["id"], stage["name"]]) if stage["id"] > 0 else "Endless City"
	_modal(title, "%s\n\n%s" % [stage["tip"], _goal_text()], [["Start", _start_play]])


func _start_play() -> void:
	_close_modal()
	phase = "play"
	speed = 1
	_refresh_speed_buttons()
	_play("click")


var _prev_speed := 1


func _show_pause() -> void:
	_prev_speed = maxi(speed, 1)
	speed = 0
	_refresh_speed_buttons()
	_modal("Paused", "%s\n\n%s" % [stage["tip"], _goal_text()], [
		["Resume", _resume],
		["Restart", _restart],
		["Menu", _to_menu],
	])


func _resume() -> void:
	_close_modal()
	speed = _prev_speed
	_refresh_speed_buttons()


func _restart() -> void:
	go_stage.emit(stage_id)


func _to_menu() -> void:
	exit_menu.emit()


func _next() -> void:
	go_stage.emit(stage_id + 1)


func _show_result() -> void:
	phase = "result"
	speed = 0
	_refresh_speed_buttons()
	var win: bool = sim.win
	_play("win" if win else "lose")
	var lines := "Served: %d    Crashes: %d    Angry: %d\nAverage wait: %.1fs" % [sim.served, sim.accidents, sim.angry, sim.avg_wait()]
	var buttons: Array = []
	var extra: Control = null
	var title := "Stage complete!"
	if stage["id"] == 0:
		title = "Game over"
		Save.set_best_endless(sim.served)
		lines = "%s\nScore: %d cars served   (best %d)\n%s" % [sim.lose_reason, sim.served, Save.best_endless(), lines]
		buttons = [["Retry", _restart], ["Menu", _to_menu]]
	elif win:
		var n: int = sim.stars()
		Save.set_stars(stage_id, n)
		extra = CenterContainer.new()
		extra.add_child(Ui.StarRow.new(n, 24.0))
		if n < 3:
			lines += "\n" + ("3 stars: no crashes, <=2 angry drivers, avg wait <= %ds" % int(stage["star_wait"]) if n == 2 else "2 stars: no crashes and at most 2 angry drivers")
		buttons = [["Retry", _restart]]
		if stage_id < D.STAGES.size():
			buttons.append(["Next stage", _next])
		buttons.append(["Menu", _to_menu])
	else:
		title = "Stage failed"
		lines = "%s\n\n%s" % [sim.lose_reason, lines]
		buttons = [["Retry", _restart], ["Menu", _to_menu]]
	_modal(title, lines, buttons, extra)


# ------------------------------------------------------------------ input
func _cell_at(p: Vector2) -> Vector2i:
	var q := p - MAP_OFF
	return Vector2i(int(floor(q.x / CELL)), int(floor(q.y / CELL)))


func _unhandled_input(event: InputEvent) -> void:
	if phase != "play":
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_press(mb.position, "")
			else:
				_release()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_press(mb.position, "erase")
			else:
				_release()
	elif event is InputEventMouseMotion:
		_motion((event as InputEventMouseMotion).position)
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.keycode:
				KEY_SPACE:
					_set_speed(0 if speed != 0 else 1)
				KEY_1:
					_set_speed(1)
				KEY_2:
					_set_speed(2)
				KEY_3:
					_set_speed(3)
				KEY_ESCAPE:
					_show_pause()


func _press(p: Vector2, override: String) -> void:
	var c := _cell_at(p)
	hover = c
	if not sim.inb(c.x, c.y):
		return
	var t := override if override != "" else tool
	drag_tool = t
	dragging = true
	last_cell = c
	if t.begins_with("g"):
		return
	_apply(t, c, true)
	if not DRAG_TOOLS.has(t):
		dragging = false


func _motion(p: Vector2) -> void:
	var c := _cell_at(p)
	hover = c
	if not dragging or not DRAG_TOOLS.has(drag_tool):
		return
	if not sim.inb(c.x, c.y) or c == last_cell:
		return
	var cur := last_cell
	var guard := 0
	while cur != c and guard < 64:
		guard += 1
		var dx := c.x - cur.x
		var dy := c.y - cur.y
		if absi(dx) >= absi(dy):
			cur.x += signi(dx)
		else:
			cur.y += signi(dy)
		_apply(drag_tool, cur, false)
	last_cell = c


func _release() -> void:
	if dragging and drag_tool.begins_with("g"):
		var tl := _ghost_tl()
		var msg: String = sim.build(drag_tool, tl.x, tl.y)
		_report(msg)
	dragging = false


func _ghost_tl() -> Vector2i:
	return Vector2i(hover.x, hover.y - 1)


func _apply(t: String, c: Vector2i, first: bool) -> void:
	if t == "erase" and not first and sim.bld[sim.idx(c.x, c.y)] >= 0:
		return
	var msg: String = sim.build(t, c.x, c.y)
	_report(msg)


func _report(msg: String) -> void:
	if msg == "" or msg == "skip":
		return
	var now := Time.get_ticks_msec() / 1000.0
	if msg == _last_msg and now - _last_msg_t < 1.5:
		return
	_last_msg = msg
	_last_msg_t = now
	_toast(msg, 2.0)


# ------------------------------------------------------------------ loop
func _process(delta: float) -> void:
	anim_t += delta
	if phase == "play" and speed > 0:
		var remain := delta * float(speed)
		while remain > 0.0:
			var s := minf(remain, 0.05)
			sim.update(s)
			remain -= s
		if sim.over:
			_show_result()
	var i := 0
	while i < popups.size():
		popups[i]["age"] += delta
		if popups[i]["age"] > 1.3:
			popups.remove_at(i)
		else:
			i += 1
	i = 0
	while i < fx.size():
		fx[i]["age"] += delta
		if fx[i]["age"] > 0.7:
			fx.remove_at(i)
		else:
			i += 1
	shake = maxf(0.0, shake - delta)
	shake_off = Vector2(randf() - 0.5, randf() - 0.5) * shake * 14.0
	if toast_t > 0.0:
		toast_t -= delta
		lbl_toast.modulate.a = clampf(toast_t * 2.0, 0.0, 1.0)
	else:
		lbl_toast.modulate.a = 0.0
	_update_hud()
	queue_redraw()


func _update_hud() -> void:
	var h: float = sim.hour()
	var clock := "%02d:%02d" % [int(h), int((h - floor(h)) * 60.0)]
	if int(stage["duration"]) > 0:
		var left := maxi(0, int(stage["duration"] - sim.time))
		lbl_time.text = "%s  (%d:%02d)" % [clock, left / 60, left % 60]
		lbl_time.add_theme_color_override("font_color", Ui.C_BAD if left < 30 else Ui.C_TEXT)
	else:
		lbl_time.text = clock
	if int(stage["goal"]) > 0:
		lbl_served.text = "Served %d/%d" % [sim.served, stage["goal"]]
	else:
		lbl_served.text = "Served %d" % sim.served
	lbl_money.text = "$%d" % sim.money
	lbl_crash.text = "Crash %d/%d" % [sim.accidents, stage["max_acc"]]
	lbl_crash.add_theme_color_override("font_color", Ui.C_BAD if sim.accidents >= int(stage["max_acc"]) - 1 and sim.accidents > 0 else Ui.C_TEXT)
	lbl_angry.text = "Angry %d/%d" % [sim.angry, stage["max_angry"]]
	lbl_angry.add_theme_color_override("font_color", Ui.C_BAD if sim.angry >= int(stage["max_angry"]) - 2 and sim.angry > 0 else Ui.C_TEXT)
	lbl_cars.text = "Cars %d/%d" % [sim.cars.size(), stage["max_cars"]]
	lbl_cars.add_theme_color_override("font_color", Ui.C_BAD if sim.cars.size() >= int(stage["max_cars"]) - 8 else Ui.C_DIM)
	for tid in tool_buttons:
		var cost := _tool_money(tid)
		tool_buttons[tid].modulate = Color(1, 1, 1, 1) if sim.money >= cost else Color(1, 1, 1, 0.5)


func _tool_money(tid: String) -> int:
	if D.TOOL_INFO.has(tid):
		var c: int = D.TOOL_INFO[tid]["cost"]
		if tid == "bay":
			return D.BAY_COST[0]
		if tid == "turbo":
			return D.TURBO_COST[0]
		return c
	if tid.begins_with("g"):
		return D.TYPES[int(tid.substr(1))]["cost"]
	return 0


# ------------------------------------------------------------------ drawing
func _tx(pos: Vector2 = Vector2.ZERO, rot: float = 0.0) -> void:
	draw_set_transform(MAP_OFF + shake_off + pos, rot, Vector2.ONE)


func _rr(r: Rect2, color: Color, radius: int = 4) -> void:
	_sb.bg_color = color
	_sb.set_corner_radius_all(radius)
	draw_style_box(_sb, r)


func _txt(pos: Vector2, text: String, size: int, color: Color, width: float = -1.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(_font, pos, text, align as HorizontalAlignment, width, size, color)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(0, 0, 1280, 720), C_OUT)
	_tx()
	_draw_ground()
	_draw_roads()
	_draw_controls()
	if night:
		draw_rect(Rect2(0, 0, MAP_W, MAP_H), Color(0.03, 0.05, 0.18, 0.5))
	_draw_buildings()
	_draw_cars()
	_draw_fx()
	if fog:
		_draw_fog()
	if rain:
		_draw_rain()
	_draw_ghost()
	_draw_popups()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_ground() -> void:
	draw_rect(Rect2(0, 0, MAP_W, MAP_H), C_GRASS)
	for y in ROWS:
		for x in COLS:
			var i: int = y * COLS + x
			var r := Rect2(x * CELL, y * CELL, CELL, CELL)
			if sim.terrain[i] == 1:
				draw_rect(r, C_WATER)
				var ph := anim_t * 1.3 + float(x * 7 + y * 3)
				var wy: float = y * CELL + CELL * 0.5 + sin(ph) * 3.0
				draw_line(Vector2(x * CELL + 8, wy), Vector2(x * CELL + 20, wy), C_WATER2, 2.0)
				draw_line(Vector2(x * CELL + 22, wy + 9), Vector2(x * CELL + 31, wy + 9), C_WATER2, 2.0)
			else:
				if (x + y) % 2 == 0:
					draw_rect(r, C_GRASS2)
				if sim.terrain[i] == 2:
					var c := Vector2((x + 0.5) * CELL, (y + 0.55) * CELL)
					draw_colored_polygon(PackedVector2Array([c + Vector2(-14, 8), c + Vector2(-8, -10), c + Vector2(6, -13), c + Vector2(15, 2), c + Vector2(10, 11)]), Color(0.52, 0.55, 0.6))
					draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -10), c + Vector2(6, -13), c + Vector2(2, -2), c + Vector2(-6, -1)]), Color(0.66, 0.69, 0.74))


func _road_at(x: int, y: int) -> bool:
	return x >= 0 and x < COLS and y >= 0 and y < ROWS and sim.road[y * COLS + x] > 0


func _draw_roads() -> void:
	for y in ROWS:
		for x in COLS:
			var i: int = y * COLS + x
			if sim.road[i] == 0:
				continue
			var r := Rect2(x * CELL, y * CELL, CELL, CELL)
			if sim.ctrl[i] != 3:
				draw_rect(r, C_ROAD if sim.road[i] == 1 else C_AVE)
				if not _road_at(x, y - 1):
					draw_line(r.position, r.position + Vector2(CELL, 0), C_CURB, 3.0)
				if not _road_at(x, y + 1):
					draw_line(r.position + Vector2(0, CELL), r.position + Vector2(CELL, CELL), C_CURB, 3.0)
				if not _road_at(x - 1, y):
					draw_line(r.position, r.position + Vector2(0, CELL), C_CURB, 3.0)
				if not _road_at(x + 1, y):
					draw_line(r.position + Vector2(CELL, 0), r.position + Vector2(CELL, CELL), C_CURB, 3.0)
			var c := Vector2((x + 0.5) * CELL, (y + 0.5) * CELL)
			var col := C_LANE if sim.road[i] == 1 else Color(1.0, 0.85, 0.3, 0.9)
			if _road_at(x + 1, y):
				if sim.road[i] == 1:
					draw_dashed_line(c, c + Vector2(CELL, 0), col, 1.5, 5.0)
				else:
					draw_line(c, c + Vector2(CELL, 0), col, 2.0)
			if _road_at(x, y + 1):
				if sim.road[i] == 1:
					draw_dashed_line(c, c + Vector2(0, CELL), col, 1.5, 5.0)
				else:
					draw_line(c, c + Vector2(0, CELL), col, 2.0)
			if sim.blocked[i] > sim.time:
				draw_rect(r, Color(1.0, 0.6, 0.1, 0.35))
				for k in range(-2, 3):
					draw_line(r.position + Vector2(k * 10, CELL), r.position + Vector2(k * 10 + CELL, 0), Color(1, 1, 1, 0.7), 4.0)
				for corner in [Vector2(6, 6), Vector2(CELL - 6, CELL - 6)]:
					draw_colored_polygon(PackedVector2Array([r.position + corner + Vector2(0, -6), r.position + corner + Vector2(-5, 5), r.position + corner + Vector2(5, 5)]), Color(1.0, 0.45, 0.05))


func _draw_controls() -> void:
	for y in ROWS:
		for x in COLS:
			var i: int = y * COLS + x
			if sim.road[i] == 0:
				continue
			var c := Vector2((x + 0.5) * CELL, (y + 0.5) * CELL)
			var ct: int = sim.ctrl[i]
			if ct == 1:
				var st: int = sim.signal_state(i)
				var gc := Color(0.35, 0.95, 0.45)
				var rc := Color(0.95, 0.25, 0.2)
				var h_col := gc if st == 0 else rc
				var v_col := gc if st == 1 else rc
				draw_circle(c, 5.0, Color(0.1, 0.12, 0.16))
				for s in [-1.0, 1.0]:
					draw_circle(c + Vector2(s * 15.0, 0), 3.5, h_col)
					draw_circle(c + Vector2(0, s * 15.0), 3.5, v_col)
			elif ct == 2:
				draw_circle(c, 16.0, Color(0.55, 0.62, 0.74))
				draw_circle(c, 11.5, Color(0.3, 0.55, 0.3))
				draw_circle(c, 7.5, Color(0.38, 0.65, 0.36))
				for k in 4:
					var a := anim_t * 1.2 + k * PI * 0.5
					draw_circle(c + Vector2(cos(a), sin(a)) * 13.6, 1.8, Color(1, 1, 1, 0.9))
			elif ct == 3:
				var hz := _road_at(x - 1, y) or _road_at(x + 1, y) or (not _road_at(x, y - 1) and not _road_at(x, y + 1))
				var vt := _road_at(x, y - 1) or _road_at(x, y + 1)
				var deck := Color(0.70, 0.54, 0.34)
				var rail := Color(0.38, 0.27, 0.16)
				var r := Rect2(x * CELL, y * CELL, CELL, CELL)
				if hz:
					draw_rect(Rect2(r.position.x, r.position.y + 5, CELL, CELL - 10), deck)
					draw_line(r.position + Vector2(0, 5), r.position + Vector2(CELL, 5), rail, 3.0)
					draw_line(r.position + Vector2(0, CELL - 5), r.position + Vector2(CELL, CELL - 5), rail, 3.0)
				if vt:
					draw_rect(Rect2(r.position.x + 5, r.position.y, CELL - 10, CELL), deck)
					draw_line(r.position + Vector2(5, 0), r.position + Vector2(5, CELL), rail, 3.0)
					draw_line(r.position + Vector2(CELL - 5, 0), r.position + Vector2(CELL - 5, CELL), rail, 3.0)
				if hz and vt:
					draw_rect(Rect2(r.position.x + 5, r.position.y + 5, CELL - 10, CELL - 10), deck)
				for k in 4:
					if hz:
						draw_line(r.position + Vector2(5 + k * 9, 6), r.position + Vector2(5 + k * 9, CELL - 6), Color(0.55, 0.4, 0.24), 1.5)
			elif sim.nbr_count(i) >= 3:
				var a := 0.5 + 0.3 * sin(anim_t * 4.0)
				var p := Vector2(x * CELL + CELL - 8, y * CELL + 8)
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -5), p + Vector2(-5, 4), p + Vector2(5, 4)]), Color(1.0, 0.85, 0.2, a))


func _draw_buildings() -> void:
	for b in sim.buildings:
		if b.removed:
			continue
		if b.kind == "house":
			_draw_house(b)
		else:
			_draw_garage(b)


func _door_marks(b, color: Color) -> void:
	for dc in sim.doors_of(b):
		for yy in range(b.y, b.y + b.h):
			for xx in range(b.x, b.x + b.w):
				for d in 4:
					var nx: int = xx + sim.DX[d]
					var ny: int = yy + sim.DY[d]
					if sim.idx(nx, ny) == dc if sim.inb(nx, ny) else false:
						var p := Vector2((xx + 0.5) * CELL, (yy + 0.5) * CELL) + Vector2(sim.DX[d], sim.DY[d]) * (CELL * 0.5 - 2.0)
						draw_circle(p, 3.5, color)


func _draw_house(b) -> void:
	var x0: float = b.x * CELL
	var y0: float = b.y * CELL
	var col: Color = HOUSE_COLS[(b.x * 7 + b.y * 13) % HOUSE_COLS.size()]
	_rr(Rect2(x0 + 6, y0 + 8, CELL - 10, CELL - 10), Color(0, 0, 0, 0.18), 6)
	_rr(Rect2(x0 + 5, y0 + 5, CELL - 10, CELL - 10), col, 6)
	_rr(Rect2(x0 + 9, y0 + 9, CELL - 18, CELL - 18), col.darkened(0.25), 4)
	draw_rect(Rect2(x0 + 22, y0 + 10, 4, 6), col.darkened(0.45))
	_door_marks(b, Color(1, 1, 1, 0.9))
	var n: int = mini(b.pending.size(), 6)
	for k in n:
		var r = b.pending[k]
		var c := Vector2(x0 + CELL * 0.5 + (k - (n - 1) * 0.5) * 14.0, y0 - 7)
		var tc: Color = D.TYPES[r.type]["color"]
		draw_circle(c, 6.5, Color(0, 0, 0, 0.45))
		draw_circle(c, 5.0, tc)
		var frac: float = clampf(r.p / r.pm, 0.0, 1.0)
		var rc := Color(0.4, 0.95, 0.5).lerp(Color(1.0, 0.25, 0.2), 1.0 - frac)
		draw_arc(c, 8.0, -PI / 2.0, -PI / 2.0 + TAU * frac, 16, rc, 2.5)
		if r.em:
			draw_rect(Rect2(c.x - 1, c.y - 3.5, 2, 7), Color(0.9, 0.1, 0.1))
			draw_rect(Rect2(c.x - 3.5, c.y - 1, 7, 2), Color(0.9, 0.1, 0.1))
	if sim.doors_of(b).is_empty():
		var a := 0.6 + 0.4 * sin(anim_t * 5.0)
		var c2 := Vector2(x0 + CELL - 4, y0 + 4)
		draw_circle(c2, 7.0, Color(0.95, 0.25, 0.2, a))
		_txt(c2 + Vector2(-5, 5), "!", 14, Color.WHITE, 10.0, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_garage(b) -> void:
	var x0: float = b.x * CELL
	var y0: float = b.y * CELL
	var w: float = b.w * CELL
	var tcol: Color = D.TYPES[b.type]["color"]
	_rr(Rect2(x0 + 4, y0 + 6, w - 4, w - 4), Color(0, 0, 0, 0.2), 8)
	_rr(Rect2(x0 + 2, y0 + 2, w - 6, w - 6), Color(0.19, 0.22, 0.29), 8)
	_rr(Rect2(x0 + 5, y0 + 5, w - 12, 28), tcol, 6)
	var tc := Color(0.1, 0.12, 0.18) if b.type == D.T_ER or b.type == D.T_WASH else Color.WHITE
	_txt(Vector2(x0 + 5, y0 + 27), D.TYPES[b.type]["short"], 24, tc, w - 12, HORIZONTAL_ALIGNMENT_CENTER)
	if b.type == D.T_ER:
		draw_rect(Rect2(x0 + 12, y0 + 18, 14, 4), Color(0.9, 0.1, 0.1))
	for i in b.bays:
		var bx: float = x0 + 8 + i * 16.5
		_rr(Rect2(bx, y0 + 38, 14, 28), Color(0.1, 0.12, 0.17), 3)
		if i < b.active.size():
			var a: Dictionary = b.active[i]
			var frac: float = clampf(a["t"] / a["tot"], 0.0, 1.0)
			var hh: float = 26.0 * frac
			_rr(Rect2(bx + 1, y0 + 39 + (26.0 - hh), 12, maxf(hh, 2.0)), tcol.lightened(0.1), 2)
	for k in b.parked.size():
		draw_circle(Vector2(x0 + w - 12 - k * 9, y0 + 36), 3.2, Color(1, 1, 1, 0.9))
	for k in b.turbo:
		draw_colored_polygon(PackedVector2Array([Vector2(x0 + w - 9, y0 + 50 + k * 8), Vector2(x0 + w - 15, y0 + 55 + k * 8), Vector2(x0 + w - 3, y0 + 55 + k * 8)]), Color(1.0, 0.8, 0.2))
	var load: int = b.used() + b.incoming
	if load >= b.cap():
		var a2 := 0.55 + 0.4 * sin(anim_t * 6.0)
		draw_rect(Rect2(x0 + 1, y0 + 1, w - 4, w - 4), Color(1.0, 0.3, 0.25, a2), false, 3.0)
	if b.flash > 0.0:
		draw_rect(Rect2(x0 + 1, y0 + 1, w - 4, w - 4), Color(1, 1, 1, b.flash * 0.8), false, 3.0)
	_door_marks(b, tcol)


func _draw_cars() -> void:
	for c in sim.cars:
		var tcol: Color = D.TYPES[c.type]["color"]
		var crashed: bool = c.crash_until >= 0.0
		var body: Color = tcol if not crashed else tcol.darkened(0.5)
		_tx(c.pos, c.angle)
		if night and not crashed:
			draw_colored_polygon(PackedVector2Array([Vector2(8, -3), Vector2(34, -12), Vector2(34, 12), Vector2(8, 3)]), Color(1.0, 0.95, 0.6, 0.16))
		_rr(Rect2(-8, -4, 17, 11), Color(0, 0, 0, 0.22), 3)
		_rr(Rect2(-8, -5, 16, 10), body, 3)
		_rr(Rect2(0, -4, 5, 8), Color(0.15, 0.2, 0.3, 0.9), 2)
		draw_rect(Rect2(7, -4, 2, 2), Color(1, 0.95, 0.6))
		draw_rect(Rect2(7, 2, 2, 2), Color(1, 0.95, 0.6))
		if c.em and not crashed:
			var fl := int(anim_t * 8.0) % 2 == 0
			draw_rect(Rect2(-3, -4, 3, 3), Color(1, 0.1, 0.1) if fl else Color(0.2, 0.3, 1.0))
			draw_rect(Rect2(-3, 1, 3, 3), Color(0.2, 0.3, 1.0) if fl else Color(1, 0.1, 0.1))
		_tx()
		if crashed:
			for k in 3:
				var ph := fmod(anim_t * 0.8 + k * 0.33, 1.0)
				draw_circle(c.pos + Vector2(sin(ph * 6.0 + k) * 4.0, -8.0 - ph * 18.0), 4.0 + ph * 4.0, Color(0.25, 0.25, 0.28, 0.5 * (1.0 - ph)))
			if int(anim_t * 4.0) % 2 == 0:
				draw_colored_polygon(PackedVector2Array([c.pos + Vector2(0, -16), c.pos + Vector2(-6, -5), c.pos + Vector2(6, -5)]), Color(1.0, 0.7, 0.1))
		else:
			var frac: float = clampf(c.p / c.pm, 0.0, 1.0)
			if frac < 0.6:
				var bw := 16.0
				draw_rect(Rect2(c.pos.x - 8, c.pos.y - 13, bw, 3), Color(0, 0, 0, 0.55))
				var rc := Color(1.0, 0.8, 0.2).lerp(Color(1.0, 0.2, 0.15), 1.0 - frac / 0.6)
				draw_rect(Rect2(c.pos.x - 8, c.pos.y - 13, bw * (frac / 0.6), 3), rc)


func _draw_fx() -> void:
	for f in fx:
		var t: float = f["age"] / 0.7
		draw_arc(f["pos"], 8.0 + t * 40.0, 0.0, TAU, 24, Color(1.0, 0.6, 0.15, 1.0 - t), 4.0)
		draw_circle(f["pos"], 14.0 * (1.0 - t), Color(1.0, 0.95, 0.7, 0.8 * (1.0 - t)))


func _draw_popups() -> void:
	for p in popups:
		var t: float = p["age"] / 1.3
		var col: Color = p["color"]
		col.a = 1.0 - t * t
		var pos: Vector2 = p["pos"] + Vector2(-60, -18 - t * 26.0)
		draw_string_outline(_font, pos, p["text"], HORIZONTAL_ALIGNMENT_CENTER, 120.0, 18, 5, Color(0, 0, 0, col.a * 0.8))
		draw_string(_font, pos, p["text"], HORIZONTAL_ALIGNMENT_CENTER, 120.0, 18, col)


func _draw_fog() -> void:
	var fc := Color(0.85, 0.88, 0.93, 0.16)
	var fb := Color(0.9, 0.92, 0.96, 0.09)
	if night:
		fc = Color(0.42, 0.48, 0.65, 0.12)
		fb = Color(0.5, 0.56, 0.72, 0.07)
	draw_rect(Rect2(0, 0, MAP_W, MAP_H), fc)
	for i in 9:
		var cx := fmod(float(i) * 233.0 + anim_t * (6.0 + float(i % 3) * 3.0), MAP_W + 400.0) - 200.0
		var cy := 70.0 + fmod(float(i) * 97.0, MAP_H - 100.0)
		draw_circle(Vector2(cx, cy), 120.0 + float(i % 4) * 30.0, fb)


func _draw_rain() -> void:
	draw_rect(Rect2(0, 0, MAP_W, MAP_H), Color(0.1, 0.15, 0.3, 0.10))
	for i in 140:
		var x := fmod(float(i) * 97.3 + anim_t * 50.0, MAP_W)
		var y := fmod(float(i) * 53.7 + anim_t * (520.0 + float(i % 5) * 60.0), MAP_H)
		draw_line(Vector2(x, y), Vector2(x - 4, y + 13), Color(0.8, 0.9, 1.0, 0.35), 1.5)


func _draw_ghost() -> void:
	if phase != "play" or not sim.inb(hover.x, hover.y):
		return
	var t := drag_tool if dragging else tool
	if t.begins_with("g"):
		var tl := _ghost_tl()
		var type := int(t.substr(1))
		var ok: bool = sim.can_place_garage(tl.x, tl.y) and sim.money >= int(D.TYPES[type]["cost"])
		var col := Color(0.3, 0.9, 0.5, 0.45) if ok else Color(1.0, 0.3, 0.3, 0.45)
		draw_rect(Rect2(tl.x * CELL, tl.y * CELL, CELL * 2, CELL * 2), col)
		draw_rect(Rect2(tl.x * CELL, tl.y * CELL, CELL * 2, CELL * 2), Color(1, 1, 1, 0.8), false, 2.0)
		_txt(Vector2(tl.x * CELL, tl.y * CELL + 50), D.TYPES[type]["short"], 30, Color(1, 1, 1, 0.9), CELL * 2, HORIZONTAL_ALIGNMENT_CENTER)
	elif t == "bay" or t == "turbo":
		var g = sim.garage_at_cell(hover.x, hover.y)
		if g != null:
			draw_rect(Rect2(g.x * CELL, g.y * CELL, CELL * 2, CELL * 2), Color(1, 1, 1, 0.9), false, 3.0)
	else:
		draw_rect(Rect2(hover.x * CELL, hover.y * CELL, CELL, CELL), Color(1, 1, 1, 0.7), false, 2.0)
