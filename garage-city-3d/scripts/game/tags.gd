extends Node2D
## Everything that hangs over the town on the screen: requests over the houses, signs, name plates, prices, progress bars, popups.
## Each thing belongs to a place in the 3D town and is drawn where the camera shows it, always upright and readable.

const D = preload("res://scripts/core/data.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const W3 = preload("res://scripts/world3d/w3.gd")
const S = preload("res://scripts/game/sprites.gd")
const TramArt = preload("res://scripts/game/tram_art.gd")
const Tram = preload("res://scripts/core/tram.gd")
const Town = preload("res://scripts/game/town_art.gd")
const Venues = preload("res://scripts/core/venues.gd")
const Save = preload("res://scripts/systems/save.gd")
const Show = preload("res://scripts/game/fit_show.gd")
const Buildings3D = preload("res://scripts/world3d/buildings3d.gd")
const CELL := D.CELL
const COLS := D.COLS
const SHARP := 2.5
const AWAY := Vector2(-9999, -9999)

var game
var sim
var town
var marks
var film := false
var anim_t := 0.0
var k := 1.0                 # size of the signs; the node is scaled by it
var _font: Font
var _view := Rect2()


func setup(g, t, m) -> void:
	game = g
	sim = g.sim
	town = t
	marks = m
	_font = Tr.font()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func refresh_font() -> void:
	_font = Tr.font()


func update(delta: float) -> void:
	anim_t += delta
	k = clampf(95.0 / maxf(town.rig.s_dist, 1.0), 0.74, 1.5)
	scale = Vector2(k, k)
	_view = Rect2(Vector2.ZERO, get_viewport_rect().size / k).grow(60.0)
	queue_redraw()


## Where a place of the town is on this sheet (far away when the camera does not see it).
func at(v: Vector3) -> Vector2:
	if town.rig.cam.is_position_behind(v):
		return AWAY
	var p: Vector2 = town.rig.cam.unproject_position(v) / k
	return p if _view.has_point(p) else AWAY


func _over(b) -> Vector3:
	return Buildings3D.middle(b) + Vector3(0, town.buildings.top_of(b), 0)


## Text on the map. The letters are made larger and drawn smaller, so they stay sharp.
func _txt(pos: Vector2, text: String, size: float, color: Color, width: float = -1.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_set_transform(pos, 0.0, Vector2(1.0, 1.0) / SHARP)
	draw_string(_font, Vector2.ZERO, text, align as HorizontalAlignment, width * SHARP if width > 0.0 else -1.0, int(size * SHARP), color)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Small sign with a coloured background, centred on `c`.
func _tag(c: Vector2, text: String, bg: Color, size: float = 15.0, icon: String = "", fg: Color = Color.WHITE) -> void:
	var tw: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size * SHARP)).x / SHARP
	var iw: float = size + 5.0 if icon != "" else 0.0
	var h: float = size + 8.0
	var r := Rect2(c.x - (tw + iw) * 0.5 - 8.0, c.y - h * 0.5, tw + iw + 16.0, h)
	S.rr(self, Rect2(r.position + Vector2(1.0, 2.0), r.size), Color(0, 0, 0, 0.35), h * 0.5)
	S.rr(self, r, Color(1, 1, 1, 0.95), h * 0.5)
	S.rr(self, r.grow(-1.4), bg, h * 0.5 - 1.4)
	var x: float = r.position.x + 8.0
	if icon != "":
		S.icon(self, icon, Vector2(x + size * 0.5, c.y), size * 0.5)
		x += iw
	_txt(Vector2(x, c.y + size * 0.36), text, size, fg, tw + 6.0)


func _bar(c: Vector2, w: float, p: float, col: Color) -> void:
	var b := Rect2(c.x - w * 0.5, c.y - 3.5, w, 7.0)
	S.rr(self, b.grow(1.2), Color(1, 1, 1, 0.9), 4.0)
	S.rr(self, b, Color(0.1, 0.12, 0.17), 3.0)
	if p > 0.02:
		S.rr(self, Rect2(b.position, Vector2(maxf(w * p, 4.0), 7.0)), col, 3.0)


