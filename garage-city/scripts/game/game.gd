extends Node2D
## One playable stage: owns the Sim, handles input (mouse + touch), the main loop and the modal panels.
## Drawing lives in terrain_layer.gd / world_view.gd, the HUD in ui/hud.gd.

const D = preload("res://scripts/core/data.gd")
const Sim = preload("res://scripts/core/sim.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Hud = preload("res://scripts/ui/hud.gd")
const SettingsView = preload("res://scripts/ui/settings_view.gd")
const TerrainLayer = preload("res://scripts/game/terrain_layer.gd")
const WorldView = preload("res://scripts/game/world_view.gd")
const Save = preload("res://scripts/systems/save.gd")
const Snd = preload("res://scripts/systems/snd.gd")
const Tr = preload("res://scripts/systems/i18n.gd")

signal exit_menu
signal go_stage(id: int)

const MAP_OFF := Vector2(32, 48)
const CELL := D.CELL
const DRAG_TOOLS := ["road", "avenue", "erase", "bridge"]
const FINGER_LIFT := 30.0   # logical px the build point is moved above a fingertip

var stage_id := 1
var stage: Dictionary = {}
var sim
var tool := "road"
var speed := 1
var phase := "intro"   # intro | play | paused | result
var hover := Vector2i(-1, -1)
var dragging := false
var drag_tool := ""
var last_cell := Vector2i(-1, -1)
var popups: Array = []
var fx: Array = []
var shake := 0.0
var shake_off := Vector2.ZERO
var night := false
var fog := false
var rain := false

var hud: Hud
var terrain: TerrainLayer
var world: WorldView
var layer: CanvasLayer
var ui_root: Control
var modal: Control = null
var _prev_speed := 1
var _last_msg := ""
var _last_msg_t := -10.0
var _first_crash := true
var _touch_id := -1          # finger currently building (-1 = none)
var _touch_mode := false     # last pointer was a finger (enables the finger lift)


func _ready() -> void:
	sim = Sim.new()
	stage = D.stage_by_id(stage_id)
	sim.setup(stage, randi())
	sim.popup.connect(_on_popup)
	sim.sfx.connect(Snd.sfx)
	sim.toast.connect(_toast)
	sim.crashed.connect(_on_crash)
	var w: String = stage["weather"]
	night = w == "night" or w == "nightfog"
	fog = w == "fog" or w == "nightfog"
	rain = w == "rain"
	tool = stage["tools"][0]

	terrain = TerrainLayer.new()
	terrain.setup(sim)
	add_child(terrain)
	world = WorldView.new()
	world.setup(self)
	add_child(world)

	layer = CanvasLayer.new()
	add_child(layer)
	ui_root = Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.theme = Ui.theme()
	layer.add_child(ui_root)
	_build_hud()
	_show_intro()


func _build_hud() -> void:
	if hud != null:
		hud.queue_free()
	hud = Hud.new()
	hud.setup(stage)
	hud.menu_pressed.connect(_on_menu_pressed)
	hud.speed_pressed.connect(_set_speed)
	hud.tool_pressed.connect(_select_tool)
	ui_root.add_child(hud)
	ui_root.move_child(hud, 0)
	hud.set_tool(tool)
	hud.set_speed(speed)


# ------------------------------------------------------------------ events from the sim
func _on_popup(pos: Vector2, text: String, color: Color) -> void:
	popups.append({"pos": pos, "text": text, "color": color, "age": 0.0})


func _on_crash(pos: Vector2) -> void:
	fx.append({"pos": pos, "age": 0.0})
	shake = 0.35
	if _first_crash:
		_first_crash = false
		_toast("toast.crash_tip")


func _toast(text: String, secs: float = 2.6) -> void:
	hud.toast(text, secs)


func _select_tool(tid: String) -> void:
	tool = tid
	hud.set_tool(tid)
	Snd.sfx("click")


func _set_speed(i: int) -> void:
	if phase != "play":
		return
	speed = i
	hud.set_speed(i)
	Snd.sfx("click")


# ------------------------------------------------------------------ modals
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
	panel.custom_minimum_size = Vector2(640, 0)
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
		l.custom_minimum_size = Vector2(580, 0)
		v.add_child(l)
	if extra != null:
		v.add_child(extra)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 12)
	for bd in buttons:
		var b := Ui.button(bd[0], Vector2(150, 54))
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
		var d: int = stage["duration"]
		s = Tr.t("modal.goal", [int(stage["goal"]), d / 60, d % 60])
	else:
		s = Tr.t("modal.goal_endless")
	return s + "\n" + Tr.t("modal.limits", [int(stage["max_acc"]), int(stage["max_angry"])])


func _stage_title() -> String:
	if stage["id"] > 0:
		return Tr.t("modal.stage_title", [stage["id"], Tr.t("stage.%d.name" % stage["id"])])
	return Tr.t("modal.endless_title")


func _controls_hint() -> String:
	return Tr.t("controls.touch" if DisplayServer.is_touchscreen_available() else "controls.pc")


func _show_intro() -> void:
	phase = "intro"
	var body := "%s\n\n%s\n%s" % [Tr.t("stage.%d.tip" % stage["id"]), _goal_text(), _controls_hint()]
	_modal(_stage_title(), body, [[Tr.t("modal.start"), _start_play]])


func _start_play() -> void:
	_close_modal()
	phase = "play"
	speed = 1
	hud.set_speed(speed)
	Snd.sfx("click")


