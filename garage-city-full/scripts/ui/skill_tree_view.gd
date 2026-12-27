extends Control
## The skill tree screen: a big, zoomable and draggable map of permanent upgrades, paid with coins.
## Drag to move, mouse wheel / pinch / the + - buttons to zoom, tap a skill to read it, "Upgrade" to buy the next level.

const Sk = preload("res://scripts/core/skills.gd")
const Save = preload("res://scripts/systems/save.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const Snd = preload("res://scripts/systems/snd.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const W = preload("res://scripts/ui/widgets.gd")

signal closed

const SX := 132.0            # px between neighbouring columns at zoom 1
const SY := 118.0            # px between rows
const NODE_R := 36.0
const TOP_H := 64.0
const ZOOM_MIN := 0.45
const ZOOM_MAX := 2.4
const BOUNDS := Rect2(-6.9, -0.8, 13.8, 5.8)      # in column / row units

var PANEL_H := 136.0               # taller in Arabic (its lines are taller)
var zoom := 0.7
var origin := Vector2(640, 90)       # canvas position of the Garage HQ
var selected := ""
var canvas: Control
var coin_lbl: Label
var prog_lbl: Label
var p_icon: Control
var p_name: Label
var p_desc: Label
var p_state: Label
var p_cost: Label
var p_coin: Control
var p_buy: Button
var _anim := 0.0
var _flash := {}                     # id -> 1..0 burst after buying
var _touches := {}
var _moved := 0.0
var _mouse_down := false
var _pinch_d := 0.0


class Canvas extends Control:
	var view
	func _draw() -> void:
		view._draw_canvas(self)


func _ready() -> void:
	PANEL_H = 158.0 if Tr.is_ar() else 136.0
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.12, 0.18)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	canvas = Canvas.new()
	canvas.view = self
	canvas.clip_contents = true
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.anchor_right = 1.0
	canvas.anchor_bottom = 1.0
	canvas.offset_top = TOP_H
	canvas.offset_bottom = -PANEL_H
	add_child(canvas)
	_build_top()
	_build_panel()
	canvas.resized.connect(fit)
	call_deferred("fit")
	_refresh()