func _draw() -> void:
	if film or town == null:
		return
	_cars()
	var list: Array = []                                   # from the back to the front
	for b in sim.buildings:
		if not b.removed:
			list.append([town.rig.cam.global_position.distance_squared_to(Buildings3D.middle(b)), b])
	list.sort_custom(func(x, y): return x[0] > y[0])
	for e in list:
		if e[1].kind == "house":
			_house(e[1])
		elif e[1].kind == "landmark":
			_landmark(e[1])
		elif e[1].kind == "service":
			_service(e[1])
	_junctions()
	_works()
	_patient()
	for f in game.fx:
		var p := at(W3.p(f["pos"], 1.0))
		var t: float = f["age"] / 0.7
		S.ring(self, p, 8.0 + t * 40.0, 4.0, Color(1.0, 0.6, 0.15, 1.0 - t))
		S.dot(self, p, 14.0 * (1.0 - t), Color(1.0, 0.95, 0.7, 0.8 * (1.0 - t)))
	if game.phase == "play":
		_tools()
	_popups()


# ------------------------------------------------------------------ requests
func _requests(b, c0: Vector2) -> void:
	var n: int = mini(b.pending.size(), 6)
	for q in n:
		var r = b.pending[q]
		var c := c0 + Vector2((q - (n - 1) * 0.5) * 24.5, 0)
		var tc: Color = D.TYPES[r.type]["color"]
		draw_colored_polygon(PackedVector2Array([c + Vector2(-4.5, 10), c + Vector2(4.5, 10), c + Vector2(0, 18)]), Color(1, 1, 1, 0.95))
		S.dot(self, c + Vector2(0.8, 1.6), 12.9, Color(0, 0, 0, 0.3))
		S.dot(self, c, 12.2, Color(1, 1, 1, 0.98))
		S.dot(self, c, 9.0, tc)
		S.icon(self, "t%d" % r.type, c, 5.8)
		var frac: float = clampf(r.p / r.pm, 0.0, 1.0)
		S.arc(self, c, 12.2, frac, Color(0.3, 0.85, 0.42).lerp(Color(1.0, 0.25, 0.2), 1.0 - frac))
		if r.vip:
			S.icon(self, "vip", c + Vector2(0, -20), 8.0)
			S.ring(self, c, 14.0, 1.8, Color(1.0, 0.82, 0.25))
		if r.then >= 0:
			S.dot(self, c + Vector2(10, -10), 6.6, Color(1, 1, 1, 0.98))
			S.dot(self, c + Vector2(10, -10), 5.0, D.TYPES[r.then]["color"])
		if r.em:
			S.dot(self, c + Vector2(10, -10), 5.6, Color(0.9, 0.1, 0.1))
			S.box(self, Rect2(c.x + 9.3, c.y - 13.4, 1.4, 6.8), Color.WHITE)
			S.box(self, Rect2(c.x + 6.6, c.y - 10.7, 6.8, 1.4), Color.WHITE)


func _house(b) -> void:
	if b.build_t > 0.0:
		_bar(at(_over(b)), 40.0, 1.0 - clampf(b.build_t / maxf(b.build_dur, 0.01), 0.0, 1.0), Color(0.4, 0.9, 0.5))
		return
	var linked: bool = marks.joined(b)
	var ask: bool = b.ask_t > 0.0 or b.ask_ok > sim.time
	if b.pending.is_empty() and not ask and linked:
		return
	var c := at(_over(b))
	if c == AWAY:
		return
	c.y -= 12.0
	_requests(b, c)
	if ask:
		TramArt.bubble(self, c + Vector2(0, (0.0 if b.pending.is_empty() else -30.0) + sin(anim_t * 2.4 + b.x) * 1.2), b.ask_t / b.ask_max, b.ask_t < Tram.ASK_RED, b.ask_ok > sim.time)
	if not linked:                                   # no road to this house yet
		var c2 := c + Vector2(0.0 if b.pending.is_empty() and not ask else 12.0 * maxi(b.pending.size(), 1) + 12.0, 0)
		var a := 0.65 + 0.35 * sin(anim_t * 5.0)
		S.dot(self, c2, 9.6, Color(1, 1, 1, a))
		S.dot(self, c2, 8.2, Color(0.95, 0.25, 0.2, a))
		_txt(c2 + Vector2(-6, 5.8), "!", 16, Color(1, 1, 1, a), 12.0, HORIZONTAL_ALIGNMENT_CENTER)


## A signboard over a landmark that states what it needs.
func _need(c: Vector2, txt: String, col: Color, icon: String) -> void:
	c.y += sin(anim_t * 3.0) * 1.5
	var tw: float = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var wd: float = 42.0 + tw
	var r := Rect2(c.x - wd * 0.5, c.y - 12, wd, 24)
	S.rr(self, Rect2(r.position + Vector2(1, 2), r.size), Color(0, 0, 0, 0.35), 8)
	S.rr(self, r, Color(1.0, 0.86, 0.5, 0.9), 8)
	S.rr(self, r.grow(-1.4), Color(0.11, 0.14, 0.2), 7)
	S.dot(self, Vector2(r.position.x + 13, c.y), 8.5, col)
	S.icon(self, icon, Vector2(r.position.x + 13, c.y), 5.0)
	_txt(Vector2(r.position.x + 26, c.y + 5), txt, 15, Color(1, 0.95, 0.8), tw + 4.0)


