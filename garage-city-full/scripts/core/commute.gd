extends RefCounted
## Rush hour. In the morning people drive from their houses to work, in the evening back home: a wave of private cars that need
## no service but fill the roads. The player is warned a little before.

const MORNING := [7.4, 9.8]        # hours of the day (a stage runs from 6 to 22 o'clock)
const EVENING := [16.4, 19.0]
const WARN := 0.8                  # hours before
const MAX_CARS := 12
const GIVE_UP := 25.0              # stuck this long, the driver turns back

var phase := ""                    # "" | morning | evening
var warned := ""
var on_road := 0
var trips := 0
var _gap := 0.0
var _rng := RandomNumberGenerator.new()


func setup(seed_val: int) -> void:
	_rng.seed = seed_val * 13 + 57


static func phase_at(h: float, before: float = 0.0) -> String:
	if h >= MORNING[0] - before and h < MORNING[1]:
		return "morning"
	if h >= EVENING[0] - before and h < EVENING[1]:
		return "evening"
	return ""


## Seconds until the running wave is over.
func ends_in(sim) -> float:
	var last: float = MORNING[1] if phase == "morning" else EVENING[1]
	return maxf(0.0, (last - sim.hour()) * (float(sim.st["duration"]) if float(sim.st["duration"]) > 0.0 else 320.0) / 16.0)


func update(sim, dt: float) -> void:
	var level: float = float(sim.st.get("commute", 0.0))
	if level <= 0.0:
		return
	var h: float = sim.hour()
	var soon := phase_at(h, WARN)
	if soon != warned:
		warned = soon
		if soon != "" and phase_at(h) == "":
			sim.toast.emit("toast.rush_" + soon)
			sim.sfx.emit("rush")
	phase = phase_at(h)
	if phase == "":
		return
	_gap -= dt
	if _gap > 0.0:
		return
	var homes: Array = []
	var jobs: Array = []
	for b in sim.buildings:
		if b.removed or b.build_t > 0.0 or b.closing or sim.doors_of(b).is_empty():
			continue
		if b.kind == "house":
			homes.append(b)
		elif b.kind == "garage" or b.unlocked:
			jobs.append(b)
	if homes.is_empty() or jobs.is_empty():
		_gap = 2.0
		return
	_gap = 18.0 / (level * float(homes.size() + 3)) * _rng.randf_range(0.7, 1.3)
	if on_road >= mini(MAX_CARS, 2 + homes.size() / 2):
		return
	var from = homes[_rng.randi() % homes.size()]
	var to = jobs[_rng.randi() % jobs.size()]
	if phase == "evening":
		var q = from
		from = to
		to = q
	if sim.launch_commuter(from, to, _rng.randi() % 5):
		on_road += 1
		trips += 1
