extends RefCounted
## Procedural background music: three slow, relaxing ambient tunes synthesised in code (no audio files).
## Soft pads that swell and fade, a gentle pluck / bell melody, a slow arpeggio underneath, a deep sine bass
## and a natural ambience (rain or wind). A small reverb gives it space. No drums, so it never feels rushed.

const RATE := 12000

# bpm, chords (MIDI notes, bar by bar, repeated), melody = per bar a list of [beat, midi, beats long],
# voice: "pluck" (soft piano-like) or "bell" (glassy FM), amb: "none" / "rain" / "wind".
const TUNES := [
	{ # Still Lake
		"bpm": 54, "voice": "pluck", "amb": "wind", "amb_vol": 0.018, "arp_vol": 0.075, "mel_vol": 0.20, "pad_vol": 0.085, "bass_vol": 0.2,
		"chords": [[48, 52, 55, 59], [45, 48, 52, 55], [41, 45, 48, 52], [43, 47, 50, 52]],
		"melody": [
			[[0, 76, 2], [2, 79, 1], [3, 76, 1]], [[0.5, 81, 1.5], [2, 79, 2]],
			[[0, 76, 1.5], [1.5, 72, 1.5], [3, 74, 1]], [[0, 74, 2], [2, 71, 1], [3, 67, 1]],
			[[0, 79, 1.5], [1.5, 76, 1.5], [3, 79, 1]], [[0, 81, 2], [2, 79, 1], [3, 76, 1]],
			[[0, 72, 2], [2, 76, 1], [3, 74, 1]], [[0, 74, 2], [3, 72, 1]],
		],
	},
	{ # Soft Rain
		"bpm": 50, "voice": "bell", "amb": "rain", "amb_vol": 0.03, "arp_vol": 0.06, "mel_vol": 0.17, "pad_vol": 0.09, "bass_vol": 0.2,
		"chords": [[45, 48, 52, 55, 59], [41, 45, 48, 52], [48, 52, 55, 59], [43, 47, 50, 57]],
		"melody": [
			[[0, 81, 3], [3, 79, 1]], [[1, 76, 1.5], [2.5, 79, 1.5]],
			[[0, 76, 2], [2, 72, 2]], [[0.5, 74, 1.5], [2, 71, 1], [3, 74, 1]],
			[[0, 81, 1.5], [1.5, 84, 1.5], [3, 81, 1]], [[0, 79, 2], [2, 76, 2]],
			[[1, 79, 1], [2, 76, 1], [3, 72, 1]], [[0, 74, 2], [2, 71, 2]],
		],
	},
	{ # Evening Breeze
		"bpm": 60, "voice": "pluck", "amb": "wind", "amb_vol": 0.026, "arp_vol": 0.07, "mel_vol": 0.19, "pad_vol": 0.09, "bass_vol": 0.2,
		"chords": [[50, 54, 57, 61], [47, 50, 54, 57], [43, 47, 50, 54], [45, 49, 52, 54]],
		"melody": [
			[[0, 78, 1.5], [1.5, 81, 1.5], [3, 78, 1]], [[0, 74, 2], [2, 78, 1.5], [3.5, 76, 0.5]],
			[[0, 74, 1], [1, 71, 1.5], [2.5, 74, 1.5]], [[0, 73, 2], [2, 76, 1], [3, 73, 1]],
			[[0, 81, 2], [2, 78, 2]], [[0, 83, 1.5], [1.5, 81, 1.5], [3, 78, 1]],
			[[0, 79, 2], [2, 74, 1], [3, 71, 1]], [[0, 73, 2], [2, 69, 2]],
		],
	},
]


