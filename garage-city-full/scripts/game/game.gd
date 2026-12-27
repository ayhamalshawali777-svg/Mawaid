extends Node2D
## One playable stage: owns the Sim, handles input (mouse + touch), the main loop and the modal panels.
## Drawing lives in static_map.gd (what stands still) and world_view.gd (what moves), the HUD in ui/hud.gd.

const D = preload("res://scripts/core/data.gd")
const Levels = preload("res://scripts/core/levels.gd")
const Venues = preload("res://scripts/core/venues.gd")
const Sim = preload("res://scripts/core/sim.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Hud = preload("res://scripts/ui/hud.gd")
const SettingsView = preload("res://scripts/ui/settings_view.gd")
const S = preload("res://scripts/game/sprites.gd")
const StaticMap = preload("res://scripts/game/static_map.gd")
const WaterLayer = preload("res://scripts/game/water_layer.gd")
const BridgeLayer = preload("res://scripts/game/bridge_layer.gd")
const TreeLayer = preload("res://scripts/game/tree_layer.gd")
const VoidLayer = preload("res://scripts/game/void_layer.gd")
const Construction = preload("res://scripts/game/construction.gd")
const Planner = preload("res://scripts/game/planner.gd")
const WorldView = preload("res://scripts/game/world_view.gd")
const Save = preload("res://scripts/systems/save.gd")
const Snd = preload("res://scripts/systems/snd.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const W = preload("res://scripts/ui/widgets.gd")
const HelpView = preload("res://scripts/ui/help_view.gd")
const Lv = preload("res://scripts/core/levels.gd")
const Sk = preload("res://scripts/core/skills.gd")
const Ch = preload("res://scripts/core/challenges.gd")
const Ach = preload("res://scripts/core/achievements.gd")
const Lessons = preload("res://scripts/core/lessons.gd")
const HelpArt = preload("res://scripts/ui/help_art.gd")
const Sticker = preload("res://scripts/ui/sticker.gd")
const Replay = preload("res://scripts/game/replay.gd")

signal exit_menu(from_stage: int)
signal go_stage(id: int)

const MAP_OFF := Vector2(0, 60)          # top-left of the map window (between the HUD bars)
const VIEW := Vector2(1280, 566)          # size of the map window: the map runs edge to edge, left to right
## Normal speed runs the whole simulation (cars, spawns, patience, garages) at 0.75x: calmer and more believable.
const TIME_SCALE := 0.75
# The playable area grows from stage to stage, so the zoom limits depend on it (see _setup_camera)
var zoom_min := 1.0                          # the stage area exactly fills the screen width (it scrolls up/down)
var zoom_max := 3.2
var zoom_close := 1.5                        # double-tap close-up
var area_px := Rect2(0, 0, 1216, 608)        # the playable area in map pixels
const CELL := D.CELL
const DRAG_TOOLS := ["road", "avenue", "erase", "bridge", "oneway"]
const STROKE_TOOLS := ["road", "avenue", "bridge", "rail"]      # drawn by the planner
const EDGE_PAN := 54.0      # px from the edge of the map window where dragging a plan starts to move the map
const DEFAULT_ZOOM := 1.5
const FINGER_LIFT := 30.0   # logical px the build point is moved above a fingertip

var stage_id := 1
var stage: Dictionary = {}
var sim
var tool := ""          # "" = plain pointer; a tool is picked from the bar and released after one use
var speed := 1
var phase := "intro"   # intro | play | paused | perk | result | film
var hover := Vector2i(-1, -1)
var dragging := false
var drag_tool := ""
var _drag_primary := false   # the drag started with the selected tool (not the right-click eraser)
var _ptr_pan := false        # pointer mode: dragging the map
var _ptr_last := Vector2.ZERO
var _tap_t := -10000
var _tap_p := Vector2.ZERO
var last_cell := Vector2i(-1, -1)
var popups: Array = []
var fx: Array = []
var shake := 0.0
var shake_off := Vector2.ZERO
var night := false
var fog := false
var rain := false
var snow := false
var sand := false

var hud: Hud
var stage_root: Node2D
var map: StaticMap
var trees: TreeLayer
var cover: VoidLayer
var stage_override: Dictionary = {}      # tools/icon_scene.gd builds a hand-made scene
var build: Construction
var _plan_shown := false
## Buildings and upgrades are PLANNED like roads: a tap only marks the spot (a preview with the price); the tick in
## the top bar builds it, the cross drops it. `pending_cell` is the garage's top-left cell, or the tapped cell.
const EXTRA_TOOLS := ["radar", "stop", "tram"]
const PLACE_TOOLS := ["signal", "round", "bay", "turbo", "radar", "stop", "tram"]
const CANCEL_TOOLS := ["", "road", "avenue", "rail", "erase"]    # tools with which a plain tap on work in progress offers to cancel it
var _cancel_cell := Vector2i(-1, -1)
var _pan_dist := 0.0
var pending_tool := ""
var pending_cell := Vector2i(-1, -1)
var planner: Planner
var _ptr := Vector2.ZERO           # the pointer on the screen while a plan is dragged
var _ptr_down := Vector2.ZERO
var _dark := false                 # power cut going on
var _bar_ver := -1
var _bar_money := -1
var _erase_ver := -1               # plan version when a demolition stroke began (-1 = none)
var world: WorldView
var replay := Replay.new()
var film_bar: Control = null         # what lies over the screen while the replay runs
var _film_cam := []
var _step_t := 0.0
var layer: CanvasLayer
var ui_root: Control
var vignette: TextureRect
var modal: Control = null
var _prev_speed := 1
var _last_msg := ""
var _last_msg_t := -10.0
var _first_crash := true
var _touch_id := -1          # finger currently building (-1 = none)
var _touches := {}           # all fingers currently down: index -> position
var _gesture := false        # two-finger camera gesture in progress
var _pend := {}              # touch build waiting for the first move (so a pinch never drops a road)
var _pinch_dist := 1.0
var _pinch_mid := Vector2.ZERO
var _mid_drag := false
var _mid_last := Vector2.ZERO
var zoom := 1.0
var pan := Vector2.ZERO      # map origin offset from MAP_OFF (<= 0 when zoomed in)
var _touch_mode := false     # last pointer was a finger (enables the finger lift)


func _enter_tree() -> void:
	Snd.city_enter()


func _exit_tree() -> void:
	Snd.siren(false)
	Snd.city_leave()


func _ready() -> void:
	sim = Sim.new()
	if not stage_override.is_empty():
		stage = stage_override
	elif stage_id < 0:
		stage = Lv.get_level(stage_id, -1, Save.daily_level())      # the daily challenge matches the stage the player has reached
	else:
		stage = D.stage_by_id(stage_id)
	if stage_override.is_empty():
		sim.skills = Save.skill_levels()          # the skill tree: permanent upgrades bought with coins
		stage["max_angry"] = int(stage["max_angry"]) + Sk.amount("t_fuse", int(sim.skills.get("t_fuse", 0)))
	sim.setup(stage, randi())
	sim.popup.connect(_on_popup)
	sim.sfx.connect(Snd.sfx)
	sim.toast.connect(_toast)
	sim.crashed.connect(_on_crash)
	var w: String = stage["weather"]
	night = w == "night" or w == "nightfog" or w == "storm"
	fog = w == "fog" or w == "nightfog"
	rain = w == "rain" or w == "storm"
	snow = w == "snow"
	sand = w == "sand"
	Snd.city_mood(night, rain)
	tool = ""

	build = Construction.new()
	build.setup(sim)
	planner = Planner.new()
	planner.setup(sim, build)
	S.ensure()
	S.paint_tram(Save.paint("tram"))
	# everything that moves and zooms with the map, from bottom to top
	stage_root = Node2D.new()
	add_child(stage_root)
	map = StaticMap.new()
	map.setup(sim, build)
	stage_root.add_child(map)
	var water := WaterLayer.new()
	water.setup(sim)
	stage_root.add_child(water)
	var bridges := BridgeLayer.new()
	bridges.setup(sim, false)
	stage_root.add_child(bridges)
	world = WorldView.new()
	world.setup(self)
	var low := WorldView.LowCars.new()
	low.view = world
	stage_root.add_child(low)
	var decks := BridgeLayer.new()
	decks.setup(sim, true)
	stage_root.add_child(decks)
	trees = TreeLayer.new()
	trees.setup(sim)
	trees.build_ref = build
	stage_root.add_child(trees)
	stage_root.add_child(world)
	cover = VoidLayer.new()
	cover.setup(sim.area)
	stage_root.add_child(cover)

	vignette = _make_vignette()
	add_child(vignette)
	layer = CanvasLayer.new()
	add_child(layer)
	ui_root = Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.theme = Ui.theme()
	layer.add_child(ui_root)
	ui_root.add_child(_make_frame())
	_build_hud()
	_setup_camera()
	zoom = maxf(DEFAULT_ZOOM, zoom_min)
	pan = Vector2.ZERO
	_clamp_pan()
	pan = (VIEW - area_px.size * zoom) * 0.5 - area_px.position * zoom
	_clamp_pan()
	_show_intro()


## Radial colour grade: warm bright centre, cool dark edges. Multiplied over the map only (the HUD sits above).
func _make_vignette() -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.99, 0.95), Color(1.0, 0.985, 0.95), Color(0.5, 0.53, 0.66)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 144
	var vg := TextureRect.new()
	vg.texture = tex
	vg.stretch_mode = TextureRect.STRETCH_SCALE
	vg.position = Vector2.ZERO
	vg.size = Vector2(1280, 720)
	vg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	vg.material = mat
	return vg


## Opaque frame around the map area so a zoomed-in map never shows outside its window.
func _make_frame() -> Control:
	var fr := W.Painter.new(func(ci: Control):
		var bg := Ui.C_BG
		ci.draw_rect(Rect2(0, 0, 1280, MAP_OFF.y), bg)
		ci.draw_rect(Rect2(0, MAP_OFF.y + VIEW.y, 1280, 720.0 - MAP_OFF.y - VIEW.y), bg)
		ci.draw_rect(Rect2(0, MAP_OFF.y, MAP_OFF.x, VIEW.y), bg)
		ci.draw_rect(Rect2(MAP_OFF.x + VIEW.x, MAP_OFF.y, 1280.0 - MAP_OFF.x - VIEW.x, VIEW.y), bg)
		var edge := Color(0.4, 0.5, 0.75, 0.35)
		ci.draw_line(Vector2(0, MAP_OFF.y), Vector2(1280, MAP_OFF.y), edge, 2.0)
		ci.draw_line(Vector2(0, MAP_OFF.y + VIEW.y), Vector2(1280, MAP_OFF.y + VIEW.y), edge, 2.0))
	return fr


func _build_hud() -> void:
	if hud != null:
		hud.queue_free()
	hud = Hud.new()
	hud.setup(stage)
	hud.menu_pressed.connect(_on_menu_pressed)
	hud.speed_pressed.connect(_set_speed)
	hud.tool_pressed.connect(_select_tool)
	hud.plan_confirm.connect(confirm_plan)
	hud.plan_cancel.connect(cancel_plan)
	hud.plan_undo.connect(undo_plan)
	hud.power_fix.connect(_fix_power)
	hud.power_generator.connect(_buy_generator)
	hud.zoom_pressed.connect(_on_zoom_button)
	hud.heat_toggled.connect(_on_heat)
	if hud.btn_heat != null and world != null:
		hud.btn_heat.set_pressed_no_signal(world.heat_on)
	ui_root.add_child(hud)
	ui_root.move_child(hud, 1)
	hud.set_tool(tool)
	hud.set_speed(speed)


# ------------------------------------------------------------------ events from the sim
func _on_heat(on: bool) -> void:
	world.heat_on = on
	Snd.sfx("layer_on" if on else "layer_off")
	_toast("toast.heat_on" if on else "toast.heat_off", 3.4 if on else 1.4)


func _on_popup(pos: Vector2, text: String, color: Color) -> void:
	popups.append({"pos": pos, "text": text, "color": color, "age": 0.0})


func _on_crash(pos: Vector2) -> void:
	fx.append({"pos": pos, "age": 0.0})
	shake = 0.35
	if bool(Save.get_setting("vibrate")) and OS.has_feature("mobile"):
		Input.vibrate_handheld(120)
	if _first_crash:
		_first_crash = false
		_toast("toast.crash_tip")


func _toast(text: String, secs: float = 2.6, kind: String = "info") -> void:
	hud.toast(text, secs, kind)


func _select_tool(tid: String) -> void:
	# tapping the selected tool again puts it back (pointer mode)
	clear_pending()
	tool = "" if tid == tool else tid
	hud.set_tool(tool)
	Snd.sfx("click")


## After one use the tool lets go of the mouse: it is a normal pointer again until another tool is picked.
func release_tool() -> void:
	clear_pending()
	if tool == "":
		return
	tool = ""
	hud.set_tool("")


func _set_speed(i: int) -> void:
	if phase != "play" or i < 1:      # time cannot be stopped from the HUD
		return
	speed = i
	hud.set_speed(i)
	Snd.sfx("click")


# ------------------------------------------------------------------ modals
func _modal(title: String, body: String, buttons: Array, extra: Control = null, icon: String = "", tint: Color = Ui.C_ACCENT) -> void:
	_close_modal()
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.1, 0.17, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(700, 0)
	var ps := Ui.panel_box(24, 0.98, 26)
	ps.border_color = Color(tint, 0.55)
	panel.add_theme_stylebox_override("panel", ps)
	center.add_child(panel)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(m)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	m.add_child(outer)
	# everything except the buttons scrolls if it is taller than the screen (long Arabic text, big fonts)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	outer.add_child(scroll)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(v)
	scroll.add_child(pad)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.layout_direction = _dir()
	head.add_theme_constant_override("separation", 14)
	if icon != "":
		var iv := W.IconView.new(icon, 50, tint, Color(tint, 0.18))
		iv.pad = 0.6
		iv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(iv)
	head.add_child(Ui.label(title, 34, tint, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(head)
	if body != "":
		var l := Ui.label(body, 19, Ui.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(620, 0)
		v.add_child(l)
	if extra != null:
		v.add_child(extra)
	# the main button stands out; with many buttons it gets a row of its own
	var foot := VBoxContainer.new()
	foot.visible = not buttons.is_empty()
	foot.add_theme_constant_override("separation", 10)
	var many: bool = buttons.size() > 3
	var row: HBoxContainer = null
	for i in buttons.size():
		if row == null or many and i % 2 == 1:
			row = HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.layout_direction = _dir()
			row.add_theme_constant_override("separation", 12)
			foot.add_child(row)
		var bd: Array = buttons[i]
		var b: Button
		if i == 0:
			b = Ui.fill_button(bd[0], Vector2(452 if many else 220, 58), Color(0.18, 0.62, 0.36))
		else:
			b = Ui.button(bd[0], Vector2(220 if many else 190, 54))
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(bd[1])
		row.add_child(b)
	outer.add_child(foot)
	ui_root.add_child(dim)
	modal = dim
	dim.modulate.a = 0.0
	dim.create_tween().tween_property(dim, "modulate:a", 1.0, 0.16)
	var rows: int = foot.get_child_count()
	var btn_h: float = 68.0 * float(rows) + 12.0 if rows > 0 else 0.0
	_fit_scroll.call_deferred(scroll, v, 720.0 - 48.0 - 24.0 - btn_h)


func _dir() -> int:
	return Control.LAYOUT_DIRECTION_RTL if Tr.is_ar() else Control.LAYOUT_DIRECTION_LTR


## A centred row of number tiles: [icon, value, caption, colour].
func _tiles(list: Array) -> Control:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.layout_direction = _dir()
	h.add_theme_constant_override("separation", 10)
	for it in list:
		h.add_child(W.Tile.new(it[0], it[1], it[2], it[3], minf(136.0, 640.0 / list.size() - 10.0)))
	return h


## Gives the scroll area the height of its content, but never more than `max_h` so the buttons stay on screen.
func _fit_scroll(scroll: ScrollContainer, content: Control, max_h: float) -> void:
	if not is_instance_valid(scroll) or not is_instance_valid(content):
		return
	var h: float = content.get_combined_minimum_size().y
	var bar: int = 20 if h > max_h else 0             # keeps the content clear of the scroll bar
	content.get_parent().add_theme_constant_override("margin_right", bar)
	scroll.custom_minimum_size = Vector2(maxf(content.get_combined_minimum_size().x, 632.0) + bar, minf(h, max_h))


func _close_modal() -> void:
	if modal != null:
		modal.queue_free()
		modal = null


func _stage_title() -> String:
	if stage["id"] > 0:
		return Tr.t("modal.stage_title", [stage["id"], Tr.t("stage.%d.name" % stage["id"])])
	if stage["id"] < 0:
		return Tr.t("daily.title")
	return Tr.t("modal.endless_title")


func _row_icon(icon: String, text: String, col: Color = Ui.C_TEXT) -> Control:
	var h := HBoxContainer.new()
	h.layout_direction = _dir()
	h.add_theme_constant_override("separation", 12)
	h.add_child(W.IconView.new(icon, 30, col))
	var l := Ui.label(text, 18, col)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(l)
	return h


func _intro_extra(full: bool = true) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	var tip := PanelContainer.new()
	tip.add_theme_stylebox_override("panel", Ui.box(Color(0.311, 0.384, 0.480, 0.9), 12, Color(1, 1, 1, 0.1), 1))
	var tl := Ui.label(Tr.t("stage.%d.tip" % stage["id"]), 17, Ui.C_TEXT)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size = Vector2(600, 0)
	tip.add_child(tl)
	if full:
		v.add_child(tip)
	# the goal and what ends the stage, as numbers
	var d: int = int(stage["duration"])
	var lim: Array = []
	if int(stage["goal"]) > 0 and not stage.get("score_mode", false):
		lim.append(["flag", str(int(stage["goal"])), Tr.t("res.goal"), Ui.C_GOOD])
	if d > 0:
		lim.append(["clock", "%d:%02d" % [d / 60, d % 60], Tr.t("res.time"), Color(0.6, 0.85, 1.0)])
	lim.append(["crash", str(int(stage["max_acc"])), Tr.t("res.max_crash"), Color(1.0, 0.62, 0.3)])
	lim.append(["angry", str(int(stage["max_angry"])), Tr.t("res.max_angry"), Color(1.0, 0.45, 0.42)])
	lim.append(["car", str(int(stage["max_cars"])), Tr.t("res.max_cars"), Color(0.8, 0.86, 0.95)])
	v.add_child(_tiles(lim))
	if stage.get("score_mode", false):
		v.add_child(_row_icon("flag", Tr.t("daily.goal", [d / 60, d % 60]), Ui.C_GOOD))
		v.add_child(_row_icon("star", Tr.t("intro.targets", stage["targets"]), Color(1.0, 0.8, 0.3)))
		v.add_child(_row_icon("bolt", Tr.t("daily.mod.%s" % str(stage.get("modifier", "rush"))), Color(1.0, 0.8, 0.3)))
	elif int(stage["goal"]) <= 0:
		v.add_child(_row_icon("flag", Tr.t("intro.goal_endless"), Ui.C_GOOD))
		v.add_child(_row_icon("star", Tr.t("intro.targets", stage["targets"]), Color(1.0, 0.8, 0.3)))
	var goals := _challenge_rows(not full)
	if goals != null:
		v.add_child(goals)
	var vid: int = int(stage.get("venue", 0))
	if vid > 0 and full:
		var vd: Dictionary = Venues.def(vid)
		v.add_child(_row_icon("house", Tr.t("intro.venue", [Venues.name_of(vid, Tr.is_ar()), Tr.t("venue.rule." + str(vd["rule"]))]), Color(1.0, 0.85, 0.45)))
	var ar: Array = stage.get("core", [0, 0, D.COLS, D.ROWS])
	var sid: int = int(stage.get("id", 0))
	if full and sid >= 1:
		var ow := int(ar[2])
		var oh := int(ar[3])
		var pw := ow
		var ph := oh
		if sid >= 2:
			var pa: Array = Levels.core_of(sid - 1)
			pw = int(pa[2])
			ph = int(pa[3])
			var key := "intro.map_grow" if ow > pw and oh > ph else ("intro.map_w" if ow > pw else "intro.map_h")
			var args: Array = [ow, oh, ow - pw, oh - ph] if key == "intro.map_grow" else [ow, oh, maxi(ow - pw, oh - ph)]
			v.add_child(_row_icon("fit", Tr.t(key, args), Color(0.6, 0.85, 1.0)))
		else:
			v.add_child(_row_icon("fit", Tr.t("intro.map_first", [ow, oh]), Color(0.6, 0.85, 1.0)))
	if not full:
		return v
	var gr := HBoxContainer.new()
	gr.alignment = BoxContainer.ALIGNMENT_CENTER
	gr.layout_direction = _dir()
	gr.add_theme_constant_override("separation", 14)
	for ti in stage["types"]:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		var iv := W.IconView.new("t%d" % ti, 44, Color(0.9, 0.12, 0.12) if ti == D.T_ER else (Color(0.1, 0.12, 0.18) if ti == D.T_WASH else Color.WHITE), D.TYPES[ti]["color"])
		iv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(iv)
		col.add_child(Ui.label(Tr.t("type.%d" % ti), 12, Ui.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
		gr.add_child(col)
	v.add_child(gr)
	var chips := _mechanic_chips()
	if chips != null:
		v.add_child(chips)
	return v


## The two challenges of the stage. `live`: how they stand right now; `won`: the bits just fulfilled.
func _challenge_rows(live: bool, fresh: int = 0) -> Control:
	var id: int = int(stage["id"])
	var list: Array = Ch.of(id)
	if list.is_empty() or not stage_override.is_empty():
		return null
	var had: int = Save.challenges(id)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Ui.box(Color(0.16, 0.2, 0.27, 0.9), 12, Color(0.98, 0.7, 0.25, 0.45), 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	box.add_child(v)
	var head := HBoxContainer.new()
	head.layout_direction = _dir()
	var tl := Ui.label(Tr.t("ch.title"), 16, Color(1.0, 0.78, 0.35))
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tl)
	head.add_child(Ui.label(Tr.t("ch.each", [Ch.reward(id)]), 14, Ui.C_DIM))
	v.add_child(head)
	for k in list.size():
		var ch: Array = list[k]
		var done: bool = had & (1 << k) != 0
		var s: Dictionary = Ch.state(ch, sim)
		var row := HBoxContainer.new()
		row.layout_direction = _dir()
		row.add_theme_constant_override("separation", 10)
		row.add_child(W.IconView.new(Ch.icon(ch), 26, Color.WHITE))
		var text := Ui.label(challenge_text(ch), 16, Ui.C_GOOD if done else Ui.C_TEXT)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(text)
		if live and not done and int(s["now"]) >= 0:
			var have := Ui.label(Tr.t("ch.have", [int(s["now"]), int(s["want"])]), 15, Color(1.0, 0.5, 0.42) if s["failed"] else Ui.C_DIM)
			have.text_direction = Control.TEXT_DIRECTION_LTR
			row.add_child(have)
		if fresh & (1 << k) != 0:
			row.add_child(Ui.label("+%d" % Ch.reward(id), 18, Ui.C_ACCENT))
			row.add_child(W.IconView.new("coin", 22, Color.WHITE))
		var mark := "check" if done else ("cross" if live and s["failed"] else "")
		if mark != "":
			row.add_child(W.IconView.new(mark, 22, Ui.C_GOOD if done else Color(1.0, 0.45, 0.4)))
		v.add_child(row)
	return box


static func challenge_text(ch: Array) -> String:
	if ch[0] == "calm" and int(ch[1]) == 0:
		return Tr.t("ch.calm0")
	var raw := Tr.t("ch." + str(ch[0]))
	return raw % int(ch[1]) if raw.contains("%d") else raw


## Small icon chips for the special rules active in this level.
func _mechanic_chips() -> Control:
	var list: Array = []
	if stage["oneways"].size() > 0:
		list.append(["oneway", "chip.oneway"])
	if float(stage["vip"]) > 0.0:
		list.append(["vip", "chip.vip"])
	if float(stage["combo"]) > 0.0:
		list.append(["combo", "chip.combo"])
	if bool(stage["power_cut"]):
		list.append(["bolt", "chip.power"])
	if bool(stage["festival"]):
		list.append(["party", "chip.festival"])
	if not stage.get("landmarks", []).is_empty():
		list.append(["garage", "chip.landmark"])
	if bool(stage["perks"]):
		list.append(["perk", "chip.perks"])
	if bool(stage.get("amb", false)):
		list.append(["ambulance", "chip.amb"])
	if float(stage.get("commute", 0.0)) > 1.0:
		list.append(["clock", "chip.rush"])
	if stage["tools"].has("tram"):
		list.append(["tram", "chip.tram"])
	elif stage["tools"].has("radar"):
		list.append(["radar", "chip.radar"])
	if list.is_empty():
		return null
	var cc := CenterContainer.new()
	var hb := HBoxContainer.new()
	hb.layout_direction = _dir()
	hb.add_theme_constant_override("separation", 16)
	for it in list:
		var one := HBoxContainer.new()
		one.layout_direction = _dir()
		one.add_theme_constant_override("separation", 5)
		one.add_child(W.IconView.new(it[0], 26, Color.WHITE))
		one.add_child(Ui.label(Tr.t(it[1]), 15, Ui.C_TEXT))
		hb.add_child(one)
	cc.add_child(hb)
	return cc


func _show_intro() -> void:
	phase = "intro"
	_modal(_stage_title(), "", [[Tr.t("modal.start"), _begin]], _intro_extra(), "flag")


## After the start button: what is new in this stage is shown once, then the clock starts.
func _begin() -> void:
	var due: Array = Lessons.due(int(stage["id"])) if stage_override.is_empty() else []
	if due.is_empty():
		_start_play()
	else:
		_show_lesson(due)


func _show_lesson(due: Array) -> void:
	var id: String = due[0]
	Save.set_seen(id)
	Snd.sfx("lesson")
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(540, 260) * 0.98
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.clip_contents = true
	var art := HelpArt.new()
	art.page = id
	art.scale = Vector2(0.98, 0.98)
	holder.add_child(art)
	v.add_child(holder)
	var l := Ui.label(Tr.t("help.%s.b" % id), 18, Ui.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(640, 0)
	v.add_child(l)
	v.add_child(Ui.label(Tr.t("lesson.later"), 14, Ui.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	var rest: Array = due.slice(1)
	var icon := "help"
	for p in Lessons.PAGES:
		if p[0] == id:
			icon = p[2]
	_modal("%s  %s" % [Tr.t("lesson.new"), Tr.t("help.%s.t" % id)], "", [[Tr.t("lesson.ok"), _start_play if rest.is_empty() else _show_lesson.bind(rest)]], v, icon, Color(0.5, 0.85, 1.0))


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
	_modal(Tr.t("modal.paused"), "", [
		[Tr.t("modal.resume"), _resume],
		[Tr.t("menu.settings"), _open_settings],
		[Tr.t("menu.howto"), _open_help],
		[Tr.t("modal.restart"), _restart],
		[Tr.t("modal.menu"), _to_menu],
	], _intro_extra(false), "pause")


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
	dim.color = Color(0.07, 0.1, 0.17, 0.58)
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


func _open_help() -> void:
	Snd.sfx("click")
	_close_modal()
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.1, 0.17, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var hv := HelpView.new()
	hv.closed.connect(_show_pause)
	center.add_child(hv)
	ui_root.add_child(dim)
	modal = dim


func _on_language_changed() -> void:
	world.refresh_font()
	map.refresh_all()
	_build_hud()


func _restart() -> void:
	go_stage.emit(stage_id)


func _to_menu() -> void:
	exit_menu.emit(stage_id)


func _show_perks() -> void:
	_prev_speed = maxi(speed, 1)
	phase = "perk"
	speed = 0
	hud.set_speed(0)
	var best := 0
	for ch in sim.perk_choices:
		best = maxi(best, int(ch["r"]))
	Snd.sfx("perk")
	if best >= 3:
		Snd.sfx("ding")          # an epic or legendary card is in the hand
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL if Tr.is_ar() else Control.LAYOUT_DIRECTION_LTR
	for ch in sim.perk_choices:
		row.add_child(_perk_card(ch))
	var cc := CenterContainer.new()
	cc.add_child(row)
	_modal(Tr.t("perk.title"), Tr.t("perk.sub"), [], cc, "star")


## Name and description of a dealt card (the numbers were rolled when it was dealt).
func perk_text(c: Dictionary) -> Array:
	var id: String = str(c["id"])
	var n: int = int(c["n"])
	var args: Array = [n]
	match id:
		"green":
			args = ["%.1f" % (float(n) / 10.0)]
		"f_garage":
			args = [n, Tr.t("type.%d" % int(c.get("t", 0)))]
	return [Tr.t("perk.%s.n" % id), Tr.t("perk.%s.d" % id, args)]


func _perk_card(ch: Dictionary) -> Control:
	var pid: String = str(ch["id"])
	var rar: int = int(ch["r"])
	var info: Dictionary = D.PERKS[pid]
	var col: Color = info["color"]
	var rc: Color = D.RARITY[rar]["color"]
	var b := Button.new()
	b.custom_minimum_size = Vector2(214, 330)
	b.focus_mode = Control.FOCUS_NONE
	var bw := 3 + (2 if rar >= 3 else 0)
	var base := Ui.box(Color(0.250, 0.315, 0.400, 0.97).lerp(rc, 0.07 + 0.04 * float(rar)), 16, rc.darkened(0.15 if rar > 0 else 0.35), bw)
	var hov := Ui.box(Color(0.381, 0.479, 0.608, 1.0).lerp(rc, 0.1), 16, rc, bw + 1)
	b.add_theme_stylebox_override("normal", base)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10)
	b.add_child(m)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 7)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	m.add_child(v)
	var rl := Ui.label(Tr.t("perk.rarity.%d" % rar), 15, rc, HORIZONTAL_ALIGNMENT_CENTER)
	rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(rl)
	var iv := W.IconView.new(str(info["icon"]), 50, Color.WHITE, col.darkened(0.35))
	iv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(iv)
	var txt: Array = perk_text(ch)
	var nl := Ui.label(str(txt[0]), 20, rc.lightened(0.25), HORIZONTAL_ALIGNMENT_CENTER)
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nl)
	var d := Ui.label(str(txt[1]), 15 if str(txt[1]).length() < 70 else 13, Ui.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(d)
	b.pressed.connect(func(): _pick_perk(ch))
	return b


func _pick_perk(ch: Dictionary) -> void:
	sim.apply_perk(ch)
	_close_modal()
	phase = "play"
	speed = _prev_speed
	hud.set_speed(speed)
	var txt: Array = perk_text(ch)
	_toast("%s: %s" % [Tr.t("perk.rarity.%d" % int(ch["r"])), txt[0]], 2.4)


func _next() -> void:
	go_stage.emit(stage_id + 1)


## Pays the coins for the stage that just ended (at least one star is needed) and returns a small card that shows them.
func _pay_coins() -> Control:
	var daily: bool = int(stage["id"]) < 0
	var cr: Dictionary = Sk.coins_for(sim, stage, Save.skill_levels())
	var total: int = int(cr["total"])
	var before: int = Save.paid_stars(stage_id) if int(stage["id"]) > 0 else 0
	if daily:
		total = Save.claim_daily(Lv.daily_key(), total)   # paid once a day; a better run pays the difference
	elif int(stage["id"]) > 0:
		total = Save.claim_stage(stage_id, cr)            # every star of a stage is paid only once
	else:
		Save.add_coins(total)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL if Tr.is_ar() else Control.LAYOUT_DIRECTION_LTR
	var ic := W.IconView.new("coin", 34, Color.WHITE, Color(0.85, 0.62, 0.1))
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	var gain := Ui.label("+%d" % total, 30, Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	gain.text_direction = Control.TEXT_DIRECTION_LTR
	if total > 0:                              # the coins count up
		gain.ready.connect(func(): gain.create_tween().tween_method(func(n: float): gain.text = "+%d" % int(n), 0.0, float(total), 1.1))
	row.add_child(gain)
	row.add_child(Ui.label(Tr.t("coins.have", [Save.coins()]), 16, Ui.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(row)
	var det_text := ""
	if int(cr["n"]) < 1:
		det_text = Tr.t("coins.none")
	elif daily and total == 0:
		det_text = Tr.t("daily.already")
	elif before >= 3:
		det_text = Tr.t("coins.all")
	elif before > 0 and total == 0:
		det_text = Tr.t("coins.again")
	elif before > 0:
		det_text = Tr.t("coins.new%d" % (int(cr["n"]) - before))
	else:
		det_text = Tr.t("coins.detail", [int(cr["time"]), int(cr["stars"]), int(cr["served"]), int(cr["quality"]), "%.1f" % float(cr["scale"])])
	var det := Ui.label(det_text, 14, Ui.C_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	det.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(det)
	return box


func _show_result() -> void:
	phase = "result"
	speed = 0
	hud.set_speed(0)
	var win: bool = sim.win
	Snd.sfx("win" if win else "lose")
	var buttons: Array = [[Tr.t("modal.retry"), _restart], [Tr.t("modal.menu"), _to_menu]]
	var title := Tr.t("modal.complete")
	var lines := ""
	var n: int = sim.stars() if win else 0
	var good := win
	var first := false
	if stage["id"] < 0:
		title = Tr.t("daily.title")
		n = Sk.result_stars(sim, stage)
		good = n > 0
		var dk: String = Lv.daily_key() + ":" + str(int(stage["level"]))
		Save.set_best_daily(dk, sim.served)
		lines = Tr.t("daily.result", [sim.served, Save.best_daily(dk)])
	elif stage["id"] == 0:
		title = Tr.t("modal.gameover")
		n = Sk.result_stars(sim, stage)
		good = n > 0
		Save.set_best_endless(sim.served)
		lines = "%s\n%s" % [Tr.t(sim.lose_reason), Tr.t("modal.score", [sim.served, Save.best_endless()])]
	elif win:
		first = Save.stars(stage_id) == 0
		Save.set_stars(stage_id, n)
		if n == 1:
			lines = Tr.t("modal.star2", [Sim.STAR2_ANGRY])
		elif n == 2:
			lines = Tr.t("modal.star3", [Sim.STAR3_ANGRY, int(stage["star_wait"])])
		if n < 3 and sim.amb.missed > 0:
			lines += "\n" + Tr.t("modal.star_amb", [sim.amb.missed])
		if stage_id < Lv.LEVEL_COUNT:
			buttons.push_front([Tr.t("modal.next"), _next])
		else:
			buttons.reverse()
	else:
		title = Tr.t("modal.failed")
		lines = Tr.t(sim.lose_reason)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	var cc := CenterContainer.new()
	var stars := HBoxContainer.new()
	stars.add_theme_constant_override("separation", 26)
	stars.layout_direction = _dir()
	cc.add_child(stars)
	stars.add_child(Ui.StarRow.new(n, 30.0, true))
	if replay.ready():
		var fb := Ui.button("▶   " + Tr.t("film.play"), Vector2(300, 50), Color(0.55, 0.8, 1.0))
		fb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fb.pressed.connect(_start_film)
		stars.add_child(fb)
	v.add_child(cc)
	var list: Array = [["car", str(sim.served), Tr.t("hud.cap.served"), Ui.C_GOOD],
		["crash", str(sim.accidents), Tr.t("hud.cap.crash"), Color(1.0, 0.62, 0.3)],
		["angry", str(sim.angry), Tr.t("hud.cap.angry"), Color(1.0, 0.45, 0.42)],
		["clock", Tr.t("res.secs", [sim.avg_wait()]), Tr.t("res.wait"), Color(0.6, 0.85, 1.0)]]
	if sim.vip_served > 0:
		list.append(["vip", str(sim.vip_served), Tr.t("res.vip"), Color(1.0, 0.8, 0.3)])
	if sim.combo_served > 0:
		list.append(["combo", str(sim.combo_served), Tr.t("res.combo"), Color(0.8, 0.86, 0.95)])
	if sim.amb.saved > 0 and list.size() < 6:
		list.append(["ambulance", str(sim.amb.saved), Tr.t("res.rescued"), Color(0.6, 1.0, 0.65)])
	var goals := VBoxContainer.new()           # (counted before the coins, so that their sum is right)
	goals.add_theme_constant_override("separation", 10)
	_count_and_reward(v, goals, win)
	v.add_child(_tiles(list))
	v.add_child(_pay_coins())
	v.add_child(goals)
	_modal(title, lines, buttons, v, "star" if good else "warn", Ui.C_ACCENT if good else Color(1.0, 0.5, 0.42))
	if first and replay.ready():
		_start_film()


## Challenges, the numbers of the album and new stickers; adds what is worth telling to the result.
func _count_and_reward(v: VBoxContainer, goals: VBoxContainer, win: bool) -> void:
	if not stage_override.is_empty():
		return
	var id: int = int(stage["id"])
	if id > 0:
		var fresh := 0
		if win:
			fresh = Ch.fulfilled(id, sim) & ~Save.challenges(id)
			if Save.claim_challenges(id, fresh) > 0:
				Snd.sfx("challenge")
		var rows := _challenge_rows(true, fresh)
		if rows != null:
			goals.add_child(rows)
	Save.count_up({"served": sim.served, "clean": 1 if win and sim.accidents == 0 and id > 0 else 0, "bridges": int(sim.tally.get("bridge", 0)), "perks": sim.perks_taken.size(),
		"fines": sim.fines, "rescued": sim.amb.saved, "vip": sim.vip_served, "riders": sim.tram.riders, "combo": sim.combo_served, "daily": 1 if id < 0 and win and Save.daily_coins(Lv.daily_key()) == 0 else 0})
	var won: Array = Save.claim_stickers()
	if won.is_empty():
		return
	Snd.sfx("sticker")
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.layout_direction = _dir()
	row.add_theme_constant_override("separation", 12)
	for k in mini(won.size(), 4):
		var sid: String = won[k]
		var pic := W.Painter.new(func(ci: Control) -> void: Sticker.draw(ci, ci.size * 0.5, 29.0, sid, true))
		pic.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		pic.custom_minimum_size = Vector2(66, 66)
		row.add_child(pic)
	var pay := 0
	for sid2 in won:
		pay += int(Ach.LIST[sid2][4])
	var text := Tr.t("al.new", [Tr.t("st." + str(won[0]))]) if won.size() == 1 else Tr.t("al.new_n", [won.size()])
	row.add_child(Ui.label("%s   %s" % [text, Tr.t("al.pays", [pay])], 17, Color(1.0, 0.85, 0.45)))
	v.add_child(row)


# ------------------------------------------------------------------ the film of the growing town
func _start_film() -> void:
	if phase != "result" or not replay.ready():
		return
	phase = "film"
	Snd.sfx("film")
	if modal != null:
		modal.visible = false
	hud.visible = false
	world.film = true
	popups.clear()
	fx.clear()
	_film_cam = [zoom, pan]
	replay.start(sim, build)
	film_bar = _film_overlay()
	ui_root.add_child(film_bar)


func _stop_film() -> void:
	if phase != "film":
		return
	phase = "result"
	replay.stop(sim, build)
	world.film = false
	hud.visible = true
	if film_bar != null:
		film_bar.queue_free()
		film_bar = null
	zoom = _film_cam[0]
	pan = _film_cam[1]
	if modal != null:
		modal.visible = true


func _film_step(delta: float) -> void:
	var on: bool = replay.update(sim, build, minf(delta, 0.1))
	_step_t -= delta
	if replay.fresh and _step_t <= 0.0:
		_step_t = 0.4
		Snd.sfx("place")
	var cam: Array = replay.camera(area_px, VIEW, zoom_min)
	zoom = cam[0]
	pan = VIEW * 0.5 - (cam[1] as Vector2) * zoom
	_clamp_pan()
	film_bar.get_node("paint").queue_redraw()
	if not on:
		Snd.sfx("ding")
		_stop_film()


## Black bars like in the cinema (where the tool bars usually are), the hour, the cars served so far and a way out.
func _film_overlay() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	var p := W.Painter.new(func(ci: Control) -> void:
		var bar := Color(0.03, 0.04, 0.06)
		ci.draw_rect(Rect2(0, 0, 1280, MAP_OFF.y), bar)
		ci.draw_rect(Rect2(0, MAP_OFF.y + VIEW.y, 1280, 720.0 - MAP_OFF.y - VIEW.y), bar)
		var f := Tr.font()
		var text := Tr.t("film.title")
		ci.draw_string(f, Vector2(140, 40), text, HORIZONTAL_ALIGNMENT_CENTER, 1000, 26, Color(1.0, 0.86, 0.5))
		var h: float = sim.hour()
		W.Icons.draw(ci, "clock", Vector2(60, 672), 13.0, Color(0.75, 0.85, 1.0))
		ci.draw_string(f, Vector2(84, 681), Tr.t("film.day", [int(h), int(fmod(h, 1.0) * 60.0)]), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
		W.Icons.draw(ci, "flag", Vector2(190, 672), 13.0, Ui.C_GOOD)
		ci.draw_string(f, Vector2(214, 681), str(int(replay.now.get("served", 0))), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
		var u: float = clampf(replay.t / replay.LENGTH, 0.0, 1.0)
		ci.draw_rect(Rect2(300, 668, 680, 6), Color(1, 1, 1, 0.2))
		ci.draw_rect(Rect2(300, 668, 680 * u, 6), Color(1.0, 0.8, 0.3))
		ci.draw_circle(Vector2(300 + 680 * u, 671), 8.0, Color(1.0, 0.86, 0.45))
		var a: float = clampf(1.0 - replay.t * 1.6, 0.0, 1.0)          # fade in
		if a > 0.0:
			ci.draw_rect(Rect2(0, MAP_OFF.y, 1280, VIEW.y), Color(0, 0, 0, a)))
	p.name = "paint"
	c.add_child(p)
	var b := Ui.button(Tr.t("film.skip"), Vector2(170, 52))
	b.position = Vector2(1080, 646)
	b.pressed.connect(_stop_film)
	c.add_child(b)
	return c


## Android back button: pause / resume while playing.
func on_back() -> void:
	if phase == "film":
		_stop_film()
		return
	if phase == "play" and not build.plan.is_empty():
		cancel_plan()
		return
	if phase == "play" and tool != "":
		release_tool()
		return
	if phase == "perk":
		return
	if phase == "play":
		_show_pause()
	elif phase == "paused":
		_resume()
	else:
		_to_menu()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and phase == "play":
		_show_pause()


# ------------------------------------------------------------------ camera (zoom + pan)
func map_pos() -> Vector2:
	return MAP_OFF + pan


## Zoom limits from the stage's playable area: a small early town is shown big, the full map smaller.
func _setup_camera() -> void:
	var a: Rect2i = sim.area
	area_px = Rect2(Vector2(a.position) * CELL, Vector2(a.size) * CELL)
	# the town always fills the screen width at the widest view (it scrolls up / down), however few tiles it has
	zoom_min = VIEW.x / area_px.size.x
	zoom_max = maxf(3.2, zoom_min * 1.7)
	zoom_close = clampf(maxf(DEFAULT_ZOOM, zoom_min * 1.4), zoom_min, zoom_max)


func _clamp_pan() -> void:
	var sz := area_px.size * zoom
	var tl := area_px.position * zoom
	# smaller than the window: centred; larger: the area's edge may not leave the window
	if sz.x <= VIEW.x:
		pan.x = (VIEW.x - sz.x) * 0.5 - tl.x
	else:
		pan.x = clampf(pan.x, VIEW.x - sz.x - tl.x, -tl.x)
	if sz.y <= VIEW.y:
		pan.y = (VIEW.y - sz.y) * 0.5 - tl.y
	else:
		pan.y = clampf(pan.y, VIEW.y - sz.y - tl.y, -tl.y)


## Zooms by `factor` keeping the map point under `focus` (screen coordinates) fixed.
func zoom_at(factor: float, focus: Vector2) -> void:
	var nz := clampf(zoom * factor, zoom_min, zoom_max)
	if is_equal_approx(nz, zoom):
		return
	var m := (focus - map_pos()) / zoom
	zoom = nz
	pan = (focus - m * zoom) - MAP_OFF
	_clamp_pan()


func _on_zoom_button(dir: int) -> void:
	Snd.sfx("click")
	var centre := MAP_OFF + VIEW * 0.5
	if dir == 0:
		zoom = zoom_min
		pan = Vector2.ZERO
		_clamp_pan()
	else:
		zoom_at(1.35 if dir > 0 else 1.0 / 1.35, centre)


# ------------------------------------------------------------------ input (mouse + touch)
func cell_at(p: Vector2) -> Vector2i:
	var q := (p - map_pos()) / zoom
	return Vector2i(int(floor(q.x / CELL)), int(floor(q.y / CELL)))


## Where the dragged garage would stand: under the pointer, or on the closest free spot right beside it.
func ghost_top_left() -> Vector2i:
	var tl := Vector2i(hover.x, hover.y - 1)
	if garage_fits(tl):
		return tl
	var p := (_lift(_ptr) - map_pos()) / zoom
	var best := tl
	var bd := CELL * 1.8
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var q := tl + Vector2i(dx, dy)
			var d := p.distance_to(Vector2(q.x + 0.5, q.y + 1.5) * CELL)
			if d < bd and garage_fits(q):
				bd = d
				best = q
	return best


func garage_fits(tl: Vector2i) -> bool:
	return sim.can_place_garage(tl.x, tl.y) and build.site_free(tl.x, tl.y)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		_key(event as InputEventKey)
		return
	if phase != "play":
		return
	# Touch is handled natively. Mouse events synthesised from touch carry device id -1 and are ignored here.
	if event is InputEventScreenTouch:
		_on_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_on_drag(event as InputEventScreenDrag)
	elif event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		zoom_at(mg.factor, mg.position)
	elif event is InputEventPanGesture:
		pan -= (event as InputEventPanGesture).delta * 10.0
		_clamp_pan()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		_touch_mode = false
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					zoom_at(1.18, mb.position)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					zoom_at(1.0 / 1.18, mb.position)
			MOUSE_BUTTON_MIDDLE:
				_mid_drag = mb.pressed
				_mid_last = mb.position
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_press(mb.position, "")
				else:
					_release()
			MOUSE_BUTTON_RIGHT:
				if mb.pressed:
					_press(mb.position, "erase")
				else:
					_release()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		_touch_mode = false
		if _mid_drag:
			pan += mm.position - _mid_last
			_mid_last = mm.position
			_clamp_pan()
		else:
			_motion(mm.position)


func _on_touch(st: InputEventScreenTouch) -> void:
	if st.device == InputEvent.DEVICE_ID_EMULATION:
		return
	_touch_mode = true
	if st.pressed:
		_touches[st.index] = st.position
		if _touches.size() == 1:
			_gesture = false
			_touch_id = st.index
			_pend = {"p": st.position, "t": Time.get_ticks_msec()}
			hover = cell_at(_lift(st.position))
		elif _touches.size() == 2:
			# a second finger turns the touch into a camera gesture: drop any pending build
			_pend = {}
			_cancel_build()
			_gesture = true
			_pinch_reset()
	else:
		_touches.erase(st.index)
		if st.index == _touch_id:
			_touch_id = -1
			if not _gesture:
				_flush_pending()
				_release()
		if _touches.is_empty():
			_gesture = false
			_pend = {}
		elif _touches.size() >= 2:
			_pinch_reset()


func _on_drag(sd: InputEventScreenDrag) -> void:
	if sd.device == InputEvent.DEVICE_ID_EMULATION or not _touches.has(sd.index):
		return
	_touches[sd.index] = sd.position
	if _gesture:
		if _touches.size() >= 2:
			_pinch_update()
		return
	if sd.index != _touch_id:
		return
	if not _pend.is_empty():
		var moved := (sd.position as Vector2).distance_to(_pend["p"])
		if moved > 6.0 or Time.get_ticks_msec() - int(_pend["t"]) > 90:
			_flush_pending()
	_motion(sd.position)


func _two_touches() -> Array:
	var keys := _touches.keys()
	keys.sort()
	return [_touches[keys[0]], _touches[keys[1]]]


func _pinch_reset() -> void:
	if _touches.size() < 2:
		return
	var tt := _two_touches()
	_pinch_dist = maxf((tt[0] as Vector2).distance_to(tt[1]), 1.0)
	_pinch_mid = ((tt[0] as Vector2) + (tt[1] as Vector2)) * 0.5


func _pinch_update() -> void:
	var tt := _two_touches()
	var d := maxf((tt[0] as Vector2).distance_to(tt[1]), 1.0)
	var mid := ((tt[0] as Vector2) + (tt[1] as Vector2)) * 0.5
	zoom_at(d / _pinch_dist, mid)
	pan += mid - _pinch_mid
	_clamp_pan()
	_pinch_dist = d
	_pinch_mid = mid


func _cancel_build() -> void:
	_ptr_pan = false
	planner.cancel()
	dragging = false
	drag_tool = ""


func _flush_pending() -> void:
	if _pend.is_empty():
		return
	var p: Vector2 = _pend["p"]
	_pend = {}
	_press_now(p, "")


func _key(k: InputEventKey) -> void:
	if k.keycode == KEY_H and phase == "play" and hud.btn_heat != null:
		hud.btn_heat.button_pressed = not hud.btn_heat.button_pressed
		return
	if not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_1:
			_set_speed(1)
		KEY_2:
			_set_speed(2)
		KEY_3:
			_set_speed(3)
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			_on_zoom_button(1)
		KEY_MINUS, KEY_KP_SUBTRACT:
			_on_zoom_button(-1)
		KEY_0:
			_on_zoom_button(0)
		KEY_ENTER, KEY_KP_ENTER:
			confirm_plan()
		KEY_BACKSPACE, KEY_DELETE:
			cancel_plan()
		KEY_Z:
			undo_plan()
		KEY_ESCAPE:
			on_back()


func _lift(p: Vector2) -> Vector2:
	if _touch_mode and Save.get_setting("finger_offset"):
		return p - Vector2(0, FINGER_LIFT)
	return p


func _press(p: Vector2, override: String) -> void:
	_press_now(p, override)


func _press_now(p: Vector2, override: String) -> void:
	var c := cell_at(_lift(p))
	hover = c
	_ptr = p
	_ptr_down = p
	hud.close_popups()
	if pending_tool == "cancel":
		clear_pending()                  # a new touch closes the "cancel this work?" question
	_cancel_cell = Vector2i(-1, -1)
	_pan_dist = 0.0
	if phase == "play" and override == "" and CANCEL_TOOLS.has(tool) and sim.inb(c.x, c.y) and not build.work_at(c.x, c.y).is_empty():
		_cancel_cell = c                 # a plain tap (no drag) on it will offer to cancel the work
	if tool == "" and override == "":
		_ptr_pan = true
		_ptr_last = p
		_ptr_tap(p)
		return
	if not sim.inb(c.x, c.y):
		return
	var t := override if override != "" else tool
	if t == "":
		# plain pointer: dragging moves the map
		_ptr_pan = true
		_ptr_last = p
		return
	drag_tool = t
	_drag_primary = override == ""
	dragging = true
	last_cell = c
	if _drag_primary and PLACE_TOOLS.has(t):
		dragging = false
		_set_pending(t, c)
		return
	if t.begins_with("g"):
		return
	if STROKE_TOOLS.has(t):
		planner.begin(t, c)
		_stroke_error()
		return
	if t == "erase":
		planner.remember()
		_erase_ver = build.plan_ver
	var r := _apply(t, c, true)
	if not DRAG_TOOLS.has(t):
		dragging = false
		if _drag_primary and r == "":
			release_tool()


## Double-tap / double-click on the empty map: switch between the whole map and a close-up there.
func _ptr_tap(p: Vector2) -> void:
	var now := Time.get_ticks_msec()
	if now - _tap_t < 380 and p.distance_to(_tap_p) < 30.0:
		_tap_t = -10000
		_ptr_pan = false
		Snd.sfx("click")
		if zoom > zoom_min + 0.08:
			zoom = zoom_min
			pan = Vector2.ZERO
			_clamp_pan()
		else:
			zoom_at(zoom_close / zoom, p)
		return
	_tap_t = now
	_tap_p = p


func _motion(p: Vector2) -> void:
	var c := cell_at(_lift(p))
	hover = c
	if _ptr_pan:
		_pan_dist += p.distance_to(_ptr_last)
		pan += p - _ptr_last
		_ptr_last = p
		_clamp_pan()
		return
	if not dragging:
		return
	_ptr = p
	if planner.active:
		planner.move((_lift(p) - map_pos()) / zoom)
		_stroke_error()
		return
	if not DRAG_TOOLS.has(drag_tool) or not sim.inb(c.x, c.y) or c == last_cell:
		return
	var cur := last_cell
	var guard := 0
	while cur != c and guard < 64:
		guard += 1
		var dx := c.x - cur.x
		var dy := c.y - cur.y
		var prev := cur
		if absi(dx) >= absi(dy):
			cur.x += signi(dx)
		else:
			cur.y += signi(dy)
		if drag_tool == "oneway":
			var dd := 0
			if cur.x > prev.x:
				dd = 0
			elif cur.x < prev.x:
				dd = 1
			elif cur.y > prev.y:
				dd = 2
			else:
				dd = 3
			_report(sim.set_oneway(prev.x, prev.y, dd))
			_report(sim.set_oneway(cur.x, cur.y, dd))
			continue
		_apply(drag_tool, cur, false)
	last_cell = c


func _stroke_error() -> void:
	if planner.error != "":
		_report(planner.error)
		planner.error = ""


## While a plan or a garage is dragged to the edge of the screen the map moves along.
func _edge_pan(delta: float) -> void:
	if not dragging or phase != "play" or _ptr.distance_to(_ptr_down) < 40.0:
		return
	if not (planner.active or drag_tool.begins_with("g") or drag_tool == "erase"):
		return
	var v := Vector2.ZERO
	var r := Rect2(MAP_OFF, VIEW)
	v.x = clampf((r.position.x + EDGE_PAN - _ptr.x) / EDGE_PAN, 0.0, 1.0) - clampf((_ptr.x - r.end.x + EDGE_PAN) / EDGE_PAN, 0.0, 1.0)
	v.y = clampf((r.position.y + EDGE_PAN - _ptr.y) / EDGE_PAN, 0.0, 1.0) - clampf((_ptr.y - r.end.y + EDGE_PAN) / EDGE_PAN, 0.0, 1.0)
	if v == Vector2.ZERO:
		return
	var before := pan
	pan += v * 420.0 * delta
	_clamp_pan()
	if pan != before:
		_motion(_ptr)


func _release() -> void:
	var tapped := _cancel_cell
	if tapped.x >= 0 and (_pan_dist > 14.0 or (dragging and last_cell != tapped)):
		tapped = Vector2i(-1, -1)
	_cancel_cell = Vector2i(-1, -1)
	_release_inner()
	if tapped.x >= 0 and phase == "play" and not build.work_at(tapped.x, tapped.y).is_empty():
		_set_pending("cancel", tapped)       # the tick in the top bar cancels the work, the cross leaves it be


func _release_inner() -> void:
	_ptr_pan = false
	if planner.active:
		if planner.end():
			Snd.sfx("click")
		dragging = false
		_refresh_plan_bar()
		return
	if _erase_ver >= 0:
		planner.forget_if_same(_erase_ver)
		_erase_ver = -1
	if dragging and drag_tool.begins_with("g"):
		var tl := ghost_top_left()
		if _drag_primary:
			_set_pending(drag_tool, tl)         # planned first: the tick in the top bar builds it
		else:
			_report(sim.build(drag_tool, tl.x, tl.y))
	elif dragging and _drag_primary and drag_tool != "erase":
		release_tool()      # erase / bridge / one-way: one stroke, then the pointer is back
	dragging = false


func _apply(t: String, c: Vector2i, first: bool) -> String:
	if t == "road" or t == "avenue":
		# roads are *planned* first; a crew builds them once the player approves the plan
		var pr: String = build.plan_add(c.x, c.y, 1 if t == "road" else 2)
		_report(pr)
		return pr
	if t == "erase":
		# demolition is planned like building: the tiles are marked, the tick sends the demolition crew
		if build.plan_has(c.x, c.y) and not build.plan_is_demo(c.x, c.y):
			build.plan_remove(c.x, c.y)          # a planned (not yet built) road tile: just drop the plan
			return ""
		if not first and sim.bld[sim.idx(c.x, c.y)] >= 0:
			return "skip"
		var dr: String = build.plan_add_demo(c.x, c.y, first)
		_report(dr)
		return dr
	var r: String = sim.build(t, c.x, c.y)
	_report(r)
	return r


# ------------------------------------------------------------------ road plan: approve / cancel
## The plan's price sits in the hint line at the bottom; the build / cancel buttons live in the top bar beside the speed buttons.
func _refresh_plan_bar() -> void:
	var show := _bar_wanted()
	_plan_shown = show
	if not show:
		hud.set_plan(false, "", false)
		return
	hud.set_undo(pending_tool == "" and planner.can_undo())
	if pending_tool == "cancel":
		var wi: Dictionary = build.work_at(pending_cell.x, pending_cell.y)
		var okc: bool = pending_valid() and sim.money >= pending_cost()
		var ctxt: String
		if wi.is_empty():
			ctxt = Tr.t("err.cancel_done")
		elif int(wi["back"]) < 0:
			ctxt = Tr.t("cancel.restore", [_work_label(wi), -int(wi["back"])])
		else:
			ctxt = Tr.t("cancel.info", [_work_label(wi), int(wi["back"])])
		hud.set_plan(true, ctxt, okc)
		return
	if pending_tool != "":
		var ok := pending_valid()
		var label := _pending_label()
		var txt := "%s  -  $%d" % [label, pending_cost()] if ok else "%s  -  %s" % [label, Tr.t(_pending_problem())]
		if ok and sim.money < pending_cost():
			txt += "   " + Tr.t("plan.short", [pending_cost() - sim.money])
		hud.set_plan(true, txt, ok and sim.money >= pending_cost())
		return
	var fees: int = build.plan_fees()
	var text: String
	if build.plan_all_demo():
		text = Tr.t("plan.demo_info", [build.plan.size(), build.plan_refund()])
		hud.set_plan(true, text, true)
		return
	if fees > 0:
		text = Tr.t("plan.info2", [build.plan.size(), build.plan_total(), fees])
	else:
		text = Tr.t("plan.info", [build.plan.size(), build.plan_total()])
	if sim.free_uses("clear") > 0:
		text += "   " + Tr.t("plan.freeclear", [sim.free_uses("clear")])
	var short: int = build.plan_total() - sim.money
	if short > 0:
		text += "   " + Tr.t("plan.short", [short])
	hud.set_plan(true, text, short <= 0)


func _bar_wanted() -> bool:
	return phase == "play" and (not build.plan.is_empty() or pending_tool != "")


func _set_pending(t: String, c: Vector2i) -> void:
	pending_tool = t
	pending_cell = c
	Snd.sfx("click")
	_refresh_plan_bar()


func clear_pending() -> void:
	if pending_tool == "":
		return
	pending_tool = ""
	pending_cell = Vector2i(-1, -1)
	_refresh_plan_bar()


## Name of the work in progress for the "cancel?" question.
func _work_label(wi: Dictionary) -> String:
	var what: String = str(wi["what"])
	if what == "garage" or what == "garage_demo" or what == "garage_closing":
		return Tr.t("cancel.l." + what, [Tr.t("type.%d" % int(wi["type"]))])
	return Tr.t("cancel.l." + what)


func _pending_label() -> String:
	if pending_tool.begins_with("g"):
		return Tr.t("type.%d" % int(pending_tool.substr(1)))
	return Tr.t("tool." + pending_tool)


func pending_cost() -> int:
	var c := pending_cell
	if pending_tool == "cancel":
		var wi: Dictionary = build.work_at(c.x, c.y)
		return maxi(0, -int(wi["back"])) if not wi.is_empty() else 0
	match pending_tool:
		"signal":
			return 0 if sim.free_uses("signal") > 0 else int(D.TOOL_INFO["signal"]["cost"])
		"round":
			return 0 if sim.free_uses("round") > 0 else int(D.TOOL_INFO["round"]["cost"])
		"radar", "stop", "tram":
			return int(D.TOOL_INFO[pending_tool]["cost"])
		"bay", "turbo":
			return maxi(0, build.upgrade_cost(pending_tool, c.x, c.y))
	if pending_tool.begins_with("g"):
		return garage_cost(int(pending_tool.substr(1)), c)
	return 0


## What a garage costs on this spot: the building itself plus breaking up the rocks under it.
func garage_cost(type: int, tl: Vector2i) -> int:
	var base: int = 0 if sim.free_uses("g%d" % type) > 0 else sim.price("garage", int(D.TYPES[type]["cost"]))
	return base + int(build.site_rocks(tl.x, tl.y)[1])


## Why the marked spot cannot be built on ("" when it can).
func _pending_problem() -> String:
	if pending_tool == "cancel":
		return "" if not build.work_at(pending_cell.x, pending_cell.y).is_empty() else "err.cancel_done"
	var c := pending_cell
	if not sim.inb(c.x, c.y):
		return "err.space"
	var i: int = sim.idx(c.x, c.y)
	match pending_tool:
		"signal", "round":
			if build.fixture_busy(c.x, c.y):
				return "err.working"
			if sim.road[i] == 0:
				return "err.junction_road"
			if sim.ctrl[i] == 3:
				return "err.not_bridge"
			if sim.nbr_count(i) < 3:
				return "err.junction_3"
		"radar", "stop", "tram":
			return build.extra_problem(pending_tool, c.x, c.y)
		"bay", "turbo":
			if sim.garage_at_cell(c.x, c.y) == null and build.site_at(c.x, c.y).is_empty():
				return "err.tap_garage"
			if build.upgrade_cost(pending_tool, c.x, c.y) < 0:
				return "err.max_bays" if pending_tool == "bay" else "err.max_turbo"
		_:
			if pending_tool.begins_with("g") and (not sim.can_place_garage(c.x, c.y) or not build.site_free(c.x, c.y)):
				return "err.space"
	return ""


func pending_valid() -> bool:
	return pending_tool != "" and _pending_problem() == ""


func _confirm_pending() -> void:
	if pending_tool == "cancel":
		var cr0: String = build.cancel_work(pending_cell.x, pending_cell.y)
		if cr0 == "":
			clear_pending()
			_toast(Tr.t("cancel.done"), 2.0, "good")
		else:
			_report(cr0)
		return
	if pending_tool == "signal" or pending_tool == "round":
		# a technician's truck fits it: a quick job, but not instant
		var fr := build.start_fixture(1 if pending_tool == "signal" else 2, pending_cell.x, pending_cell.y)
		if fr == "" or fr == "skip":
			release_tool()
			if fr == "":
				Snd.sfx("place")
		else:
			_report(fr)
		return
	if EXTRA_TOOLS.has(pending_tool):
		var er := build.start_extra(pending_tool, pending_cell.x, pending_cell.y)
		if er == "":
			release_tool()
			Snd.sfx("place")
		else:
			_report(er)
		return
	if pending_tool.begins_with("g"):
		# a garage is built by builders on a site, slower than a road or a bridge
		var gr := build.start_site(int(pending_tool.substr(1)), pending_cell.x, pending_cell.y)
		if gr == "":
			release_tool()
			Snd.sfx("place")
			_toast(Tr.t("plan.site"), 2.6, "work")
		else:
			_report(gr)
		return
	var t := pending_tool
	var c := pending_cell
	var r: String
	if (t == "bay" or t == "turbo") and not build.site_at(c.x, c.y).is_empty():
		r = build.upgrade_site(t, c.x, c.y)      # still being built: the extra is finished together with it
		if r == "":
			_toast(Tr.t("plan.site_extra"), 2.4, "work")
	else:
		r = sim.build(t, c.x, c.y)
	if r == "":
		release_tool()          # built: the pointer is free again
	else:
		_report(r)              # not built (money, spot): the mark stays so it can be moved


func _fix_power() -> void:
	if phase == "play" and sim.is_blackout() and not sim.fix_power():
		_toast("power.nomoney", 2.0, "error")


func _buy_generator() -> void:
	if phase == "play" and not sim.has_generator and not sim.buy_generator():
		_toast("power.nomoney", 2.0, "error")


func confirm_plan() -> void:
	if phase != "play":
		return
	if pending_tool != "":
		_confirm_pending()
		return
	var digs: bool = false
	var demo: bool = build.plan_all_demo()
	var waits: bool = false
	for e in build.plan:
		if int(e.get("fee", 0)) > 0:
			digs = true
		if bool(e.get("busy", false)):
			waits = true
	var bridge: bool = not build.plan.is_empty()
	for e in build.plan:
		bridge = bridge and bool(e.get("bridge", false))
	var crane: bool = demo and not build.plan.is_empty()          # only stations, cameras and trams are taken away
	for e in build.plan:
		crane = crane and (e.has("tram_ref") or ["radar", "stop"].has(str(e.get("what", ""))))
	var rail: bool = not build.plan.is_empty() and bool(build.plan[0].get("rail", false))
	var r := build.confirm()
	if r == "":
		planner.reset()
		release_tool()      # the crew takes over: the pointer is free again
		Snd.sfx("place")
		_toast(Tr.t("plan.crane" if crane else ("plan.demo_wait" if waits else "plan.demo") if demo else ("plan.dig" if digs else ("plan.bridge" if bridge else ("plan.rail" if rail else "plan.crew")))), 2.4, "work")
	else:
		_report(r)


func cancel_plan() -> void:
	if pending_tool != "":
		release_tool()          # drops the marked spot and puts the pointer back
		Snd.sfx("click")
		return
	planner.reset()
	build.plan_clear()
	release_tool()
	Snd.sfx("click")


func undo_plan() -> void:
	if phase == "play" and pending_tool == "" and not planner.active and planner.can_undo():
		planner.undo()
		Snd.sfx("undo")


func _report(msg: String) -> void:
	if msg == "" or msg == "skip":
		return
	var now := Time.get_ticks_msec() / 1000.0
	if msg == _last_msg and now - _last_msg_t < 1.5:
		return
	_last_msg = msg
	_last_msg_t = now
	Snd.sfx("error")
	_toast(msg, 2.0, "error")


# ------------------------------------------------------------------ loop
func _process(delta: float) -> void:
	if phase == "play" and speed > 0:
		# after a hiccup the game does not try to catch up (that would only make the next frame late as well)
		var remain := minf(delta, 0.1) * float(speed) * TIME_SCALE
		while remain > 0.0:
			var s := minf(remain, 0.05)
			sim.update(s)
			remain -= s
		if sim.over:
			_show_result()
		elif not sim.perk_choices.is_empty():
			_show_perks()
	if phase == "play":
		build.update(minf(delta, 0.1))
		replay.watch(sim, build, delta)
	elif phase == "film":
		_film_step(delta)
	Snd.siren(phase == "play" and sim.amb.on and sim.amb.state == "go")
	if sim.is_blackout() != _dark:
		_dark = sim.is_blackout()
		if not _dark:
			Snd.sfx("poweron")
	if pending_tool != "" or (_plan_shown and sim.money != _bar_money):
		_bar_money = sim.money
		_bar_ver = build.plan_ver
		_refresh_plan_bar()         # keeps the tick enabled / greyed as the money changes
	elif build.plan_ver != _bar_ver or _plan_shown != _bar_wanted():
		_bar_ver = build.plan_ver
		_refresh_plan_bar()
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
	_flush_if_due()
	_keyboard_pan(delta)
	_edge_pan(delta)
	var zs := Vector2(zoom, zoom)
	stage_root.position = map_pos() + shake_off
	stage_root.scale = zs
	vignette.visible = bool(Save.get_setting("fx"))
	hud.update_hud(sim, delta)


func _flush_if_due() -> void:
	if not _pend.is_empty() and Time.get_ticks_msec() - int(_pend["t"]) > 90:
		_flush_pending()


func _keyboard_pan(delta: float) -> void:
	if phase != "play" or area_px.size.x * zoom <= VIEW.x and area_px.size.y * zoom <= VIEW.y:
		return
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		v.x += 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		v.x -= 1.0
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		v.y += 1.0
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		v.y -= 1.0
	if v != Vector2.ZERO:
		pan += v.normalized() * 520.0 * delta
		_clamp_pan()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.202, 0.245, 0.301))
