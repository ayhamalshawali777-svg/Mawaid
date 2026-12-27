extends RefCounted
## Two extra goals per campaign stage. They are optional, pay coins once each, and stay visible until they are done.
## Checked against the finished simulation; `state` also tells how it stands while the stage is running.

const Sk = preload("res://scripts/core/skills.gd")

## stage -> [[kind, number], [kind, number]]
const OF := {
	1: [["crash0", 0], ["fast", 40]],
	2: [["no_signal", 0], ["calm", 0]],
	3: [["crash0", 0], ["money", 150]],
	4: [["no_round", 0], ["calm", 1]],
	5: [["crash0", 0], ["fast", 40]],
	6: [["no_signal", 0], ["calm", 1]],
	7: [["crash0", 0], ["money", 200]],
	8: [["calm", 1], ["fast", 45]],
	9: [["no_signal", 0], ["crash0", 0]],
	10: [["fines", 2], ["crash0", 0]],
	11: [["amb", 0], ["calm", 2]],
	12: [["crash0", 0], ["garages", 3]],
	13: [["no_round", 0], ["calm", 1]],
	14: [["vip", 6], ["amb", 0]],
	15: [["crash0", 0], ["fines", 3]],
	16: [["amb", 0], ["money", 250]],
	17: [["calm", 2], ["vip", 6]],
	18: [["fines", 4], ["crash0", 0]],
	19: [["tram", 10], ["crash0", 0]],
	20: [["combo", 12], ["amb", 0]],
	21: [["tram", 12], ["calm", 3]],
	22: [["no_signal", 0], ["combo", 10]],
	23: [["tram", 12], ["vip", 5]],
	24: [["amb", 0], ["crash0", 0]],
	25: [["tram", 15], ["fast", 40]],
	26: [["fines", 5], ["calm", 3]],
	27: [["combo", 10], ["tram", 15]],
	28: [["amb", 0], ["vip", 8]],
	29: [["crash0", 0], ["tram", 15]],
	30: [["tram", 18], ["amb", 0]],
}

const ICON := {"crash0": "crash", "fast": "clock", "no_signal": "signal", "no_round": "round", "calm": "angry", "money": "coin",
	"fines": "radar", "amb": "ambulance", "garages": "garage", "vip": "vip", "combo": "combo", "tram": "tram"}
const COINS := 8.0                 # before the difficulty factor of the stage


static func of(id: int) -> Array:
	return OF.get(id, [])


## Every challenge there is.
static func total() -> int:
	var n := 0
	for id in OF:
		n += (OF[id] as Array).size()
	return n


static func reward(id: int) -> int:
	return int(round(COINS * Sk.scale_of(id) / 5.0)) * 5


static func icon(ch: Array) -> String:
	return ICON[ch[0]]


## How a challenge stands: {done, failed, now, want} (now / want are -1 when there is nothing to count).
## `done` only counts once the stage is won; for a "do not" rule it means the rule still holds.
static func state(ch: Array, sim) -> Dictionary:
	var n: int = int(ch[1])
	match str(ch[0]):
		"crash0":
			return _limit(sim.accidents, 0)
		"calm":
			return _limit(sim.upset, n)
		"no_signal":
			return _limit(int(sim.tally.get("signal", 0)), 0)
		"no_round":
			return _limit(int(sim.tally.get("round", 0)), 0)
		"garages":
			return _limit(int(sim.tally.get("garage", 0)), n)
		"amb":
			return _limit(sim.amb.missed, 0)
		"fast":
			var left: float = float(sim.st["duration"]) - sim.time
			return {"done": left >= n, "failed": left < n, "now": -1, "want": n}
		"money":
			return _count(sim.money, n)
		"fines":
			return _count(sim.fines, n)
		"vip":
			return _count(sim.vip_served, n)
		"combo":
			return _count(sim.combo_served, n)
		"tram":
			return _count(sim.tram.riders, n)
	return {"done": false, "failed": false, "now": -1, "want": n}


static func _limit(have: int, most: int) -> Dictionary:
	return {"done": have <= most, "failed": have > most, "now": have if most > 0 else -1, "want": most}


static func _count(have: int, need: int) -> Dictionary:
	return {"done": have >= need, "failed": false, "now": have, "want": need}


## Bit mask of the challenges a WON stage fulfils.
static func fulfilled(id: int, sim) -> int:
	var mask := 0
	if not sim.win:
		return 0
	var list := of(id)
	for k in list.size():
		if bool(state(list[k], sim)["done"]):
			mask |= 1 << k
	return mask
