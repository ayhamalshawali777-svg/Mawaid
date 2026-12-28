extends Node3D
## Everything that is drawn flat on the ground of the town: road plans, what will be demolished, the traffic view, where a tool
## may be used, and the see-through building in the hand. The flat drawings are painted into a picture that lies on the ground.

const D = preload("res://scripts/core/data.gd")
const W3 = preload("res://scripts/world3d/w3.gd")
const Mats = preload("res://scripts/world3d/mats.gd")
const Models = preload("res://scripts/world3d/models.gd")
const S = preload("res://scripts/game/sprites.gd")
const TramArt = preload("res://scripts/game/tram_art.gd")
const Tram = preload("res://scripts/core/tram.gd")
const Town = preload("res://scripts/game/town_art.gd")
const Venues = preload("res://scripts/core/venues.gd")
const Planner = preload("res://scripts/game/planner.gd")
const CELL := D.CELL
const COLS := D.COLS
const ROWS := D.ROWS
const FINE := 1.6                 # pixels of the picture per map pixel

var game
var sim
var town
var heat_on := false
var film := false
var anim_t := 0.0
var port := SubViewport.new()
var paper := Node2D.new()
var sheet := MeshInstance3D.new()
var mat := ShaderMaterial.new()
var joins: Array = []             # buildings without a road that the current plan would connect
var _joins_key := ""
var _spots: Array = []            # free cells a station could stand on
var _spot_t := -1.0
var _spot_ver := -1
var _ver := -1
var _ghosts := {}
var _doors := {}


func setup(g, t) -> void:
	game = g
	sim = g.sim
	town = t
	var a: Rect2 = g.area_px
	port.size = Vector2i(a.size * FINE)
	port.transparent_bg = true
	port.disable_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	port.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(port)
	paper.scale = Vector2(FINE, FINE)
	paper.position = -a.position * FINE
	paper.draw.connect(_paint)
	port.add_child(paper)
	var m := PlaneMesh.new()
	m.size = a.size * W3.K
	sheet.mesh = m
	sheet.position = W3.p(a.get_center(), 0.2)
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.extra_cull_margin = 10.0
	mat.shader = load("res://shaders/marks.gdshader")
	mat.render_priority = 20
	mat.set_shader_parameter("marks", port.get_texture())
	mat.set_shader_parameter("area", Vector4(a.position.x * W3.K, a.position.y * W3.K, a.size.x * W3.K, a.size.y * W3.K))
	sheet.material_override = mat
	sheet.visible = false
	add_child(sheet)


## Is this building joined to the road network? (looked up once per network change)
func joined(b) -> bool:
	return bool(_doors.get(b, true))


func update(delta: float) -> void:
	anim_t += delta
	if sim.net_ver != _ver:
		_ver = sim.net_ver
		_doors.clear()
		for b in sim.buildings:
			if not b.removed:
				_doors[b] = not sim.doors_of(b).is_empty()
		_find_decks()
	var on: bool = not film and _wanted()
	sheet.visible = on
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if on:
		mat.set_shader_parameter("boost", 1.0 / maxf(town.env.exposure(), 0.2))
		paper.queue_redraw()
	_place_ghost()


func _find_decks() -> void:
	var a: Rect2i = sim.area
	var img := Image.create(a.size.x, a.size.y, false, Image.FORMAT_R8)
	for y in a.size.y:
		for x in a.size.x:
			var i: int = sim.idx(a.position.x + x, a.position.y + y)
			if sim.ctrl[i] == 3:
				img.set_pixel(x, y, Color.WHITE)
	mat.set_shader_parameter("decks", ImageTexture.create_from_image(img))


func _tool() -> String:
	return game.drag_tool if game.dragging else game.tool


## Is there anything to paint?
func _wanted() -> bool:
	if heat_on or not game.build.plan.is_empty() or not game.build.jobs.is_empty() or not game.build.closing.is_empty() or not game.build.fixtures.is_empty():
		return true
	if game.phase == "play" and (_tool() != "" or game.pending_tool != ""):
		return true
	for b in sim.buildings:
		if b.removed:
			continue
		if b.kind == "landmark" and (not b.unlocked or b.flash > 0.0) or b.kind == "garage" and (b.flash > 0.0 or b.used() + b.incoming >= b.cap()):
			return true
	return false


