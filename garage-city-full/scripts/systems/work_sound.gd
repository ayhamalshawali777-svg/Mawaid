extends RefCounted
## Procedural worksite and traffic sounds, played one at a time when something happens in the city (a hammer on a
## construction site, a demolition, a breaker on a rock, a chainsaw on a tree, a truck engine, a reversing beeper,
## a car horn in a jam). They share the "City sounds" switch and slider with the ambience loop: see Audio.work().
## Every sound is a short mono clip, generated once and cached; all are rounded off (low-passed) so none is harsh.

const RATE := 22050
static var _cache := {}


static func get_sound(name: String) -> AudioStreamWAV:
	if _cache.has(name):
		return _cache[name]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + name.hash() % 1000
	var buf: PackedFloat32Array
	match name:
		"hammer":
			buf = _hammer(rng)
		"saw":
			buf = _saw(rng)
		"drill":
			buf = _drill(rng)
		"pile":
			buf = _pile(rng)
		"demolish":
			buf = _demolish(rng)
		"breaker":
			buf = _breaker(rng, 0.9, 18.0)
		"rock":
			buf = _rock(rng)
		"tree":
			buf = _tree(rng)
		"truck":
			buf = _truck(rng)
		"beep":
			buf = _beep()
		"horn0":
			buf = _horn(rng, 392.0)
		"horn1":
			buf = _horn(rng, 440.0)
		"horn2":
			buf = _horn(rng, 349.0)
		_:
			buf = PackedFloat32Array([0.0])
	var w := _to_wav(buf)
	_cache[name] = w
	return w


## Names of every sound (the tests walk through these).
static func names() -> Array:
	return ["hammer", "saw", "drill", "pile", "demolish", "breaker", "rock", "tree", "truck", "beep", "horn0", "horn1", "horn2"]


static func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