## The name of a building, in front of it.
func _name(b, nm: String) -> void:
	var foot := at(Buildings3D.middle(b) + Vector3(0, 0.3, 8.6).rotated(Vector3.UP, town.rig.s_yaw))
	if foot == AWAY:
		return
	var tw: float = _font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var r := Rect2(foot.x - tw * 0.5 - 8.0, foot.y - 10.0, tw + 16.0, 20.0)
	S.rr(self, r, Color(0.09, 0.11, 0.17, 0.85), 8)
	_txt(Vector2(r.position.x + 8.0, r.position.y + 15.0), nm, 14, Color(1, 0.93, 0.7), tw + 4.0)


## The hospital and the fire station: their name, and a sign while they have no road.
func _service(b) -> void:
	_name(b, Tr.t("sv." + b.lm))
	var e = sim.emergency()
	var called: bool = e != null and e.state == "call" and e.base == b
	if marks.joined(b) and not called:
		return
	var top := at(_over(b))
	if top != AWAY:
		_need(top - Vector2(0, 14), Tr.t("sv.road"), Color(1.0, 0.36, 0.3) if called and int(anim_t * 4.0) % 2 == 0 else Color(0.5, 0.85, 0.6), "road")


func _landmark(b) -> void:
	var top := at(_over(b))
	var rule := ""
	if b.lm == "venue":
		rule = str(Venues.def(b.vid)["rule"])
		_name(b, Venues.name_of(b.vid, Tr.is_ar()))
	if top == AWAY:
		return
	top.y -= 14.0
	if not b.unlocked and (rule == "served" or rule == "garage" or b.lm == "clinic"):
		if rule == "served":
			_need(top, Tr.t("lm.served", [maxi(0, b.need - sim.served)]), Color(0.45, 0.8, 1.0), "car")
		else:
			_need(top, Tr.t("lm.needs"), D.TYPES[b.need]["color"], "t%d" % b.need)
		S.dot(self, top + Vector2(0, 32), 14.0, Color(0.08, 0.1, 0.15, 0.8))
		S.icon(self, "lock", top + Vector2(0, 32), 8.0)
		return
	var linked: bool = marks.joined(b)
	if not linked:
		if b.lm == "depot" or rule == "avenue":
			_need(top, Tr.t("lm.avenue"), Color(1.0, 0.72, 0.2), "avenue")
		elif rule == "road":
			_need(top, Tr.t("lm.road"), Color(0.5, 0.85, 0.6), "road")
	_requests(b, top - Vector2(0, 0.0 if linked else 32.0))


# ------------------------------------------------------------------ cars
func _cars() -> void:
	var near: bool = town.rig.s_dist < 150.0
	var symbols := bool(Save.get_setting("symbols"))
	for c in sim.cars:
		if c.goal != null:
			continue
		var crashed: bool = c.crash_until >= 0.0
		var frac: float = clampf(c.p / c.pm, 0.0, 1.0)
		if not (crashed or c.vip or c.then >= 0 or c.stage2 or frac < 0.6 or symbols):
			continue
		if not town.cars.spots.has(c):
			continue
		var p := at(town.cars.spots[c])
		if p == AWAY:
			continue
		if crashed:
			if int(anim_t * 4.0) % 2 == 0:
				S.icon(self, "warn", p + Vector2(0, -12), 10.0)
			continue
		var y := -6.0
		if frac < 0.6:
			var col := Color(1.0, 0.8, 0.2).lerp(Color(1.0, 0.2, 0.15), 1.0 - frac / 0.6)
			S.rr(self, Rect2(p.x - 12, p.y + y - 2.5, 24, 5), Color(0, 0, 0, 0.65), 2)
			S.rr(self, Rect2(p.x - 11, p.y + y - 1.5, maxf(22.0 * (frac / 0.6), 2.0), 3), col, 1)
			y -= 11.0
		if not near and not c.vip:
			continue
		if symbols:
			S.dot(self, p + Vector2(0, y), 7.4, Color.WHITE)
			S.dot(self, p + Vector2(0, y), 6.2, D.TYPES[c.type]["color"])
			S.icon(self, "t%d" % c.type, p + Vector2(0, y), 4.2)
			y -= 14.0
		if c.vip:
			S.icon(self, "vip", p + Vector2(0, y), 8.0)
		if c.then >= 0:
			S.dot(self, p + Vector2(13, y), 6.4, Color.WHITE)
			S.dot(self, p + Vector2(13, y), 5.0, D.TYPES[c.then]["color"])
		elif c.stage2:
			S.dot(self, p + Vector2(13, y), 6.6, Color(1.0, 0.85, 0.3))
			_txt(p + Vector2(8.0, y + 4.2), "2", 12, Color(0.2, 0.15, 0.0), 10.0, HORIZONTAL_ALIGNMENT_CENTER)


