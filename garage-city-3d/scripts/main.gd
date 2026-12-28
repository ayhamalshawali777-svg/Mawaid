extends Control
## Screen manager: menu <-> game.

const Menu = preload("res://scripts/ui/menu.gd")
const Game = preload("res://scripts/game/game.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const SettingsView = preload("res://scripts/ui/settings_view.gd")

var cur: Node = null
var menu: Node = null          # the main menu is built once and only hidden while a stage runs (instant return)
var _slow_t := 0.0
var _slow_n := 0
var _busy := false
var _veil: Control = null
var _veil_cl: CanvasLayer = null
var _veil_lbl: Label = null
var _spin: Control = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # must not swallow touches meant for the map
	Engine.max_fps = 144
	get_tree().set_auto_accept_quit(false)
	theme = Ui.theme()
	Save.load_data()
	SettingsView.apply_window()
	_first_quality()
	_make_veil()
	_show_veil(Tr.t("loading"))
	for k in 3:                                  # the picture has to be on the screen before the town is built
		await get_tree().process_frame
	_show_menu()
	for k in 3:
		await get_tree().process_frame
	_veil.visible = false


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and (k.keycode == KEY_F11 or k.keycode == KEY_ENTER and k.alt_pressed):
		Save.set_setting("fullscreen", not bool(Save.get_setting("fullscreen")))
		SettingsView.apply_window()
		get_viewport().set_input_as_handled()
	elif k != null and k.pressed and not k.echo and k.keycode == KEY_ESCAPE and cur == menu and menu != null:
		menu.on_back()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if cur != null and cur.has_method("on_back"):
			cur.on_back()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		get_tree().quit()


## A "Loading" screen shown while a stage is built, so the short pause never looks like a frozen game.
func _make_veil() -> void:
	_veil = Control.new()
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_veil.z_index = 100
	var bg := ColorRect.new()
	bg.color = Ui.C_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.add_child(bg)
	_veil_lbl = Ui.label("", 34, Ui.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, false)
	_veil_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_veil_lbl.offset_left = -200
	_veil_lbl.offset_right = 200
	_veil_lbl.offset_top = 0
	_veil_lbl.offset_bottom = 50
	_veil.add_child(_veil_lbl)
	_spin = Control.new()
	_spin.set_anchors_preset(Control.PRESET_CENTER)
	_spin.offset_top = -60
	_spin.draw.connect(func():
		var t := Time.get_ticks_msec() / 1000.0
		for i in 10:
			var ang := t * 6.0 + float(i) * TAU / 10.0
			_spin.draw_circle(Vector2.from_angle(ang) * 26.0, 3.0 + float(i) * 0.45, Color(0.75, 0.85, 1.0, 0.15 + float(i) * 0.085)))
	_veil.add_child(_spin)
	_veil.visible = false
	_veil_cl = CanvasLayer.new()          # above the stage's own HUD layer
	_veil_cl.layer = 50
	_veil_cl.add_child(_veil)
	add_child(_veil_cl)


func _process(delta: float) -> void:
	if _veil.visible:
		_spin.queue_redraw()
	_watch_speed(delta)


## Before the first start: a graphics chip that shares the memory of the processor begins with the low quality.
func _first_quality() -> void:
	if Save.data["settings"].has("quality") or not OS.has_feature("template"):
		return
	var own := RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU
	Save.set_setting("quality", 1 if own else 0)


## While a stage is played: if the pictures come too slowly for eight seconds, the quality goes down one step (never after the
## player has chosen it in the settings).
func _watch_speed(delta: float) -> void:
	if _busy or cur == null or cur == menu or cur.phase != "play" or not DisplayServer.window_is_focused():
		_slow_t = 0.0
		_slow_n = 0
		return
	_slow_t += delta
	_slow_n += 1
	if _slow_t < 8.0:
		return
	var fps := _slow_n / _slow_t
	_slow_t = 0.0
	_slow_n = 0
	var q: int = int(Save.get_setting("quality"))
	if fps < 32.0 and q > 0 and bool(Save.get_setting("auto_quality")):
		Save.set_setting("quality", q - 1)
		for t in get_tree().get_nodes_in_group("town3d"):
			t.set_quality()
		cur.hud.toast("toast.quality", 5.0)


func _show_veil(text: String) -> void:
	_veil_lbl.text = text
	_veil.visible = true


func _clear() -> void:
	if cur != null and cur != menu:
		remove_child(cur)            # at once: two towns in one tree would fight over the sky
		cur.queue_free()
	if menu != null:
		menu.visible = false
		menu.process_mode = Node.PROCESS_MODE_DISABLED
		menu.sleep()
	cur = null


## `from_stage`: the campaign stage the player leaves (1..30) opens its stage list, everything else the home screen.
func _show_menu(from_stage: int = 0) -> void:
	if _busy:
		return
	_busy = true
	if cur != null and cur != menu:
		cur.process_mode = Node.PROCESS_MODE_DISABLED
	_clear()
	if menu == null:
		var m := Menu.new()
		m.play_stage.connect(_start)
		add_child(m)
		menu = m
	else:
		menu.process_mode = Node.PROCESS_MODE_INHERIT
		menu.visible = true
		menu.wake()
		menu.reset(from_stage)
	cur = menu
	_busy = false


func _start(id: int) -> void:
	if _busy:
		return
	_busy = true
	_show_veil(Tr.t("loading"))
	# let the loading screen reach the display before the heavy work starts
	await get_tree().process_frame
	await get_tree().process_frame
	if cur != null and cur != menu:
		cur.process_mode = Node.PROCESS_MODE_DISABLED
	_clear()
	var g := Game.new()
	g.stage_id = id
	g.exit_menu.connect(_show_menu)
	g.go_stage.connect(_start)
	add_child(g)
	cur = g
	# a few pictures behind the loading screen: the graphics card prepares its materials and the sky its light
	for k in 12:
		await get_tree().process_frame
	_veil.visible = false
	_busy = false