func _paint() -> void:
	var ci := paper
	if heat_on:
		Town.heat(ci, sim, anim_t)
	_buildings(ci)
	game.build.draw_marks(ci, anim_t)
	for f in game.build.fixtures:
		if int(f["c"]) < 3:
			var o := Rect2(int(f["x"]) * CELL, int(f["y"]) * CELL, CELL, CELL)
			S.fill(ci, o.grow(-1.0), Color(1.0, 0.7, 0.2, 0.9), false, 2.0)
	for e in game.build.closing:
		var r := Rect2(int(e["x"]) * CELL, int(e["y"]) * CELL, CELL * 2, CELL * 2).grow(-1.0)
		S.rr(ci, r, Color(1.0, 0.3, 0.15, 0.2 + 0.08 * sin(anim_t * 4.0)), 8)
		for q in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.end.y), r.end], [r.position, Vector2(r.position.x, r.end.y)], [Vector2(r.end.x, r.position.y), r.end]]:
			S.dashes(ci, q[0], q[1], Color(1.0, 0.45, 0.15), 3.0, 7.0)
	if game.phase == "play":
		_tools(ci)


func _buildings(ci: CanvasItem) -> void:
	for b in sim.buildings:
		if b.removed:
			continue
		var r := Rect2(b.x * CELL, b.y * CELL, b.w * CELL, b.h * CELL)
		if b.kind == "garage":
			if b.used() + b.incoming >= b.cap():
				S.fill(ci, r.grow(1.0), Color(1.0, 0.3, 0.25, 0.55 + 0.4 * sin(anim_t * 6.0)), false, 3.0)
			if b.flash > 0.0:
				S.fill(ci, r.grow(1.0), Color(1, 1, 1, b.flash * 0.8), false, 3.0)
		elif b.kind == "landmark":
			if b.flash > 0.0:
				S.ring(ci, r.get_center(), 40.0 + (1.0 - b.flash) * 40.0, 3.0, Color(1.0, 0.9, 0.4, b.flash))
			var rule: String = str(Venues.def(b.vid)["rule"]) if b.lm == "venue" else ""
			if not b.unlocked and (b.lm == "clinic" or rule == "garage"):
				_zone(ci, b)


## Where the garage that a building asks for has to stand.
func _zone(ci: CanvasItem, b) -> void:
	var zr := Rect2((b.x - sim.LM_RANGE) * CELL, (b.y - sim.LM_RANGE) * CELL, (sim.LM_RANGE * 2 + 2) * CELL, (sim.LM_RANGE * 2 + 2) * CELL).intersection(Rect2(sim.area.position * CELL, sim.area.size * CELL))
	var zc := Color(1.0, 0.85, 0.3, 0.5 + 0.3 * sin(anim_t * 4.0))
	var tcol: Color = D.TYPES[b.need]["color"]
	S.fill(ci, zr, Color(tcol.r, tcol.g, tcol.b, 0.09))
	for q in [[zr.position, Vector2(zr.end.x, zr.position.y)], [Vector2(zr.position.x, zr.end.y), zr.end], [zr.position, Vector2(zr.position.x, zr.end.y)], [Vector2(zr.end.x, zr.position.y), zr.end]]:
		S.dashes(ci, q[0], q[1], zc, 2.4, 14.0)


# ------------------------------------------------------------------ the tool in the hand
func _tools(ci: CanvasItem) -> void:
	if not game.build.plan.is_empty():
		var key := "%d/%d" % [game.build.plan_ver, sim.net_ver]
		if key != _joins_key:
			_joins_key = key
			joins = game.planner.joins()
		for b in joins:
			S.fill(ci, Rect2(b.x * CELL, b.y * CELL, b.w * CELL, b.h * CELL).grow(1.0 + sin(anim_t * 5.0)), Color(0.35, 1.0, 0.5, 0.95), false, 2.6)
	var t := _tool()
	if t == "bay" or t == "turbo":
		_upgrades(ci, t)
	elif (t == "signal" or t == "round") and game.tool == t:
		var a: float = 0.6 + 0.3 * sin(anim_t * 4.0)
		for i in sim.NCELLS:
			if sim.road[i] > 0 and sim.ctrl[i] == 0 and sim.nbr_count(i) >= 3:
				S.fill(ci, Rect2((i % COLS) * CELL, (i / COLS) * CELL, CELL, CELL).grow(-2.0), Color(0.4, 1.0, 0.6, a), false, 3.0)
	elif t == "stop" or t == "tram":
		_extra_spots(ci, t, game.pending_cell if game.pending_tool != "" else game.hover)
	if game.pending_tool != "" and not game.dragging:
		_pending(ci)
		return
	if t == "" or t == "bay" or t == "turbo" or not sim.inb(game.hover.x, game.hover.y):
		return
	if t.begins_with("g"):
		_garage_spot(ci, int(t.substr(1)), game.ghost_top_left())
		return
	var hr := Rect2(game.hover.x * CELL, game.hover.y * CELL, CELL, CELL)
	S.rr(ci, hr, Color(1, 1, 1, 0.2), 6)
	S.fill(ci, hr.grow(-1.0), Color(1, 1, 1, 0.9), false, 2.4)


