extends RefCounted
## Procedural city ambience (a seamless loop): distant traffic, passing cars, far-off horns, workshop clinks and
## ratchets, a faint murmur of people with a few muffled voices, and the hum of buildings.
## Everything is deliberately thin and quiet so it is only just audible under the music. Pre-rendered by
## tools/dev/render_music.gd into res://audio/city.res; Audio falls back to synthesising it if the file is missing.

const RATE := 16000
const SECONDS := 32


static func make() -> AudioStreamWAV:
	var size := RATE * SECONDS
	var buf := PackedFloat32Array()
	buf.resize(size)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20241
	_traffic_bed(buf, rng)
	_building_hum(buf)
	_murmur(buf, rng)
	for i in 11:
		_car_pass(buf, rng, rng.randf() * SECONDS, rng.randf_range(1.8, 3.4), rng.randf_range(0.5, 1.0), rng.randf() < 0.5)
	for t in [6.5, 19.0]:
		_horn(buf, float(t), rng.randf_range(380.0, 470.0))
	for i in 9:
		_clink(buf, rng, rng.randf() * SECONDS)
	for t in [4.0, 15.5, 26.0]:
		_ratchet(buf, rng, float(t))
	for t in [9.5, 22.0, 29.0]:
		_voice(buf, rng, float(t))
	# soften the top end a little so nothing is sharp, then normalise to a modest peak
	var lp := 0.0
	var peak := 0.0001
	for i in size:
		lp += (buf[i] - lp) * 0.55
		buf[i] = lp
		peak = maxf(peak, absf(lp))
	var gain := 0.5 / peak
	var bytes := PackedByteArray()
	bytes.resize(size * 2)
	for i in size:
		bytes.encode_s16(i * 2, int(clampf(buf[i] * gain, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = size
	return w


## Low rumble of far-away traffic: low-passed noise with a slow, periodic swell.
static func _traffic_bed(buf: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var size := buf.size()
	var lp := 0.0
	var lp2 := 0.0
	for i in size:
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.035
		lp2 += (lp - lp2) * 0.12
		var ph := float(i) / float(size)
		var swell := 0.7 + 0.3 * sin(TAU * 4.0 * ph) * sin(TAU * 3.0 * ph + 0.6)
		buf[i] += lp2 * 0.55 * swell


## Faint machine / ventilation hum of the buildings.
static func _building_hum(buf: PackedFloat32Array) -> void:
	var size := buf.size()
	for i in size:
		var t := float(i) / RATE
		var ph := float(i) / float(size)
		var m := 0.6 + 0.4 * sin(TAU * 2.0 * ph)
		buf[i] += (sin(TAU * 100.0 * t) * 0.6 + sin(TAU * 200.0 * t) * 0.25) * 0.02 * m


## Crowd murmur: band-limited noise whose level flutters like people talking far away.
static func _murmur(buf: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var size := buf.size()
	var a := 0.0
	var b := 0.0
	var c := 0.0
	for i in size:
		var n := rng.randf_range(-1.0, 1.0)
		a += (n - a) * 0.22          # keep below ~1.8 kHz
		b += (a - b) * 0.04          # remove everything below ~100 Hz
		var band := a - b
		c += (band - c) * 0.5
		var ph := float(i) / float(size)
		var talk := 0.5 + 0.5 * sin(TAU * 11.0 * ph) * sin(TAU * 7.0 * ph + 1.3) * sin(TAU * 5.0 * ph)
		buf[i] += c * 0.16 * (0.25 + 0.75 * maxf(0.0, talk))


## A car going by: filtered noise with a bell-shaped level plus an engine tone that glides (Doppler-like).
static func _car_pass(buf: PackedFloat32Array, rng: RandomNumberGenerator, start: float, dur: float, vol: float, rising: bool) -> void:
	var size := buf.size()
	var n := int(dur * RATE)
	var n0 := int(start * RATE)
	var lp := 0.0
	var phase := 0.0
	var f0 := rng.randf_range(62.0, 95.0)
	for i in n:
		var u := float(i) / float(n)
		var env := sin(PI * u)
		env = env * env
		lp += (rng.randf_range(-1.0, 1.0) - lp) * lerpf(0.05, 0.16, u if rising else 1.0 - u)
		var f := f0 * (1.0 + 0.35 * ((u - 0.5) if rising else (0.5 - u)))
		phase += TAU * f / RATE
		var eng := sin(phase) * 0.6 + sin(phase * 2.0) * 0.3 + sin(phase * 3.0) * 0.12
		buf[(n0 + i) % size] += (lp * 0.9 + eng * 0.5) * env * 0.16 * vol


## A distant two-note car horn, muffled.
static func _horn(buf: PackedFloat32Array, start: float, f: float) -> void:
	var size := buf.size()
	var n := int(0.32 * RATE)
	var n0 := int(start * RATE)
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t / 0.02) * minf(1.0, (0.32 - t) / 0.05)
		var s := sin(TAU * f * t) + 0.6 * sin(TAU * f * 1.26 * t) + 0.2 * sin(TAU * f * 2.0 * t)
		buf[(n0 + i) % size] += s * env * 0.022


## Workshop: a small metallic clink (tool on metal) with inharmonic partials.
static func _clink(buf: PackedFloat32Array, rng: RandomNumberGenerator, start: float) -> void:
	var size := buf.size()
	var n := int(0.28 * RATE)
	var n0 := int(start * RATE)
	var f := rng.randf_range(1500.0, 2400.0)
	var vol := rng.randf_range(0.025, 0.05)
	for i in n:
		var t := float(i) / RATE
		var env := exp(-22.0 * t)
		var s := sin(TAU * f * t) + 0.6 * sin(TAU * f * 2.76 * t) * exp(-30.0 * t) + 0.4 * sin(TAU * f * 5.4 * t) * exp(-60.0 * t)
		buf[(n0 + i) % size] += s * env * vol
	# a tiny knock before it
	for i in int(0.012 * RATE):
		buf[(n0 + i) % size] += rng.randf_range(-1.0, 1.0) * 0.02 * (1.0 - float(i) / (0.012 * RATE))


## Workshop: an air-wrench / ratchet burst, a quick run of little clicks.
static func _ratchet(buf: PackedFloat32Array, rng: RandomNumberGenerator, start: float) -> void:
	var size := buf.size()
	var clicks := 9
	for k in clicks:
		var t0 := start + float(k) * 0.045
		var n0 := int(t0 * RATE)
		for i in int(0.02 * RATE):
			var t := float(i) / RATE
			buf[(n0 + i) % size] += (sin(TAU * 900.0 * t) * 0.6 + rng.randf_range(-0.4, 0.4)) * exp(-t * 180.0) * 0.045


## A muffled far-off voice (harmonics shaped by two vowel-like formants).
static func _voice(buf: PackedFloat32Array, rng: RandomNumberGenerator, start: float) -> void:
	var size := buf.size()
	var n := int(0.45 * RATE)
	var n0 := int(start * RATE)
	var f0 := rng.randf_range(150.0, 230.0)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := sin(PI * t / 0.45)
		var f := f0 * (1.0 + 0.12 * sin(t * 9.0) - 0.15 * t)
		phase += TAU * f / RATE
		var s := 0.0
		for h in range(1, 13):
			var hz := f * float(h)
			s += sin(phase * float(h)) * (exp(-pow((hz - 650.0) / 220.0, 2.0)) + 0.6 * exp(-pow((hz - 1150.0) / 260.0, 2.0)))
		buf[(n0 + i) % size] += s * env * 0.012
