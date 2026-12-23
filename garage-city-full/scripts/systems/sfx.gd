extends RefCounted
## Procedurally generated sound effects (no audio files needed).

static var _cache := {}


static func get_sound(sfx_name: String) -> AudioStreamWAV:
	if _cache.has(sfx_name):
		return _cache[sfx_name]
	var w: AudioStreamWAV
	match sfx_name:
		"place":
			w = _tone([520.0, 780.0], 0.09, 0.35, 0.0, 5.0)
		"enter":
			w = _tone([300.0], 0.07, 0.25, 0.0, 4.0)
		"ding":
			w = _tone([880.0, 1320.0], 0.28, 0.35, 0.0, 6.0)
		"crash":
			w = _tone([90.0, 60.0], 0.5, 0.8, 0.85, 4.0)
		"angry":
			w = _tone([160.0, 170.0], 0.22, 0.4, 0.15, 5.0)
		"cash":
			w = _cash()
		"click":
			w = _tone([700.0], 0.04, 0.3, 0.0, 6.0)
		"win":
			w = _tone([523.0, 659.0, 784.0], 0.7, 0.4, 0.0, 3.0)
		"lose":
			w = _tone([196.0, 185.0], 0.8, 0.45, 0.0, 3.0)
		_:
			w = _tone([440.0], 0.05, 0.2, 0.0, 5.0)
	_cache[sfx_name] = w
	return w


static func _tone(freqs: Array, dur: float, vol: float, noise: float, decay: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * dur)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	for i in n:
		var t := float(i) / rate
		var env := exp(-decay * t / dur)
		var v := 0.0
		for f in freqs:
			v += sin(TAU * float(f) * t)
		v /= float(freqs.size())
		if noise > 0.0:
			v = lerpf(v, rng.randf() * 2.0 - 1.0, noise)
		bytes.encode_s16(i * 2, int(clampf(v * env * vol, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	return w


## Soft "ka-ching" of a till: a tiny mechanical click, then two glassy bell partials ringing briefly. Kept quiet
## because it plays for every car served.
static func _cash() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.42
	var n := int(rate * dur)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i in n:
		var t := float(i) / rate
		var v := 0.0
		if t < 0.02:
			v += (rng.randf() * 2.0 - 1.0) * exp(-t * 220.0) * 0.5          # drawer click
		if t >= 0.045:
			var u := t - 0.045                                               # first bell: "ka"
			v += (sin(TAU * 2349.0 * u) + 0.45 * sin(TAU * 2349.0 * 2.76 * u) * exp(-30.0 * u)) * exp(-16.0 * u) * 0.5
		if t >= 0.11:
			var u2 := t - 0.11                                               # second bell: "ching"
			v += (sin(TAU * 3136.0 * u2) + 0.4 * sin(TAU * 3136.0 * 2.76 * u2) * exp(-30.0 * u2)) * exp(-9.0 * u2) * 0.6
		bytes.encode_s16(i * 2, int(clampf(v * 0.11, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	return w