static func _to_wav(buf: PackedFloat32Array) -> AudioStreamWAV:
	var lp := 0.0
	var peak := 0.0001
	for i in buf.size():
		lp += (buf[i] - lp) * 0.6          # round off the top end
		buf[i] = lp
		peak = maxf(peak, absf(lp))
	var gain := 0.6 / peak
	var n := buf.size()
	var fade := mini(n / 2, int(0.01 * RATE))
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var e := 1.0
		if i < fade:
			e = float(i) / float(fade)
		elif i > n - fade:
			e = float(n - i) / float(fade)
		bytes.encode_s16(i * 2, int(clampf(buf[i] * gain * e, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w


## One knock of a hammer on wood / steel at time t0: a tick, a short wooden body tone and a faint metallic ring.
static func _knock(b: PackedFloat32Array, rng: RandomNumberGenerator, t0: float, f: float, vol: float) -> void:
	var n0 := int(t0 * RATE)
	for i in int(0.22 * RATE):
		if n0 + i >= b.size():
			return
		var t := float(i) / RATE
		var s := sin(TAU * f * t) * exp(-t * 38.0) + 0.5 * sin(TAU * f * 2.1 * t) * exp(-t * 60.0)
		s += 0.25 * sin(TAU * 2300.0 * t) * exp(-t * 70.0)
		if t < 0.004:
			s += rng.randf_range(-1.0, 1.0) * 1.3
		b[n0 + i] += s * vol


static func _hammer(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _buf(1.4)
	var t := 0.05
	for k in 5:
		_knock(b, rng, t, rng.randf_range(330.0, 520.0), rng.randf_range(0.7, 1.0))
		t += rng.randf_range(0.17, 0.3) if k < 3 else rng.randf_range(0.14, 0.2)
	return b


## A hand saw: a rasping stroke back and forth.
static func _saw(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _buf(0.9)
	var lp := 0.0
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var stroke := absf(sin(PI * t * 3.4))          # push and pull
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.35
		ph += TAU * (180.0 + 25.0 * stroke) / RATE
		var saw: float = fposmod(ph / TAU, 1.0) * 2.0 - 1.0
		b[i] = (lp * 0.8 + saw * 0.35) * stroke * minf(1.0, t * 12.0) * minf(1.0, (0.9 - t) * 10.0)
	return b


## A cordless drill / wrench: a whirr that rises then falls with a ratchet buzz.
static func _drill(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _buf(0.7)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var u: float = t / 0.7
		var f: float = 260.0 + 520.0 * sin(PI * minf(1.0, u * 1.15))
		ph += TAU * f / RATE
		var env: float = sin(PI * u)
		var buzz: float = 0.6 + 0.4 * sin(TAU * 38.0 * t)
		b[i] = (sin(ph) + 0.5 * sin(ph * 2.0) + 0.3 * sin(ph * 3.0) + rng.randf_range(-0.25, 0.25)) * env * buzz * 0.5
	return b


static func _thud(b: PackedFloat32Array, rng: RandomNumberGenerator, t0: float, f: float, vol: float, noise_lp: float) -> void:
	var n0 := int(t0 * RATE)
	var lp := 0.0
	var ph := 0.0
	for i in int(0.45 * RATE):
		if n0 + i >= b.size():
			return
		var t := float(i) / RATE
		ph += TAU * (f * (1.0 - 0.45 * minf(1.0, t / 0.25))) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * noise_lp
		b[n0 + i] += (sin(ph) * exp(-t * 9.0) + lp * exp(-t * 14.0) * 0.8) * vol


## Pile driving: two heavy dull blows.
static func _pile(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _buf(1.0)
	_thud(b, rng, 0.02, 85.0, 1.0, 0.08)
	_thud(b, rng, 0.5, 80.0, 0.9, 0.08)
	return b


## Demolition: a deep boom, then bricks and concrete tumbling and settling.
static func _demolish(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _buf(1.8)
	_thud(b, rng, 0.0, 62.0, 1.3, 0.12)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.2
		if t > 0.05:
			b[i] += lp * exp(-(t - 0.05) * 1.9) * 0.5 * (0.6 + 0.4 * sin(TAU * 9.0 * t))     # rumble of falling material
	for k in 22:      # individual chunks hitting the ground
		var tk: float = 0.12 + rng.randf() * rng.randf() * 1.4
		var n0 := int(tk * RATE)
		var f: float = rng.randf_range(300.0, 1400.0)
		for i in int(0.05 * RATE):
			if n0 + i < b.size():
				var t2 := float(i) / RATE
				b[n0 + i] += (sin(TAU * f * t2) * 0.5 + rng.randf_range(-0.5, 0.5)) * exp(-t2 * 90.0) * 0.5 * exp(-tk * 1.1)
	return b


## A hydraulic breaker / jackhammer: a rapid run of hammer blows.
static func _breaker(rng: RandomNumberGenerator, seconds: float, rate_hz: float) -> PackedFloat32Array:
	var b := _buf(seconds)
	var t := 0.0
	while t < seconds - 0.1:
		var n0 := int(t * RATE)
		for i in int(0.05 * RATE):
			if n0 + i < b.size():
				var u := float(i) / RATE
				b[n0 + i] += (sin(TAU * 140.0 * u) * 0.8 + rng.randf_range(-0.6, 0.6)) * exp(-u * 70.0) * 0.8 + sin(TAU * 1900.0 * u) * exp(-u * 110.0) * 0.2
		t += (1.0 / rate_hz) * rng.randf_range(0.9, 1.1)
	return b


## Breaking a rock: breaker blows, then a sharp crack and falling stones.
static func _rock(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _breaker(rng, 1.5, 14.0)
	var n0 := int(1.1 * RATE)
	for i in int(0.12 * RATE):
		if n0 + i < b.size():
			var t := float(i) / RATE
			b[n0 + i] += rng.randf_range(-1.0, 1.0) * exp(-t * 35.0) * 1.1 + sin(TAU * 700.0 * t) * exp(-t * 40.0) * 0.4
	for k in 9:
		var tk: float = 1.15 + rng.randf() * 0.32
		var m0 := int(tk * RATE)
		var f: float = rng.randf_range(500.0, 1800.0)
		for i in int(0.04 * RATE):
			if m0 + i < b.size():
				var u := float(i) / RATE
				b[m0 + i] += sin(TAU * f * u) * exp(-u * 100.0) * 0.4
	return b


## Felling a tree: chainsaw whine, then a crack and leafy crash.
static func _tree(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _buf(1.5)
	var ph := 0.0
	for i in int(0.75 * RATE):
		var t := float(i) / RATE
		ph += TAU * (230.0 + 30.0 * sin(TAU * 11.0 * t) + 60.0 * t) / RATE
		var saw: float = fposmod(ph / TAU, 1.0) * 2.0 - 1.0
		b[i] += (saw * 0.45 + rng.randf_range(-0.3, 0.3)) * minf(1.0, t * 14.0) * (1.0 - 0.3 * t)
	var c0 := int(0.8 * RATE)
	for i in int(0.1 * RATE):                                        # the trunk cracks
		var t2 := float(i) / RATE
		b[c0 + i] += (rng.randf_range(-1.0, 1.0) * 0.9 + sin(TAU * 260.0 * t2) * 0.5) * exp(-t2 * 40.0)
	var lp := 0.0
	for i in range(int(0.95 * RATE), b.size()):                      # branches and leaves hit the ground
		var t3 := float(i) / RATE - 0.95
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.3
		b[i] += lp * exp(-t3 * 5.0) * 0.8
	_thud(b, rng, 0.98, 95.0, 0.8, 0.1)
	return b


## Truck / excavator engine: a slow diesel "chug" with a low rumble, fading in and out so repeats blend.
static func _truck(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _buf(1.5)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var pulse: float = pow(maxf(0.0, sin(TAU * 11.0 * t)), 3.0)        # cylinders firing
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.05
		var tone := sin(TAU * 44.0 * t) * 0.5 + sin(TAU * 88.0 * t) * 0.3 + sin(TAU * 132.0 * t) * 0.15
		var env: float = minf(1.0, t / 0.2) * minf(1.0, (1.5 - t) / 0.2)
		b[i] = (tone * (0.5 + 0.5 * pulse) + lp * 1.2) * env
	return b


## Reversing beeper: beep-beep.
static func _beep() -> PackedFloat32Array:
	var b := _buf(0.9)
	for k in 2:
		var n0 := int((0.05 + float(k) * 0.42) * RATE)
		for i in int(0.2 * RATE):
			if n0 + i < b.size():
				var t := float(i) / RATE
				b[n0 + i] = (sin(TAU * 1000.0 * t) + 0.3 * sin(TAU * 3000.0 * t)) * minf(1.0, t / 0.008) * minf(1.0, (0.2 - t) / 0.01)
	return b


## Car horn: a short blip then a longer note (two reeds a third apart).
static func _horn(rng: RandomNumberGenerator, f: float) -> PackedFloat32Array:
	var b := _buf(0.75)
	for note in [[0.02, 0.17], [0.28, 0.4]]:
		var n0 := int(float(note[0]) * RATE)
		var len := float(note[1])
		for i in int(len * RATE):
			if n0 + i < b.size():
				var t := float(i) / RATE
				var s := sin(TAU * f * t) + 0.8 * sin(TAU * f * 1.26 * t) + 0.35 * sin(TAU * f * 2.0 * t) + 0.2 * sin(TAU * f * 3.0 * t)
				b[n0 + i] += s * minf(1.0, t / 0.012) * minf(1.0, (len - t) / 0.03) * (1.0 + 0.05 * rng.randf_range(-1.0, 1.0))
	return b