func _on_menu_pressed() -> void:
	if phase == "play":
		_show_pause()


func _show_pause() -> void:
	if phase == "play":
		_prev_speed = maxi(speed, 1)
	phase = "paused"
	speed = 0
	hud.set_speed(0)
	_modal(Tr.t("modal.paused"), "%s\n\n%s" % [Tr.t("stage.%d.tip" % stage["id"]), _goal_text()], [
		[Tr.t("modal.resume"), _resume],
		[Tr.t("menu.settings"), _open_settings],
		[Tr.t("modal.restart"), _restart],
		[Tr.t("modal.menu"), _to_menu],
	])


func _resume() -> void:
	_close_modal()
	phase = "play"
	speed = _prev_speed
	hud.set_speed(speed)
	Snd.sfx("click")


func _open_settings() -> void:
	Snd.sfx("click")
	_close_modal()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var sv := SettingsView.new()
	sv.closed.connect(_show_pause)
	sv.language_changed.connect(_on_language_changed)
	center.add_child(sv)
	ui_root.add_child(dim)
	modal = dim


func _on_language_changed() -> void:
	world.refresh_font()
	_build_hud()


func _restart() -> void:
	go_stage.emit(stage_id)


func _to_menu() -> void:
	exit_menu.emit()


func _next() -> void:
	go_stage.emit(stage_id + 1)


func _show_result() -> void:
	phase = "result"
	speed = 0
	hud.set_speed(0)
	var win: bool = sim.win
	Snd.sfx("win" if win else "lose")
	var stats := Tr.t("modal.stats", [sim.served, sim.accidents, sim.angry, sim.avg_wait()])
	var buttons: Array = []
	var extra: Control = null
	var title := Tr.t("modal.complete")
	var lines := stats
	if stage["id"] == 0:
		title = Tr.t("modal.gameover")
		Save.set_best_endless(sim.served)
		lines = "%s\n%s\n%s" % [Tr.t(sim.lose_reason), Tr.t("modal.score", [sim.served, Save.best_endless()]), stats]
		buttons = [[Tr.t("modal.retry"), _restart], [Tr.t("modal.menu"), _to_menu]]
	elif win:
		var n: int = sim.stars()
		Save.set_stars(stage_id, n)
		extra = CenterContainer.new()
		extra.add_child(Ui.StarRow.new(n, 24.0))
		if n == 1:
			lines += "\n" + Tr.t("modal.star2")
		elif n == 2:
			lines += "\n" + Tr.t("modal.star3", [int(stage["star_wait"])])
		buttons = [[Tr.t("modal.retry"), _restart]]
		if stage_id < D.STAGES.size():
			buttons.append([Tr.t("modal.next"), _next])
		buttons.append([Tr.t("modal.menu"), _to_menu])
	else:
		title = Tr.t("modal.failed")
		lines = "%s\n\n%s" % [Tr.t(sim.lose_reason), stats]
		buttons = [[Tr.t("modal.retry"), _restart], [Tr.t("modal.menu"), _to_menu]]
	_modal(title, lines, buttons, extra)


## Android back button: pause / resume while playing.
func on_back() -> void:
	if phase == "play":
		_show_pause()
	elif phase == "paused":
		_resume()
	else:
		_to_menu()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and phase == "play":
		_show_pause()


# ------------------------------------------------------------------ input (mouse + touch)
func cell_at(p: Vector2) -> Vector2i:
	var q := p - MAP_OFF
	return Vector2i(int(floor(q.x / CELL)), int(floor(q.y / CELL)))


func ghost_top_left() -> Vector2i:
	return Vector2i(hover.x, hover.y - 1)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		_key(event as InputEventKey)
		return
	if phase != "play":
		return
	# Touch is handled natively. Mouse events synthesised from touch carry device id -1 and are ignored here.
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.device == InputEvent.DEVICE_ID_EMULATION:
			return
		_touch_mode = true
		if st.pressed:
			if _touch_id == -1:
				_touch_id = st.index
				_press(st.position, "")
		elif st.index == _touch_id:
			_touch_id = -1
			_release()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.device == InputEvent.DEVICE_ID_EMULATION or sd.index != _touch_id:
			return
		_motion(sd.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		_touch_mode = false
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
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		_touch_mode = false
		_motion(mm.position)


func _key(k: InputEventKey) -> void:
	if not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_SPACE:
			if phase == "play":
				_set_speed(0 if speed != 0 else 1)
		KEY_1:
			_set_speed(1)
		KEY_2:
			_set_speed(2)
		KEY_3:
			_set_speed(3)
		KEY_ESCAPE:
			on_back()


func _lift(p: Vector2) -> Vector2:
	if _touch_mode and Save.get_setting("finger_offset"):
		return p - Vector2(0, FINGER_LIFT)
	return p


func _press(p: Vector2, override: String) -> void:
	var c := cell_at(_lift(p))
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
	var c := cell_at(_lift(p))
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
		var tl := ghost_top_left()
		_report(sim.build(drag_tool, tl.x, tl.y))
	dragging = false


func _apply(t: String, c: Vector2i, first: bool) -> void:
	if t == "erase" and not first and sim.bld[sim.idx(c.x, c.y)] >= 0:
		return
	_report(sim.build(t, c.x, c.y))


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
	terrain.position = MAP_OFF + shake_off
	world.position = MAP_OFF + shake_off
	hud.update_hud(sim, delta)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.106, 0.129, 0.188))
