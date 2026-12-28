extends SceneTree
## Coins + skill tree: data rules, save, stage effects, plan discounts, coin payout, tree screen and the menu button.
## xvfb-run godot --path . --rendering-driver opengl3 -s tools/tests/skills_test.gd   (expect "fails: 0")
const Sk = preload("res://scripts/core/skills.gd")
const Save = preload("res://scripts/systems/save.gd")
const Sim = preload("res://scripts/core/sim.gd")
const D = preload("res://scripts/core/data.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const Game = preload("res://scripts/game/game.gd")
const Menu = preload("res://scripts/ui/menu.gd")
const View = preload("res://scripts/ui/skill_tree_view.gd")
const Levels = preload("res://scripts/core/levels.gd")
var fails := 0
var _kept := {}
var host: Control
var game
var view
var menu
var frame := 0

func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		fails += 1

func _keep_save() -> void:
	for p in [Save.PATH, Save.PATH + ".bak"]:
		if FileAccess.file_exists(p):
			_kept[p] = FileAccess.get_file_as_bytes(p)
func _restore_save() -> void:
	for p in [Save.PATH, Save.PATH + ".bak", Save.PATH + ".tmp"]:
		DirAccess.remove_absolute(p)
	for p in _kept:
		var f := FileAccess.open(p, FileAccess.WRITE)
		f.store_buffer(_kept[p])
		f.close()

func _fresh() -> void:
	Save._loaded = false
	Save.data = {"stars": {}, "best_endless": 0, "settings": {}, "coins": 0, "skills": {}}
	DirAccess.remove_absolute(Save.PATH)
	DirAccess.remove_absolute(Save.PATH + ".bak")
	Save.load_data()

func _init() -> void:
	_keep_save()
	_fresh()
	# ---- the tree's own rules
	var bad_req := 0
	var cost_bad := 0
	for id in Sk.ORDER:
		for r in Sk.NODES[id]["req"]:
			if not Sk.has(r):
				bad_req += 1
		for l in range(1, Sk.max_level(id)):
			if Sk.cost(id, l) <= Sk.cost(id, l - 1):
				cost_bad += 1
	check("every node is listed once and every requirement exists", Sk.ORDER.size() == Sk.NODES.size() and bad_req == 0)
	check("every further level costs more", cost_bad == 0)
	var tiers_ok := true
	for id in Sk.ORDER:
		for r in Sk.NODES[id]["req"]:
			if int(Sk.NODES[r]["tier"]) > int(Sk.NODES[id]["tier"]):
				tiers_ok = false
	check("deeper skills never cost less than the ones they need", tiers_ok)
	var overlap := 0
	for a in Sk.ORDER:
		for b in Sk.ORDER:
			if a < b:
				var d := Vector2(float(Sk.NODES[a]["x"]) - float(Sk.NODES[b]["x"]), float(Sk.NODES[a]["y"]) - float(Sk.NODES[b]["y"]))
				if absf(d.x) < 0.55 and absf(d.y) < 0.55:
					overlap += 1
	check("no two nodes sit on top of each other", overlap == 0)
	var tot: int = Sk.total_cost()
	print("   whole tree = %d coins, %d levels" % [tot, Sk.progress({}).y])
	check("the whole tree is big and expensive (%d coins)" % tot, tot >= 5000 and Sk.progress({}).y >= 90)
	# ---- save: coins and levels
	check("nothing at first", Save.coins() == 0 and Save.skill_levels().is_empty())
	check("no coins: refused", Save.buy_skill("t_pat") == "sk.err_coins")
	Save.add_coins(500)
	check("locked skill refused", Save.buy_skill("t_green") == "sk.err_locked" and Save.coins() == 500)
	check("buy first level", Save.buy_skill("t_pat") == "" and Save.skill_level("t_pat") == 1 and Save.coins() == 500 - Sk.cost("t_pat", 0))
	check("second level costs more", Sk.cost("t_pat", 1) > Sk.cost("t_pat", 0))
	check("the next skill is open now", Save.buy_skill("t_green") == "")
	for i in 6:
		Save.add_coins(1000)
		Save.buy_skill("t_pat")
	check("max level is a limit", Save.skill_level("t_pat") == Sk.max_level("t_pat") and Save.buy_skill("t_pat") == "sk.err_max")
	Save._loaded = false
	Save.load_data()
	check("saved and loaded again", Save.skill_level("t_pat") == 5 and Save.skill_level("t_green") == 1)
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string('{"coins": 99999999999, "skills": {"t_pat": 99, "nonsense": 3, "t_safe": -2, "e_cash": "x"}}')
	f.close()
	Save._loaded = false
	Save.load_data()
	check("hand-edited save is cleaned up", Save.coins() == 100000000 and Save.skill_level("t_pat") == 5 and not Save.skill_levels().has("nonsense") and not Save.skill_levels().has("t_safe") and not Save.skill_levels().has("e_cash"))
	_fresh()
	# ---- daily challenge: costs coins, copies the player's level
	check("new player: daily challenge is level 1", Save.daily_level() == 1)
	Save.set_stars(1, 2)
	Save.set_stars(2, 1)
	check("daily level = the stage the player is on", Save.daily_level() == 3)
	var Lvl = load("res://scripts/core/levels.gd")
	var okd := true
	for lv in [1, 2, 5, 9, 14, 20, 30]:
		var ds: Dictionary = Lvl.get_level(-1, 20261226, lv)
		var cs: Dictionary = Lvl.get_level(lv)
		var ar: Array = ds["area"]
		if ds["id"] != -1 or ds["types"] != cs["types"] or ds["tools"] != cs["tools"] or ar != cs["area"] or float(ds["patience_k"]) != float(cs["patience_k"]) or int(ds["level"]) != lv:
			okd = false
		var dsim = Sim.new()
		dsim.setup(ds.duplicate(true), 7)
		for i in 400:
			dsim.update(0.1)
		if dsim.buildings.is_empty():
			okd = false
	check("daily copies types, tools, map size and patience of the player's stage (1..30), and runs", okd)
	var easy: Dictionary = Lvl.get_level(-1, 20261226, 1)
	var hard: Dictionary = Lvl.get_level(-1, 20261226, 30)
	check("level 1 daily is small and easy, level 30 is the full map", int(easy["core"][2]) == 14 and int(hard["core"][2]) == 36 and int(hard["area"][2]) == 40 and easy["modifier"] in ["rush", "poor"] and int(easy["duration"]) < int(hard["duration"]))
	var mods_ok := true
	for d in range(60):
		var m1: String = Lvl.daily_modifier(20260000 + d, 1)
		if not (m1 in ["rush", "poor"]):
			mods_ok = false
	check("level 1 never gets storm / VIP / combo days", mods_ok)
	var dm1: int = Sk.daily_max(1, Lvl.daily_duration(1), int(Lvl.daily_targets(1)[2]), {})
	var dm30: int = Sk.daily_max(30, Lvl.daily_duration(30), int(Lvl.daily_targets(30)[2]), {})
	check("the daily prize grows with the player's level (%d at stage 1, %d at stage 30)" % [dm1, dm30], dm1 > 10 and dm30 > dm1 * 2)
	# ---- effects inside a stage
	var plain = Sim.new()
	plain.setup(D.stage_by_id(10).duplicate(true), 1)
	var skilled = Sim.new()
	skilled.skills = {"t_pat": 5, "t_safe": 5, "t_ins": 3, "e_cash": 5, "e_pay": 5, "g_speed": 5, "g_lot": 2, "g_gdisc": 4, "b_crew": 5, "b_road": 5, "b_sig": 4, "e_road": 4, "e_clear": 4, "g_bay": 4, "p_luck": 5, "p_choice": 1, "p_freq": 4, "e_int": 4, "g_grant": 2}
	skilled.setup(D.stage_by_id(10).duplicate(true), 1)
	check("patience +20%", absf(skilled.perk_patience / plain.perk_patience - 1.2) < 0.001)
	check("crashes -25%", absf(skilled.perk_crash / plain.perk_crash - 0.75) < 0.001)
	check("shields, start money, pay, speed, crews", skilled.shields == plain.shields + 3 and skilled.money == plain.money + 150 and absf(skilled.perk_pay / plain.perk_pay - 1.15) < 0.001 and absf(skilled.perk_speed / plain.perk_speed - 1.2) < 0.001 and absf(skilled.perk_crew / plain.perk_crew - 1.3) < 0.001)
	var lot_ok := true
	for i in plain.buildings.size():
		if plain.buildings[i].kind == "garage" and skilled.buildings[i].lot != plain.buildings[i].lot + 2:
			lot_ok = false
	check("bigger lots on the garages that exist", lot_ok)
	check("free starting kit (roads, signals)", skilled.free_uses("road") == 10 and skilled.free_uses("signal") == 4 and plain.free_uses("road") == 0)
	check("garage grant: a free garage of the first type", skilled.free_uses("g%d" % int(skilled.types[0])) == 2)
	check("prices drop (garage -20%, road -32%)", skilled.price("garage", 100) == 80 and skilled.price("bay", 100) == 68 and plain.price("garage", 100) == 100 and absf(skilled.price_k["road"] - 0.68) < 0.001)
	check("a price never drops below $1", skilled.price("road", 1) >= 1)
	skilled.money = 0
	var m0: int = skilled.money
	for i in 600:
		skilled.update(0.1)
		if skilled.over:
			break
	check("bank interest pays money over time", skilled.money > m0 or skilled.over)
	var lucky = Sim.new()
	lucky.skills = {"p_luck": 5}
	lucky.setup(D.stage_by_id(10).duplicate(true), 5)
	var hi_l := 0
	var hi_p := 0
	for i in 3000:
		if lucky.roll_rarity() >= 2:
			hi_l += 1
		if plain.roll_rarity() >= 2:
			hi_p += 1
	check("lucky charm deals rarer cards (%d vs %d)" % [hi_l, hi_p], hi_l > hi_p * 1.2)
	skilled.perk_choices = []
	skilled._perk_t = 0.0
	skilled.over = false
	skilled._update_perks(0.1)
	check("wide choice: 4 cards", skilled.perk_choices.size() == 4)
	# ---- plan discount (spread over the tiles, the plan adds up)
	Levels.test_full_area = true
	var gm = Game.new()
	gm.stage_id = 8
	var hostg := Control.new()
	hostg.theme = Ui.theme()
	hostg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(hostg)
	game = gm
	hostg.add_child(gm)
	host = hostg
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	frame += 1
	if frame == 5:
		game._start_play()
	if frame == 8:
		_after_start()

func _after_start() -> void:
	var s = game.sim
	s.money = 1000
	s.price_k["road"] = 0.7
	var n := 0
	var cells: Array = []
	for yy in range(s.area.position.y + 2, s.area.end.y - 2):
		for xx in range(s.area.position.x + 2, s.area.end.x - 12):
			if n == 0:
				var ok := true
				for dx in 10:
					var q: int = s.idx(xx + dx, yy)
					if s.terrain[q] != 0 or s.road[q] != 0 or s.bld[q] >= 0 or game.build.clear_fee(xx + dx, yy) > 0:
						ok = false
				if ok:
					n = 1
					for dx in 10:
						cells.append(Vector2i(xx + dx, yy))
	check("a free strip of 10 tiles", cells.size() == 10)
	for c in cells:
		game.build.plan_add(c.x, c.y, 1)
	var tot: int = game.build.plan_total()
	check("10 road tiles cost 14 instead of 20 (%d)" % tot, tot == 14)
	var mb: int = s.money
	game.build.confirm()
	check("confirm charges exactly the shown price", mb - s.money == 14)
	game.build.plan_clear()
	# ---- coins at the end of a stage
	var sa = Sim.new()
	sa.setup(D.stage_by_id(1).duplicate(true), 3)
	sa.time = 300.0
	sa.served = 85
	sa.win = true
	sa.accidents = 0
	sa.angry = 0
	var cr_win: Dictionary = Sk.coins_for(sa, D.stage_by_id(1), {})
	var sb = Sim.new()
	sb.setup(D.stage_by_id(1).duplicate(true), 3)
	sb.time = 40.0
	sb.served = 5
	sb.win = false
	sb.accidents = 2
	sb.angry = 3
	var cr_lose: Dictionary = Sk.coins_for(sb, D.stage_by_id(1), {})
	check("a good win pays (%d), a lost stage pays nothing" % cr_win["total"], int(cr_win["total"]) >= 150 and int(cr_win["total"]) <= 300 and int(cr_lose["total"]) == 0)
	sa.accidents = 1
	sa.angry = 5
	var one_star: Dictionary = Sk.coins_for(sa, D.stage_by_id(1), {})
	check("one star pays less than three (%d)" % one_star["total"], int(one_star["n"]) == 1 and int(one_star["total"]) > 0 and int(one_star["total"]) < int(cr_win["total"]))
	sa.accidents = 0
	sa.angry = 0
	var sc: Dictionary = Sk.coins_for(sa, D.stage_by_id(24), {})
	check("later stages pay more", int(sc["total"]) > int(cr_win["total"]))
	var sp: Dictionary = Sk.coins_for(sa, D.stage_by_id(1), {"e_coin": 5})
	check("sponsorship adds 25%", int(sp["total"]) > int(cr_win["total"]) and int(sp["total"]) <= int(round(float(cr_win["total"]) * 1.3)))
	# the real result screen pays once and shows it
	game.sim.time = 150.0
	game.sim.served = 20
	Save.claim_stickers()                       # (stickers pay by themselves)
	var c0: int = Save.coins()
	game.sim.win = false
	game._show_result()
	check("a lost stage pays no coins", Save.coins() == c0)
	game.sim.win = true
	game._show_result()
	check("a won stage does", Save.coins() > c0)
	# every star of a stage is paid once
	Save.data["paid_stars"] = {}
	Save.data["coins"] = 0
	var three: Dictionary = cr_win
	var two: Dictionary = cr_win.duplicate()
	two["n"] = 2
	var p1: int = Save.claim_stage(1, one_star)
	check("first win pays the whole run", p1 == int(one_star["total"]) and Save.coins() == p1)
	check("the same star again pays nothing", Save.claim_stage(1, one_star) == 0 and Save.coins() == p1)
	var p3: int = Save.claim_stage(1, three)
	check("1 -> 3 stars pays two stars only (%d, then %d)" % [p1, p3], p3 == int(round(12.0 * float(three["scale"]))) and Save.coins() == p1 + p3)
	check("a finished stage never pays again", Save.claim_stage(1, one_star) + Save.claim_stage(1, two) + Save.claim_stage(1, three) == 0)
	var q: int = Save.claim_stage(2, one_star) + Save.claim_stage(2, two) + Save.claim_stage(2, three)
	check("star by star pays the same as 1 -> 3", absi(q - p1 - p3) <= 1)
	Save.data["paid_stars"][str(game.stage_id)] = 3
	var c2: int = Save.coins()
	game._pay_coins().free()
	check("the result screen follows the rule too", Save.coins() == c2)
	Save.data = Save._sanitize({"stars": {"1": 2, "2": 3}, "coins": 40})
	check("old saves: won stars count as paid", Save.paid_stars(1) == 2 and Save.paid_stars(2) == 3)
	Save.data = Save._sanitize(JSON.parse_string(JSON.stringify(Save.data)))
	Save.set_stars(3, 3)
	check("stars from a backup code are not paid yet", Save.paid_stars(3) == 0 and Save.paid_stars(1) == 2)
	Save.data = Save._sanitize({"stars": {"1": 2}, "coins": 0})
	check("restored stars without any coins can still earn", Save.paid_stars(1) == 0)
	# ---- the tree screen
	game.queue_free()
	view = View.new()
	host.add_child(view)
	Save.add_coins(400)
	view._refresh()
	frame = 100
	process_frame.disconnect(_on_frame)
	process_frame.connect(_on_view)

func _on_view() -> void:
	frame += 1
	if frame == 105:
		var z0: float = view.zoom
		var mb := InputEventMouseButton.new()
		mb.device = 0
		mb.button_index = MOUSE_BUTTON_WHEEL_UP
		mb.pressed = true
		mb.position = Vector2(640, 300)
		view._input(mb)
		check("mouse wheel zooms in", view.zoom > z0 * 1.1)
		var o0: Vector2 = view.origin
		var press := InputEventMouseButton.new()
		press.device = 0
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = Vector2(300, 400)
		view._input(press)
		var mm := InputEventMouseMotion.new()
		mm.device = 0
		mm.position = Vector2(360, 430)
		mm.relative = Vector2(60, 30)
		view._input(mm)
		var rel := InputEventMouseButton.new()
		rel.device = 0
		rel.button_index = MOUSE_BUTTON_LEFT
		rel.pressed = false
		rel.position = Vector2(360, 430)
		view._input(rel)
		check("dragging moves the tree and does not select", view.origin != o0 and view.selected == "")
		view.fit()
		var p: Vector2 = view._screen("t_pat") + view.canvas.global_position
		for pr in [true, false]:
			var t := InputEventMouseButton.new()
			t.device = 0
			t.button_index = MOUSE_BUTTON_LEFT
			t.pressed = pr
			t.position = p
			view._input(t)
		check("tap on a skill selects it", view.selected == "t_pat" and view.p_buy.visible and not view.p_buy.disabled)
		var lv0: int = Save.skill_level("t_pat")
		var c1: int = Save.coins()
		view.p_buy.pressed.emit()
		check("upgrade button buys and the counter follows", Save.skill_level("t_pat") == lv0 + 1 and Save.coins() < c1 and view.coin_lbl.text == str(Save.coins()))
		view.selected = "p_choice"
		view._refresh_panel()
		check("locked skill shows who is needed and a disabled button", view.p_buy.disabled)
		# two fingers zoom
		var z1: float = view.zoom
		for i in 2:
			var tt := InputEventScreenTouch.new()
			tt.device = 0
			tt.index = i
			tt.pressed = true
			tt.position = Vector2(500 + i * 100, 300)
			view._input(tt)
		for i in 2:
			var dd := InputEventScreenDrag.new()
			dd.device = 0
			dd.index = i
			dd.position = Vector2(450 + i * 200, 300)
			dd.relative = Vector2(-50 if i == 0 else 50, 0)
			view._input(dd)
		check("pinch zooms in", view.zoom > z1 * 1.2)
		for i in 2:
			var tr := InputEventScreenTouch.new()
			tr.device = 0
			tr.index = i
			tr.pressed = false
			tr.position = Vector2(450 + i * 200, 300)
			view._input(tr)
		view.queue_free()
		menu = Menu.new()
		host.add_child(menu)
		frame = 200
		process_frame.disconnect(_on_view)
		process_frame.connect(_on_menu)

func _on_menu() -> void:
	frame += 1
	if frame == 205:
		menu._show_world()
	if frame == 208:
		check("world screen has the skills button", _find_button(menu, Tr.t("menu.skills")) != null)
		check("world screen shows the coin count", _find_text(menu, str(Save.coins())))
		menu._show_levels(0)
	if frame == 211:
		check("stage screen has the skills button too", _find_button(menu, Tr.t("menu.skills")) != null)
		menu._show_skills()
	if frame == 214:
		check("skills screen opens", menu.screen == "skills" and _find_button(menu, Tr.t("menu.skills")) == null)
		menu.on_back()
		check("back returns to the stages", menu.screen == "levels")
		menu._show_home()
	if frame == 215:
		var bd: Button = _find_button(menu, Tr.t("menu.daily"))
		check("daily button is open for everyone", bd != null and not bd.disabled)
		if bd != null:
			var got := [0]
			menu.play_stage.connect(func(i): got[0] = i)
			Save.data["coins"] = 0
			Save.data.erase("daily_paid")
			bd.pressed.emit()
			check("daily with no coins starts anyway", got[0] == -1)
			var gd = Game.new()
			gd.stage_id = -1
			host.add_child(gd)
			check("entering the daily costs nothing and uses the player's level", Save.coins() == 0 and gd.stage["level"] == Save.daily_level())
			gd._pay_coins().free()
			check("a daily without a star gives nothing", Save.coins() == 0)
			gd.sim.win = true
			gd.sim.served = int(gd.stage["targets"][0])
			gd._pay_coins().free()
			var first: int = Save.coins()
			check("a one-star daily pays (%d)" % first, first > 0)
			gd._pay_coins().free()
			check("the same result is paid once a day", Save.coins() == first)
			gd.sim.served = int(gd.stage["targets"][2])
			gd._pay_coins().free()
			check("a better run pays only the difference", Save.coins() == int(Sk.coins_for(gd.sim, gd.stage, {})["total"]) and Save.coins() > first)
			gd.queue_free()
	if frame == 216:
		var be: Button = _find_button(menu, Tr.t("menu.endless2"))
		check("endless button is there and can be tapped while locked", be != null and not be.disabled)
		if be != null:
			var started := [false]
			menu.play_stage.connect(func(_id): started[0] = true)
			be.pressed.emit()
			check("locked endless button shows a lock and the main screen has no 'finish all stages' line", be.get_child_count() > 0 and not _find_text(menu, Tr.t("menu.endless_locked", [30])))
			check("locked endless: no stage starts, a message appears", not started[0] and menu._quit_dlg != null and _find_text(menu, Tr.t("menu.endless_need", [Save.finished_stages(), 30])))
			menu._close_quit()
	if frame == 217:
		check("the main screen has the skills button", _find_button(menu, Tr.t("menu.skills")) != null and menu.screen == "home")
		_restore_save()
		print("fails: ", fails)
		quit(1 if fails > 0 else 0)

func _find_button(n: Node, text: String) -> Control:
	if n is Button and (n as Button).text == text:
		return n
	for ch in n.get_children():
		var r: Control = _find_button(ch, text)
		if r != null:
			return r
	return null

func _find_text(n: Node, text: String) -> bool:
	if n is Label and (n as Label).text == text:
		return true
	for ch in n.get_children():
		if _find_text(ch, text):
			return true
	return false
