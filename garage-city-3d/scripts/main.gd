extends Control
## Screen manager: menu <-> game.

const Menu = preload("res://scripts/ui/menu.gd")
const Game = preload("res://scripts/game/game.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")
const Tr = preload("res://scripts/systems/i18n.gd")

var cur: Node = null
var menu: Node = null          # the main menu is built once and only hidden while a stage runs (instant return)
var _busy := false
var _veil: Control = null
var _veil_cl: CanvasLayer = null
var _veil_lbl: Label = null
var _spin: Control = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # must not swallow touches meant for the map
	Engine.max_fps = 60
	get_tree().set_auto_accept_quit(false)
	theme = Ui.theme()
	Save.load_data()
	_make_veil()
	_show_menu()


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
	_veil_lbl.position = Vector2(440, 360)
	_veil_lbl.size = Vector2(400, 50)
	_veil.add_child(_veil_lbl)
	_spin = Control.new()
	_spin.position = Vector2(640, 300)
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


func _process(_d: float) -> void:
	if _veil.visible:
		_spin.queue_redraw()


func _show_veil(text: String) -> void:
	_veil_lbl.text = text
	_veil.visible = true


func _clear() -> void:
	if cur != null and cur != menu:
		cur.queue_free()
	if menu != null:
		menu.visible = false
		menu.process_mode = Node.PROCESS_MODE_DISABLED
	cur = null


## `from_stage`: the campaign stage the player leaves (1..30) opens its stage list, everything else the home screen.
func _show_menu(from_stage: int = 0) -> void:
	if _busy:
		return
	_busy = true
	if cur != null and cur != menu:
		cur.visible = false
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
		cur.visible = false
		cur.process_mode = Node.PROCESS_MODE_DISABLED
	_clear()
	var g := Game.new()
	g.stage_id = id
	g.exit_menu.connect(_show_menu)
	g.go_stage.connect(_start)
	add_child(g)
	cur = g
	# the map is drawn piece by piece behind the loading screen
	for k in 240:
		await get_tree().process_frame
		if k >= 2 and (not is_instance_valid(g) or not g.map.loading()):
			break
	_veil.visible = false
	_busy = false