static func make(track: int) -> AudioStreamWAV:
	var tune: Dictionary = TUNES[clampi(track, 0, TUNES.size() - 1)]
	var beat: float = 60.0 / float(tune["bpm"])
	var bar_len: float = beat * 4.0
	var chords: Array = tune["chords"]
	var melody: Array = tune["melody"]
	var bars: int = melody.size()
	var total: int = int(bar_len * bars * RATE)
	var buf := PackedFloat32Array()
	buf.resize(total)
	var bell: bool = str(tune["voice"]) == "bell"
	# pads: render each chord once (swelling in and out) and lay it on every bar that uses it
	var pads: Array = []
	for chord in chords:
		var pb := PackedFloat32Array()
		var plen: int = int((bar_len + 2.2) * RATE)
		pb.resize(plen)
		for tone in chord:
			_pad_note(pb, int(tone), float(tune["pad_vol"]) / sqrt(float(chord.size())), bar_len + 2.2)
		pads.append(pb)
	for b in bars:
		var chord: Array = chords[b % chords.size()]
		var t0: float = b * bar_len
		var n0: int = int(t0 * RATE)
		var pb: PackedFloat32Array = pads[b % chords.size()]
		for i in pb.size():
			buf[(n0 + i) % total] += pb[i]
		# deep, slow bass: the root once per bar, the fifth on beat three, very soft
		var root: int = int(chord[0]) - 12
		_sine_note(buf, t0, beat * 3.6, root, float(tune["bass_vol"]), 0.35, 1.6)
		_sine_note(buf, t0 + beat * 2.0, beat * 2.2, root + 7, float(tune["bass_vol"]) * 0.55, 0.3, 2.0)
		# slow arpeggio: one chord tone every beat, rolling up and down
		var order := [0, 1, 2, 3, 2, 1, 3, 2]
		for k in 4:
			var tone: int = int(chord[int(order[(k + (b % 2) * 4) % order.size()]) % chord.size()]) + 12
			_pluck(buf, t0 + float(k) * beat + 0.02, tone, float(tune["arp_vol"]), 1.7, false)
		# melody
		for n in melody[b]:
			var st: float = t0 + float(n[0]) * beat
			if bell:
				_bell(buf, st, int(n[1]), float(tune["mel_vol"]), float(n[2]) * beat)
			else:
				_pluck(buf, st, int(n[1]), float(tune["mel_vol"]), 1.0, true)
	# ambience: rain or wind (seamless loops)
	var amb: String = str(tune["amb"])
	if amb == "rain":
		_rain(buf, float(tune["amb_vol"]))
	elif amb == "wind":
		_wind(buf, float(tune["amb_vol"]))
	_reverb(buf)
	# normalise (quiet and soft) and convert
	var peak := 0.0001
	for i in total:
		peak = maxf(peak, absf(buf[i]))
	var gain := 0.62 / peak
	var bytes := PackedByteArray()
	bytes.resize(total * 2)
	for i in total:
		bytes.encode_s16(i * 2, int(clampf(buf[i] * gain, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = total
	return w


static func _hz(midi: int) -> float:
	return 440.0 * pow(2.0, float(midi - 69) / 12.0)


## One pad voice: two slightly detuned sines + a quiet octave, slow swell in and a long fade out.
static func _pad_note(pb: PackedFloat32Array, midi: int, vol: float, dur: float) -> void:
	var f: float = _hz(midi)
	var n: int = pb.size()
	var f2: float = f * 1.0035
	var f3: float = f * 0.9965
	for i in n:
		var t: float = float(i) / RATE
		var env: float = minf(1.0, t / 1.5) * minf(1.0, (dur - t) / 2.0)
		env = env * env * (3.0 - 2.0 * env)
		var s: float = sin(TAU * f * t) * 0.5 + sin(TAU * f2 * t) * 0.3 + sin(TAU * f3 * t) * 0.3 + sin(TAU * f * 2.0 * t) * 0.07
		pb[i] += s * env * vol


## Soft sine (bass): gentle attack, long exponential tail.
static func _sine_note(buf: PackedFloat32Array, start: float, dur: float, midi: int, vol: float, attack: float, decay: float) -> void:
	var f: float = _hz(midi)
	var n: int = int(dur * RATE)
	var n0: int = int(start * RATE)
	var size := buf.size()
	for i in n:
		var t: float = float(i) / RATE
		var env: float = minf(1.0, t / attack) * exp(-decay * t / (dur / 3.0)) * minf(1.0, (dur - t) / 0.4)
		buf[(n0 + i) % size] += sin(TAU * f * t) * env * vol


## Felt-piano-like pluck: sine with a soft second/third harmonic that fade quicker than the fundamental.
static func _pluck(buf: PackedFloat32Array, start: float, midi: int, vol: float, length: float, mel: bool) -> void:
	var f: float = _hz(midi)
	var dec: float = 1.7 if mel else 2.6
	var dur: float = 3.2 if mel else length * 1.4
	var n: int = int(dur * RATE)
	var n0: int = int(start * RATE)
	var size := buf.size()
	for i in n:
		var t: float = float(i) / RATE
		var env: float = minf(1.0, t / 0.012) * exp(-dec * t)
		var s: float = sin(TAU * f * t) + 0.35 * sin(TAU * f * 2.0 * t) * exp(-3.0 * t) + 0.12 * sin(TAU * f * 3.0 * t) * exp(-5.0 * t)
		buf[(n0 + i) % size] += s * env * vol


## Glassy FM bell with a long ring.
static func _bell(buf: PackedFloat32Array, start: float, midi: int, vol: float, _length: float) -> void:
	var f: float = _hz(midi)
	var n: int = int(4.2 * RATE)
	var n0: int = int(start * RATE)
	var size := buf.size()
	for i in n:
		var t: float = float(i) / RATE
		var env: float = minf(1.0, t / 0.02) * exp(-1.25 * t)
		var idx: float = 1.6 * exp(-2.4 * t)
		var s: float = sin(TAU * f * t + idx * sin(TAU * f * 2.0 * t))
		buf[(n0 + i) % size] += s * env * vol


## Gentle rain: soft low-passed noise bed plus tiny random drops.
static func _rain(buf: PackedFloat32Array, vol: float) -> void:
	var size := buf.size()
	var seed_v := 12345
	var lp := 0.0
	var lp2 := 0.0
	for i in size:
		seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
		var noise: float = float(seed_v % 2000) / 1000.0 - 1.0
		lp += (noise - lp) * 0.35
		lp2 += (lp - lp2) * 0.5
		buf[i] += (lp - lp2) * vol * 1.8
	var drops: int = int(size / RATE) * 7
	for d in drops:
		seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
		var at: int = seed_v % size
		seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
		var fr: float = 1500.0 + float(seed_v % 1800)
		var amp: float = vol * (0.5 + float(seed_v % 100) / 120.0)
		for i in int(0.05 * RATE):
			var t: float = float(i) / RATE
			buf[(at + i) % size] += sin(TAU * fr * t) * exp(-t * 90.0) * amp


## Slow wind: low-passed noise with a swelling and fading level; periodic so the loop is seamless.
static func _wind(buf: PackedFloat32Array, vol: float) -> void:
	var size := buf.size()
	var seed_v := 777
	var lp := 0.0
	var lp2 := 0.0
	for i in size:
		seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
		var noise: float = float(seed_v % 2000) / 1000.0 - 1.0
		lp += (noise - lp) * 0.06
		lp2 += (lp - lp2) * 0.08
		var ph: float = float(i) / float(size)
		var swell: float = 0.55 + 0.45 * sin(TAU * 3.0 * ph + 1.0) * sin(TAU * 2.0 * ph)
		buf[i] += lp2 * vol * 9.0 * swell


## Simple room reverb: a few feedback echoes read circularly (twice around) so the loop has no seam.
static func _reverb(buf: PackedFloat32Array) -> void:
	var size := buf.size()
	var dry := buf.duplicate()
	for tap in [[0.083, 0.34], [0.127, 0.28], [0.191, 0.24], [0.293, 0.2]]:
		var d: int = int(float(tap[0]) * RATE)
		var g: float = float(tap[1])
		var out := dry.duplicate()
		for pass_i in 2:
			for i in size:
				out[i] = dry[i] + g * out[(i - d + size) % size]
		for i in size:
			buf[i] += (out[i] - dry[i]) * 0.6