## A crossing with so much traffic that it needs a signal, a roundabout or a bridge (sim.busy_cells).
func _junctions() -> void:
	for i in sim.busy_cells:
		var p := at(W3.cell(i, 6.5))
		if p == AWAY:
			continue
		p.y += sin(anim_t * 3.0) * 1.4
		var u := fposmod(anim_t * 0.8, 1.0)
		S.ring(self, p, 13.0 + 7.0 * u, 1.6, Color(1.0, 0.72, 0.15, 0.85 * (1.0 - u)))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 10), p + Vector2(4, 10), p + Vector2(0, 17)]), Color(1.0, 0.72, 0.15))
		S.dot(self, p, 12.0, Color(1.0, 0.72, 0.15))
		S.dot(self, p, 10.2, Color(0.13, 0.15, 0.2))
		S.icon(self, "signal", p, 7.2)


## Somebody ill at home, waiting for the ambulance, or a burning house waiting for the fire engine.
func _patient() -> void:
	var a = sim.emergency()
	if a != null and (a.state == "go" or a.state == "call") and not a.late and a.house != null:
		var c := at(_over(a.house))
		if c == AWAY:
			return
		c.y -= 18.0 if a.house.pending.is_empty() else 50.0
		var top: Vector2 = Town.patient(self, c, a.left / a.most, anim_t, a.kind == "fire")
		_txt(top + Vector2(-20, 0), str(ceili(a.left)), 17, Color.WHITE if a.left > 8.0 else Color(1.0, 0.75, 0.7), 40.0, HORIZONTAL_ALIGNMENT_CENTER)


# ------------------------------------------------------------------ building work
func _works() -> void:
	for key in town.works.spots:
		var s: Array = town.works.spots[key]
		var st: Dictionary = s[1]
		if st.has("house"):
			continue
		var c := at(s[0])
		if c == AWAY:
			continue
		if not (st["rocks"] as Array).is_empty():
			_tag(c, "", Color(0.85, 0.35, 0.12), 15.0, "erase")
			continue
		var demo: bool = bool(st.get("demo", false))
		_bar(c, 62.0, clampf(float(st["t"]) / float(st["dur"]), 0.0, 1.0), Color(1.0, 0.62, 0.25) if demo else Color(0.4, 0.9, 0.5))
		if demo:
			continue
		var extra := int(st["bays"]) - 1 + int(st["turbo"])       # what was ordered on top: extra bays and turbo levels
		var x := c.x - (extra - 1) * 9.0
		for q in [["bay", int(st["bays"]) - 1], ["turbo", int(st["turbo"])]]:
			for _n in int(q[1]):
				S.dot(self, Vector2(x, c.y - 15.0), 8.4, Color(0.12, 0.15, 0.22, 0.95))
				S.icon(self, q[0], Vector2(x, c.y - 15.0), 5.4)
				x += 18.0
	for f in game.build.fixtures:
		var p: float = Show.progress(f) if int(f["c"]) >= 4 else clampf(float(f["t"]) / float(f["dur"]), 0.0, 1.0)
		if p >= 0.0:
			_bar(at(W3.cell(int(f["y"]) * COLS + int(f["x"]), 6.0)), 40.0, p, Color(0.4, 0.9, 0.5) if int(f["c"]) < 14 else Color(1.0, 0.62, 0.25))
	for e in game.build.closing:
		var c := at(Vector3((int(e["x"]) + 1) * W3.CELL, 8.5, (int(e["y"]) + 1) * W3.CELL))
		_tag(c, Tr.t("map.closing"), Color(0.8, 0.25, 0.1), 14.0, "erase")