# ------------------------------------------------------------------ layout
func _build_top() -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = TOP_H
	bar.add_theme_stylebox_override("panel", Ui.box(Color(0.15, 0.19, 0.25, 0.98), 0, Color(1, 1, 1, 0.1), 0))
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL if Tr.is_ar() else Control.LAYOUT_DIRECTION_LTR
	bar.add_child(row)
	var back := Ui.button(Tr.t("menu.back"), Vector2(130, 44))
	back.pressed.connect(func(): Snd.sfx("click"); closed.emit())
	row.add_child(back)
	var title := Ui.label(Tr.t("sk.title"), 30, Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	prog_lbl = Ui.label("", 16, Ui.C_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	prog_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(prog_lbl)
	row.add_child(_coin_chip())
	for z in [["zoom_out", -1], ["zoom_in", 1], ["fit", 0]]:
		var zb := W.RoundBtn.new(str(z[0]), 48.0, 44.0)
		var dir: int = int(z[1])
		zb.pressed.connect(func(): _zoom_button(dir))
		row.add_child(zb)


func _coin_chip() -> Control:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", Ui.box(Color(0.08, 0.1, 0.15, 0.95), 22, Color(1.0, 0.8, 0.28, 0.7), 2))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.layout_direction = Control.LAYOUT_DIRECTION_RTL if Tr.is_ar() else Control.LAYOUT_DIRECTION_LTR
	chip.add_child(h)
	var ic := W.IconView.new("coin", 32, Color.WHITE, Color(0.85, 0.62, 0.1))
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	coin_lbl = Ui.label("0", 26, Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	coin_lbl.custom_minimum_size = Vector2(70, 0)
	h.add_child(coin_lbl)
	return chip


func _build_panel() -> void:
	var pan := PanelContainer.new()
	pan.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	pan.offset_top = -PANEL_H
	pan.add_theme_stylebox_override("panel", Ui.box(Color(0.15, 0.19, 0.25, 0.98), 0, Color(1, 1, 1, 0.1), 0))
	add_child(pan)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL if Tr.is_ar() else Control.LAYOUT_DIRECTION_LTR
	pan.add_child(row)
	p_icon = W.IconView.new("star", 76, Color.WHITE, Color(0.3, 0.35, 0.45))
	p_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(p_icon)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid.add_theme_constant_override("separation", 2)
	row.add_child(mid)
	p_name = Ui.label("", 24, Ui.C_ACCENT)
	mid.add_child(p_name)
	p_desc = Ui.label("", 16, Ui.C_TEXT)
	p_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mid.add_child(p_desc)
	p_state = Ui.label("", 16, Ui.C_DIM)
	p_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mid.add_child(p_state)
	var right := VBoxContainer.new()
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right.add_theme_constant_override("separation", 6)
	row.add_child(right)
	var cr := HBoxContainer.new()
	cr.alignment = BoxContainer.ALIGNMENT_CENTER
	cr.add_theme_constant_override("separation", 6)
	cr.layout_direction = Control.LAYOUT_DIRECTION_RTL if Tr.is_ar() else Control.LAYOUT_DIRECTION_LTR
	p_coin = W.IconView.new("coin", 26, Color.WHITE, Color(0.85, 0.62, 0.1))
	cr.add_child(p_coin)
	p_cost = Ui.label("", 24, Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	cr.add_child(p_cost)
	right.add_child(cr)
	p_buy = Ui.button(Tr.t("sk.buy"), Vector2(200, 52), Ui.C_GOOD)
	p_buy.pressed.connect(_buy)
	right.add_child(p_buy)


# ------------------------------------------------------------------ state
func _levels() -> Dictionary:
	return Save.skill_levels()


func _refresh() -> void:
	var lv := _levels()
	coin_lbl.text = str(Save.coins())
	var pr: Vector2i = Sk.progress(lv)
	prog_lbl.text = Tr.t("sk.progress", [pr.x, pr.y])
	_refresh_panel()
	canvas.queue_redraw()


func _refresh_panel() -> void:
	if selected == "":
		p_icon.visible = false
		p_name.text = Tr.t("sk.hq")
		p_desc.text = Tr.t("sk.hint")
		p_state.text = Tr.t("sk.hint2")
		p_cost.text = ""
		p_coin.visible = false
		p_buy.visible = false
		return
	var lv := _levels()
	var id := selected
	var cur: int = int(lv.get(id, 0))
	var mx: int = Sk.max_level(id)
	var br: Dictionary = Sk.BRANCHES[int(Sk.NODES[id]["br"])]
	var col: Color = br["color"]
	p_icon.visible = true
	(p_icon as W.IconView).set_icon(str(Sk.NODES[id]["icon"]), Color.WHITE)
	(p_icon as W.IconView).back = col.darkened(0.35)
	p_icon.queue_redraw()
	p_name.text = Tr.t("sk.%s.n" % id)
	p_name.add_theme_color_override("font_color", col.lightened(0.25))
	var desc := Tr.t("sk.%s.d" % id)
	if id.begins_with("p_"):
		desc += " " + Tr.t("sk.perknote")
	p_desc.text = desc
	var unlocked: bool = Sk.unlocked(id, lv)
	var state := ""
	if cur >= mx:
		state = Tr.t("sk.maxed", [Sk.amount_text(id, cur)])
	elif not unlocked:
		var names: Array = []
		for r in Sk.NODES[id]["req"]:
			if int(lv.get(r, 0)) < 1:
				names.append(Tr.t("sk.%s.n" % r))
		state = Tr.t("sk.locked", [" + ".join(names)])
	else:
		state = Tr.t("sk.level", [cur, mx, Sk.amount_text(id, cur) if cur > 0 else "-", Sk.amount_text(id, cur + 1)])
	p_state.text = state
	p_buy.visible = cur < mx
	p_coin.visible = cur < mx
	if cur < mx:
		var cost: int = Sk.cost(id, cur)
		p_cost.text = str(cost)
		var can: bool = unlocked and Save.coins() >= cost
		p_buy.disabled = not can
		p_cost.add_theme_color_override("font_color", Ui.C_ACCENT if Save.coins() >= cost else Ui.C_BAD)
		p_buy.text = Tr.t("sk.buy") if unlocked else Tr.t("sk.lockedbtn")
	else:
		p_cost.text = ""


func _buy() -> void:
	if selected == "":
		return
	var err: String = Save.buy_skill(selected)
	if err != "":
		Snd.sfx("click")
		p_state.text = Tr.t(err)
		return
	Snd.sfx("place")
	Snd.sfx("cash")
	_flash[selected] = 1.0
	_refresh()


# ------------------------------------------------------------------ camera
func fit() -> void:
	if canvas == null:
		return
	var sz: Vector2 = canvas.size
	if sz.x < 10.0 or sz.y < 10.0:
		return
	zoom = clampf(minf(sz.x / (BOUNDS.size.x * SX), sz.y / (BOUNDS.size.y * SY)), ZOOM_MIN, ZOOM_MAX)
	var c: Vector2 = BOUNDS.get_center() * Vector2(SX, SY) * zoom
	origin = sz * 0.5 - c
	canvas.queue_redraw()


func _zoom_button(dir: int) -> void:
	Snd.sfx("click")
	if dir == 0:
		fit()
	else:
		zoom_at(1.3 if dir > 0 else 1.0 / 1.3, canvas.size * 0.5)


## Zoom around a point of the canvas (canvas coordinates) so that point stays where it is.
func zoom_at(factor: float, p: Vector2) -> void:
	var nz: float = clampf(zoom * factor, ZOOM_MIN, ZOOM_MAX)
	var k: float = nz / zoom
	origin = p - (p - origin) * k
	zoom = nz
	_clamp()
	canvas.queue_redraw()


## The tree may leave the screen but never completely.
func _clamp() -> void:
	var sz: Vector2 = canvas.size
	var wr := Rect2(origin + BOUNDS.position * Vector2(SX, SY) * zoom, BOUNDS.size * Vector2(SX, SY) * zoom)
	if wr.end.x < sz.x * 0.35:
		origin.x += sz.x * 0.35 - wr.end.x
	if wr.position.x > sz.x * 0.65:
		origin.x -= wr.position.x - sz.x * 0.65
	if wr.end.y < sz.y * 0.35:
		origin.y += sz.y * 0.35 - wr.end.y
	if wr.position.y > sz.y * 0.65:
		origin.y -= wr.position.y - sz.y * 0.65


func _world(id: String) -> Vector2:
	return Vector2(float(Sk.NODES[id]["x"]) * SX, float(Sk.NODES[id]["y"]) * SY)


func _screen(id: String) -> Vector2:
	return origin + _world(id) * zoom


# ------------------------------------------------------------------ input (mouse + touch, like the stage itself)
func _in_canvas(p: Vector2) -> bool:
	return canvas.get_global_rect().has_point(p)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if st.pressed:
			if _in_canvas(st.position) or _touches.size() > 0:
				_touches[st.index] = st.position
				if _touches.size() == 1:
					_moved = 0.0
				else:
					_pinch_d = _touch_dist()
		else:
			var was_single: bool = _touches.size() == 1 and _touches.has(st.index)
			_touches.erase(st.index)
			if was_single and _moved < 12.0:
				_tap(st.position - canvas.global_position)
			_pinch_d = _touch_dist()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.device == InputEvent.DEVICE_ID_EMULATION or not _touches.has(sd.index):
			return
		_touches[sd.index] = sd.position
		if _touches.size() == 1:
			origin += sd.relative
			_moved += sd.relative.length()
			_clamp()
			canvas.queue_redraw()
		elif _touches.size() >= 2:
			var d := _touch_dist()
			if _pinch_d > 8.0 and d > 8.0:
				zoom_at(d / _pinch_d, _touch_mid() - canvas.global_position)
			origin += sd.relative * 0.5
			_clamp()
			_pinch_d = d
	elif event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		if _in_canvas(mg.position):
			zoom_at(mg.factor, mg.position - canvas.global_position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed and _in_canvas(mb.position):
			zoom_at(1.15, mb.position - canvas.global_position)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed and _in_canvas(mb.position):
			zoom_at(1.0 / 1.15, mb.position - canvas.global_position)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and _in_canvas(mb.position):
				_mouse_down = true
				_moved = 0.0
			elif not mb.pressed and _mouse_down:
				_mouse_down = false
				if _moved < 8.0:
					_tap(mb.position - canvas.global_position)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION or not _mouse_down:
			return
		origin += mm.relative
		_moved += mm.relative.length()
		_clamp()
		canvas.queue_redraw()


func _touch_dist() -> float:
	if _touches.size() < 2:
		return 0.0
	var ps: Array = _touches.values()
	return (ps[0] as Vector2).distance_to(ps[1])


func _touch_mid() -> Vector2:
	var ps: Array = _touches.values()
	return ((ps[0] as Vector2) + (ps[1] as Vector2)) * 0.5


## A tap on the canvas: pick the nearest skill under the finger (or nothing).
func _tap(p: Vector2) -> void:
	var best := ""
	var bd := NODE_R * zoom * 1.3
	for id in Sk.ORDER:
		var d: float = _screen(id).distance_to(p)
		if d < bd:
			bd = d
			best = id
	if best != selected:
		Snd.sfx("click")
	selected = best
	_refresh_panel()
	canvas.queue_redraw()


func _process(dt: float) -> void:
	_anim += dt
	for k in _flash.keys():
		_flash[k] = float(_flash[k]) - dt * 1.4
		if float(_flash[k]) <= 0.0:
			_flash.erase(k)
	if is_visible_in_tree():
		canvas.queue_redraw()


# ------------------------------------------------------------------ drawing
func _draw_canvas(ci: Control) -> void:
	var sz: Vector2 = ci.size
	var lv := _levels()
	var coins: int = Save.coins()
	var font: Font = Tr.font()
	# a quiet dotted floor that moves with the tree
	var step: float = 66.0 * zoom
	var ox: float = fposmod(origin.x, step)
	var oy: float = fposmod(origin.y, step)
	var gy := oy
	while gy < sz.y:
		var gx := ox
		while gx < sz.x:
			ci.draw_circle(Vector2(gx, gy), 1.6, Color(1, 1, 1, 0.07))
			gx += step
		gy += step
	# soft glow behind the middle
	for k in 5:
		ci.draw_circle(origin, (150.0 + float(k) * 70.0) * zoom, Color(1.0, 0.8, 0.3, 0.028))
	# the paths
	for id in Sk.ORDER:
		var n: Dictionary = Sk.NODES[id]
		var col: Color = Sk.BRANCHES[int(n["br"])]["color"]
		var own: bool = int(lv.get(id, 0)) > 0
		var parents: Array = n["req"]
		if parents.is_empty():
			_edge(ci, origin, _screen(id), col, own, true)
		for r in parents:
			_edge(ci, _screen(str(r)), _screen(id), col, own, int(lv.get(r, 0)) > 0)
	# branch banners
	var bx := [-5.2, -2.6, 0.0, 3.2, 5.8]
	for b in Sk.BRANCHES.size():
		var bc: Color = Sk.BRANCHES[b]["color"]
		var bp: Vector2 = origin + Vector2(float(bx[b]) * SX, 0.58 * SY) * zoom
		var txt: String = Tr.t("sk.br.%s" % Sk.BRANCHES[b]["key"])
		var fs: int = int(clampf(19.0 * zoom, 11.0, 30.0))
		var tw: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var rc := Rect2(bp.x - tw * 0.5 - 22.0 * zoom, bp.y - fs * 0.9, tw + 44.0 * zoom, fs * 1.6)
		Icons.rr(ci, rc.grow(2.0), Color(0, 0, 0, 0.45), rc.size.y * 0.5)
		Icons.rr(ci, rc, bc.darkened(0.45), rc.size.y * 0.5)
		ci.draw_string(font, Vector2(rc.position.x + 22.0 * zoom, rc.position.y + fs * 1.15), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, bc.lightened(0.45))
		Icons.draw(ci, str(Sk.BRANCHES[b]["icon"]), Vector2(rc.position.x + 11.0 * zoom, rc.position.y + rc.size.y * 0.5), fs * 0.42, Color.WHITE)
	# the hub
	var hr: float = 56.0 * zoom
	ci.draw_circle(origin, hr + 9.0 * zoom, Color(1.0, 0.8, 0.3, 0.18 + 0.06 * sin(_anim * 2.0)))
	ci.draw_circle(origin, hr, Color(0.13, 0.17, 0.24))
	ci.draw_arc(origin, hr, 0.0, TAU, 48, Color(1.0, 0.8, 0.3), 5.0 * zoom)
	ci.draw_arc(origin, hr - 9.0 * zoom, 0.0, TAU, 48, Color(1.0, 0.8, 0.3, 0.35), 2.0 * zoom)
	Icons.draw(ci, "garage", origin, hr * 0.55, Color.WHITE)
	# the skills
	for id in Sk.ORDER:
		_node(ci, id, lv, coins, font)
	if selected != "":
		var sp := _screen(selected)
		ci.draw_arc(sp, NODE_R * zoom + 8.0 * zoom, 0.0, TAU, 48, Color(1, 1, 1, 0.55 + 0.35 * sin(_anim * 5.0)), 3.0 * zoom)


func _edge(ci: Control, a: Vector2, b: Vector2, col: Color, child_owned: bool, parent_owned: bool) -> void:
	if child_owned:
		ci.draw_line(a, b, Color(col.r, col.g, col.b, 0.28), 9.0 * zoom, true)
		ci.draw_line(a, b, col, 4.0 * zoom, true)
	elif parent_owned:
		ci.draw_line(a, b, Color(col.r, col.g, col.b, 0.6), 3.5 * zoom, true)
	else:
		ci.draw_line(a, b, Color(0.32, 0.37, 0.46, 0.8), 3.0 * zoom, true)


func _node(ci: Control, id: String, lv: Dictionary, coins: int, font: Font) -> void:
	var n: Dictionary = Sk.NODES[id]
	var col: Color = Sk.BRANCHES[int(n["br"])]["color"]
	var p: Vector2 = _screen(id)
	var r: float = NODE_R * zoom
	if p.x < -r * 3.0 or p.x > ci.size.x + r * 3.0 or p.y < -r * 3.0 or p.y > ci.size.y + r * 3.0:
		return
	var cur: int = int(lv.get(id, 0))
	var mx: int = Sk.max_level(id)
	var open: bool = Sk.unlocked(id, lv)
	var cost: int = Sk.cost(id, cur) if cur < mx else 0
	var afford: bool = open and cur < mx and coins >= cost
	var fl: float = float(_flash.get(id, 0.0))
	if fl > 0.0:
		ci.draw_arc(p, r + (1.0 - fl) * 46.0 * zoom, 0.0, TAU, 40, Color(col.r, col.g, col.b, fl), 5.0 * zoom)
	if afford:
		ci.draw_circle(p, r + (6.0 + 3.0 * sin(_anim * 4.0)) * zoom, Color(col.r, col.g, col.b, 0.22))
	var fill := Color(0.11, 0.13, 0.18)
	if cur > 0:
		fill = col.darkened(0.55)
	elif open:
		fill = Color(0.17, 0.21, 0.29)
	ci.draw_circle(p, r, fill)
	var ring: Color = col if (cur > 0 or open) else Color(0.32, 0.37, 0.46)
	if cur >= mx:
		ring = Color(1.0, 0.82, 0.3)
	ci.draw_arc(p, r, 0.0, TAU, 44, Color(ring.r, ring.g, ring.b, 0.5), 3.0 * zoom)
	if cur > 0:
		ci.draw_arc(p, r, -PI * 0.5, -PI * 0.5 + TAU * float(cur) / float(mx), 44, ring, 5.0 * zoom)
	Icons.draw(ci, str(n["icon"]), p, r * 0.5, Color.WHITE if (cur > 0 or open) else Color(0.5, 0.55, 0.65))
	if not open:
		Icons.draw(ci, "lock", p + Vector2(r * 0.62, r * 0.62), r * 0.3, Color(0.75, 0.8, 0.9))
	elif cur >= mx:
		ci.draw_colored_polygon(Ui.star_points(p + Vector2(r * 0.7, -r * 0.7), r * 0.3), Color(1.0, 0.85, 0.3))
	if zoom < 0.55:
		return
	var fs: int = int(clampf(19.0 * zoom, 13.0, 26.0))
	var y: float = p.y + r + fs + 4.0 * zoom
	var nm: String = Tr.t("sk.%s.n" % id)
	var nw: float = font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	while fs > 10 and nw > 1.06 * SX * zoom:          # never into the neighbour
		fs -= 1
		nw = font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string(font, Vector2(p.x - nw * 0.5, y), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.95, 0.97, 1.0) if open else Color(0.55, 0.6, 0.7))
	var line := "%d/%d" % [cur, mx]
	var lw: float = font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var cw := 0.0
	var ctxt := ""
	if cur < mx and open:
		ctxt = str(cost)
		cw = font.get_string_size(ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + fs * 1.3
	var total_w: float = lw + (fs * 0.8 + cw if cw > 0.0 else 0.0)
	var x0: float = p.x - total_w * 0.5
	var y2: float = y + fs + 2.0 * zoom
	ci.draw_string(font, Vector2(x0, y2), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.75, 0.82, 0.95))
	if cw > 0.0:
		var cx: float = x0 + lw + fs * 0.8
		Icons.draw(ci, "coin", Vector2(cx + fs * 0.45, y2 - fs * 0.35), fs * 0.5, Color.WHITE)
		ci.draw_string(font, Vector2(cx + fs * 1.1, y2), ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.82, 0.3) if coins >= cost else Color(1.0, 0.5, 0.45))