func _upgrades(ci: CanvasItem, t: String) -> void:
	for q in upgrade_spots(t):
		var r := Rect2(q[0] * CELL, q[1] * CELL, CELL * 2, CELL * 2)
		var picked: bool = game.pending_tool == t and r.has_point((Vector2(game.pending_cell) + Vector2(0.5, 0.5)) * CELL)
		if picked and game.build.upgrade_cost(t, q[0], q[1]) >= 0:
			S.rr(ci, r, Color(0.3, 0.9, 0.5, 0.35), 8)
		S.fill(ci, r.grow(1.0), Color(1, 1, 1, 0.95 if picked else 0.5), false, 3.4 if picked else 2.2)


## Garages (finished or being built) an upgrade can go to: [x, y, level now].
func upgrade_spots(t: String) -> Array:
	var spots: Array = []
	for g in sim.garages:
		if not game.build.is_closing(g.x, g.y):
			spots.append([g.x, g.y, g.bays if t == "bay" else g.turbo])
	for st in game.build.sites:
		if not bool(st.get("demo", false)):
			spots.append([int(st["x"]), int(st["y"]), int(st["bays"]) if t == "bay" else int(st["turbo"])])
	return spots


func _garage_spot(ci: CanvasItem, type: int, tl: Vector2i) -> void:
	var fits: bool = game.garage_fits(tl)
	var rich: bool = sim.money >= game.garage_cost(type, tl)
	var col := Color(0.3, 0.95, 0.5) if fits and rich else (Color(1.0, 0.7, 0.2) if fits else Color(1.0, 0.3, 0.25))
	var r := Rect2(tl.x * CELL, tl.y * CELL, CELL * 2, CELL * 2)
	S.rr(ci, r, Color(col.r, col.g, col.b, 0.3 if fits else 0.45), 8)
	S.fill(ci, r.grow(1.0), Color(col.r, col.g, col.b, 0.75 + 0.25 * sin(anim_t * 5.0)), false, 3.4)
	if not fits:
		return
	for e in garage_doors(tl):
		S.dot(ci, e, 6.5, Color(1, 1, 1))
		S.dot(ci, e, 5.0, Color(0.15, 0.7, 0.32))


## Where a garage on this spot touches a road that is there or planned (map pixels).
func garage_doors(tl: Vector2i) -> Array:
	var out: Array = []
	var r := Rect2(tl.x * CELL, tl.y * CELL, CELL * 2, CELL * 2)
	for q in Planner.around(tl.x, tl.y, 2, 2):
		if not sim.inb(q.x, q.y):
			continue
		var i: int = sim.idx(q.x, q.y)
		if (sim.road[i] > 0 and sim.ctrl[i] != 3) or (game.build.plan_has(q.x, q.y) and not game.build.plan_is_demo(q.x, q.y)) or game.build.reserved.has(i):
			var qc := (Vector2(q) + Vector2(0.5, 0.5)) * CELL
			out.append(Vector2(clampf(qc.x, r.position.x, r.end.x), clampf(qc.y, r.position.y, r.end.y)))
	return out


func _pending(ci: CanvasItem) -> void:
	var t: String = game.pending_tool
	var c: Vector2i = game.pending_cell
	var pulse := 0.75 + 0.25 * sin(anim_t * 5.0)
	if t == "cancel":
		var wi: Dictionary = game.build.work_at(c.x, c.y)
		if not wi.is_empty():
			var cr := Rect2(int(wi["x"]) * CELL, int(wi["y"]) * CELL, int(wi["w"]) * CELL, int(wi["w"]) * CELL)
			S.rr(ci, cr, Color(1.0, 0.55, 0.15, 0.4), 6)
			S.fill(ci, cr.grow(-1.0), Color(1, 1, 1, 0.9 * pulse), false, 3.0)
			var cc := cr.get_center()
			var xr: float = CELL * 0.3
			S.line(ci, cc + Vector2(-xr, -xr), cc + Vector2(xr, xr), Color(1, 1, 1, 0.95), 4.0)
			S.line(ci, cc + Vector2(-xr, xr), cc + Vector2(xr, -xr), Color(1, 1, 1, 0.95), 4.0)
		return
	if t.begins_with("g"):
		_garage_spot(ci, int(t.substr(1)), c)
	elif t != "bay" and t != "turbo":              # signal, roundabout, camera, station or tram
		var good: bool = game.pending_valid() and sim.money >= game.pending_cost()
		var hr := Rect2(c.x * CELL, c.y * CELL, CELL, CELL)
		S.rr(ci, hr, Color(0.3, 0.9, 0.5, 0.5) if good else Color(1.0, 0.3, 0.3, 0.5), 6)
		S.fill(ci, hr.grow(-1.0), Color(1, 1, 1, 0.95 * pulse), false, 3.0)