# ------------------------------------------------------------------ prices and hints of the tool in the hand
func _tools() -> void:
	for e in game.build.plan:
		if int(e.get("fee", 0)) > 0 and not bool(e.get("demo", false)):        # a tree or rock that has to go first
			var rock: bool = int(e["fee"]) >= game.build.ROCK_FEE
			_tag(at(W3.cell(int(e["y"]) * COLS + int(e["x"]), 0.4)), "$%d" % sim.price("clear", int(e["fee"])), Color(0.85, 0.28, 0.12) if rock else Color(0.85, 0.5, 0.08), 12.0)
	if not game.build.plan.is_empty():
		for b in marks.joins:
			var c := at(_over(b))
			S.dot(self, c, 11.0, Color.WHITE)
			S.dot(self, c, 9.4, Color(0.15, 0.7, 0.32))
			S.icon(self, "check", c, 6.4)
	var t: String = game.drag_tool if game.dragging else game.tool
	if t == "bay" or t == "turbo":
		for q in marks.upgrade_spots(t):
			var cost: int = game.build.upgrade_cost(t, q[0], q[1])
			var c := at(Vector3((q[0] + 1) * W3.CELL, 8.5, (q[1] + 1) * W3.CELL))
			if cost < 0:
				_tag(c, Tr.t("map.max"), Color(0.35, 0.38, 0.45), 15.0)
			else:
				var total: int = (D.BAY_COST if t == "bay" else D.TURBO_COST).size() + (1 if t == "bay" else 0)
				_tag(c, "%s  %d/%d" % [Tr.t("tool.free") if cost == 0 else "$%d" % cost, int(q[2]) + 1, total], Color(0.12, 0.5, 0.28) if sim.money >= cost else Color(0.72, 0.2, 0.16), 16.0, t)
	if game.pending_tool != "" and not game.dragging:
		var pt: String = game.pending_tool
		if pt.begins_with("g"):
			_garage(int(pt.substr(1)), game.pending_cell, true)
		elif pt != "bay" and pt != "turbo" and pt != "cancel":
			var c := at(W3.cell(game.pending_cell.y * COLS + game.pending_cell.x, 3.0))
			var ok: bool = game.pending_valid()
			S.dot(self, c, 16.0, Color.WHITE)
			S.dot(self, c, 14.0, Color(0.13, 0.16, 0.22))
			S.icon(self, pt, c, 10.0)
			if ok:
				_tag(c - Vector2(0, 30), Tr.t("tool.free") if game.pending_cost() == 0 else "$%d" % game.pending_cost(), Color(0.12, 0.5, 0.28) if sim.money >= game.pending_cost() else Color(0.72, 0.2, 0.16), 16.0)
		return
	if t.begins_with("g") and sim.inb(game.hover.x, game.hover.y):
		_garage(int(t.substr(1)), game.ghost_top_left(), false)
	elif game.planner.active and not game.build.plan.is_empty():       # length and price of the plan beside the pointer
		var total: int = game.build.plan_total()
		_tag(at(W3.cell(clampi(game.hover.y, 0, D.ROWS - 1) * COLS + clampi(game.hover.x, 0, COLS - 1), 0.0)) - Vector2(0, 34), "%d  ·  $%d" % [game.build.plan.size(), total], Color(0.1, 0.36, 0.7) if total <= sim.money else Color(0.75, 0.2, 0.16), 17.0)


func _garage(type: int, tl: Vector2i, held: bool) -> void:
	var c := at(Vector3((tl.x + 1) * W3.CELL, 9.0, (tl.y + 1) * W3.CELL))
	if not game.garage_fits(tl):
		_tag(c, Tr.t("map.nospace"), Color(0.75, 0.2, 0.16), 15.0)
		return
	var cost: int = game.garage_cost(type, tl)
	_tag(c, Tr.t("tool.free") if cost == 0 else "$%d" % cost, Color(0.12, 0.5, 0.28) if sim.money >= cost else Color(0.72, 0.2, 0.16), 17.0)
	if held and marks.garage_doors(tl).is_empty():
		_tag(c + Vector2(0, 28), Tr.t("map.noroad"), Color(0.62, 0.42, 0.08), 14.0, "road")


func _popups() -> void:
	for p in game.popups:
		var t: float = p["age"] / 1.3
		var col: Color = p["color"]
		col.a = 1.0 - t * t
		var c := at(W3.p(p["pos"], 4.0))
		if c == AWAY:
			continue
		var txt: String = Tr.t(p["text"])
		draw_set_transform(c + Vector2(-90, -14.0 - t * 34.0), 0.0, Vector2(1.0, 1.0) / SHARP)
		draw_string_outline(_font, Vector2.ZERO, txt, HORIZONTAL_ALIGNMENT_CENTER, 180.0 * SHARP, int(21 * SHARP), int(6 * SHARP), Color(0, 0, 0, col.a * 0.75))
		draw_string(_font, Vector2.ZERO, txt, HORIZONTAL_ALIGNMENT_CENTER, 180.0 * SHARP, int(21 * SHARP), col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
