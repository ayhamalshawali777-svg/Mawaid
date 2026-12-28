extends Node2D
## All bridges, drawn over the live water (redrawn only when the network changes).
## With `only_over` set, just the decks that another road passes under: that copy sits above the cars on the lower road.

const D = preload("res://scripts/core/data.gd")
const BridgeArt = preload("res://scripts/game/bridge_art.gd")

var sim
var only_over := false
var _ver := -1


func setup(s, over: bool) -> void:
	sim = s
	only_over = over


func _process(_d: float) -> void:
	if sim.net_ver != _ver:
		_ver = sim.net_ver
		queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	var list: Array = []
	for i in sim.NCELLS:
		if sim.road[i] > 0 and sim.ctrl[i] == 3:
			var ax: int = sim.bridge_axis(i)
			if not only_over or BridgeArt.crosses(sim, i, ax):
				list.append([i, ax])
	if not only_over:
		for e in list:
			BridgeArt.under(self, sim, e[0], e[1])
	for e in list:
		var ow: int = int(sim.oneway[e[0]]) - 1
		BridgeArt.deck(self, sim, e[0], e[1], ow)
	for e in list:
		var ow2: int = int(sim.oneway[e[0]]) - 1
		if ow2 >= 0:
			BridgeArt.arrow(self, sim.center(e[0]), ow2)