## The cells a station serves.
func _coverage(ci: CanvasItem, cell: int, a: float) -> void:
	var r := int(Tram.RANGE)
	var cx: int = cell % COLS
	var cy: int = cell / COLS
	for y in range(maxi(0, cy - r), mini(ROWS, cy + r + 1)):
		var half := 0
		while Tram.covers(cell, cx + half + 1, y):
			half += 1
		var x0: int = maxi(0, cx - half)
		var x1: int = mini(COLS, cx + half + 1)
		S.fill(ci, Rect2(x0 * CELL, y * CELL, (x1 - x0) * CELL, CELL), Color(0.35, 0.78, 1.0, 0.26 * a))
		if a < 1.0:
			continue                    # (outlines only around the one that is being placed)
		for x in range(x0, x1):
			for d in 4:
				var q := Vector2i(x + sim.DX[d], y + sim.DY[d])
				if not Tram.covers(cell, q.x, q.y):
					var o := Vector2(x, y) * CELL
					var edge: Rect2 = [Rect2(o.x + CELL - 1.0, o.y, 2, CELL), Rect2(o.x - 1.0, o.y, 2, CELL), Rect2(o.x, o.y + CELL - 1.0, CELL, 2), Rect2(o.x, o.y - 1.0, CELL, 2)][d]
					S.fill(ci, edge, Color(0.75, 0.95, 1.0, 0.95 * a))


## While a station or tram is in the hand: where it can go, and what is served already.
func _extra_spots(ci: CanvasItem, t: String, at: Vector2i) -> void:
	var pulse := 0.55 + 0.25 * sin(anim_t * 4.0)
	if t == "stop":
		for i in sim.NCELLS:
			if sim.stop[i] > 0:
				_coverage(ci, i, 0.55)
		if sim.inb(at.x, at.y) and game.build.extra_problem("stop", at.x, at.y) == "":
			_coverage(ci, sim.idx(at.x, at.y), 1.0)
			for b in sim.buildings:
				if b.kind == "house" and not b.removed and Tram.covers(sim.idx(at.x, at.y), b.x, b.y):
					S.fill(ci, Rect2(b.x * CELL + 1, b.y * CELL + 1, CELL - 2, CELL - 2), Color(1, 1, 1, 0.95), false, 2.0)
		if anim_t - _spot_t > 0.3 or _spot_ver != sim.net_ver:
			_spot_t = anim_t
			_spot_ver = sim.net_ver
			_spots.clear()
			for l in sim.tram.lines:
				for c in l.cells:
					for d in 4:
						var q: int = sim.step_cell(c, d)
						if q >= 0 and not _spots.has(q) and game.build.extra_problem("stop", q % COLS, q / COLS) == "":
							_spots.append(q)
		for q in _spots:
			S.rr(ci, Rect2((q % COLS) * CELL + 5, (q / COLS) * CELL + 5, CELL - 10, CELL - 10), Color(0.4, 0.95, 0.6, pulse), 5)
	elif t == "tram":
		for l in sim.tram.lines:
			var ok: bool = game.build.extra_problem("tram", l.cells[0] % COLS, l.cells[0] / COLS) == ""
			for c in l.cells:
				S.fill(ci, Rect2((c % COLS) * CELL + 2, (c / COLS) * CELL + 2, CELL - 4, CELL - 4), Color(0.4, 0.95, 0.6, pulse * 0.6) if ok else Color(1.0, 0.4, 0.3, pulse * 0.35))


# ------------------------------------------------------------------ the see-through building in the hand
func _place_ghost() -> void:
	var name_ := ""
	var at := Transform3D()
	if game.phase == "play" and not film:
		var t: String = game.pending_tool if game.pending_tool != "" and not game.dragging else _tool()
		var tl: Vector2i = game.pending_cell if game.pending_tool != "" and not game.dragging else (game.ghost_top_left() if t.begins_with("g") else game.hover)
		if t.begins_with("g") and sim.inb(tl.x, tl.y) and game.garage_fits(tl):
			name_ = "garage_%d" % int(t.substr(1))
			at = Transform3D(Basis(Vector3.UP, W3.face(town.works.side_of(tl.x, tl.y, 2))), Vector3((tl.x + 1) * W3.CELL, 0.05, (tl.y + 1) * W3.CELL))
	for k in _ghosts:
		_ghosts[k].visible = k == name_
	if name_ == "":
		return
	if not _ghosts.has(name_):
		var g := Models.node(name_)
		g.transparency = 0.42
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(g)
		_ghosts[name_] = g
	_ghosts[name_].transform = at
