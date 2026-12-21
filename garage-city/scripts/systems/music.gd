extends RefCounted
## Procedural background music: three looping tunes synthesised in code (no audio files).

const RATE := 11025

# Each tune: tempo, chords (MIDI notes per bar), lead arpeggio pattern (chord-tone index, -1 = rest),
# waveforms (0 sine, 1 triangle, 2 soft square) and a few style flags.
const TUNES := [
	{ # Calm Drive
		"bpm": 90, "bars": 8, "steps": 8, "lead_wave": 1, "bass_wave": 0, "bass": "halves", "drums": "soft", "swing": 0.0,
		"chords": [[48, 52, 55, 59], [45, 48, 52, 55], [41, 45, 48, 52], [43, 47, 50, 53]],
		"arp": [0, 2, 1, 3, 2, 1, 3, 2], "lead_vol": 0.20, "pad_vol": 0.10,
	},
	{ # Rush Beat
		"bpm": 124, "bars": 8, "steps": 16, "lead_wave": 2, "bass_wave": 2, "bass": "eighths", "drums": "four", "swing": 0.0,
		"chords": [[45, 48, 52], [41, 45, 48], [48, 52, 55], [43, 47, 50]],
		"arp": [0, -1, 1, 2, -1, 1, 2, 1, 0, -1, 2, 1, -1, 2, 1, 0], "lead_vol": 0.15, "pad_vol": 0.06,
	},
	{ # Night Shift
		"bpm": 76, "bars": 8, "steps": 8, "lead_wave": 0, "bass_wave": 0, "bass": "walk", "drums": "brush", "swing": 0.33,
		"chords": [[50, 53, 57, 60, 64], [43, 47, 53, 57], [48, 52, 55, 59, 62], [45, 49, 55, 58]],
		"arp": [2, -1, 3, 4, -1, 2, 3, -1], "lead_vol": 0.22, "pad_vol": 0.09,
	},
]


static func make(track: int) -> AudioStreamWAV:
	var tune: Dictionary = TUNES[clampi(track, 0, TUNES.size() - 1)]
	var beat: float = 60.0 / float(tune["bpm"])
	var bar_len: float = beat * 4.0
	var bars: int = tune["bars"]
	var total: int = int(bar_len * bars * RATE)
	var buf := PackedFloat32Array()
	buf.resize(total)
	var chords: Array = tune["chords"]
	var steps: int = tune["steps"]
	var step_len: float = bar_len / float(steps)
	var arp: Array = tune["arp"]
	for b in bars:
		var chord: Array = chords[b % chords.size()]
		var t0: float = b * bar_len
		# pad
		for tone in chord:
			_note(buf, t0, bar_len, int(tone), float(tune["pad_vol"]), 0, 0.2, true)
		# bass
		var root: int = int(chord[0]) - 12
		match tune["bass"]:
			"halves":
				_note(buf, t0, beat * 1.8, root, 0.28, tune["bass_wave"], 0.01, false)
				_note(buf, t0 + beat * 2.0, beat * 1.8, root + 7, 0.22, tune["bass_wave"], 0.01, false)
			"eighths":
				for k in 8:
					_note(buf, t0 + k * beat * 0.5, beat * 0.45, root + (12 if k % 4 == 3 else 0), 0.2, tune["bass_wave"], 0.005, false)
			"walk":
				var walk := [0, 4, 7, 5]
				for k in 4:
					_note(buf, t0 + k * beat, beat * 0.9, root + int(walk[k]), 0.26, tune["bass_wave"], 0.01, false)
		# lead arpeggio
		for s in steps:
			var idx: int = int(arp[s % arp.size()])
			if idx < 0:
				continue
			var tone: int = int(chord[idx % chord.size()]) + 12 + (12 if (b % 4 == 3 and s % 2 == 1) else 0)
			var st: float = t0 + s * step_len
			if tune["swing"] > 0.0 and s % 2 == 1:
				st += step_len * float(tune["swing"])
			_note(buf, st, step_len * 1.6, tone, float(tune["lead_vol"]), tune["lead_wave"], 0.005, false)
		# drums
		match tune["drums"]:
			"four":
				for k in 4:
					_kick(buf, t0 + k * beat, 0.5)
					_hat(buf, t0 + k * beat + beat * 0.5, 0.18)
			"soft":
				_kick(buf, t0, 0.28)
				_kick(buf, t0 + beat * 2.0, 0.22)
				for k in 8:
					_hat(buf, t0 + k * beat * 0.5, 0.05)
			"brush":
				for k in 4:
					_hat(buf, t0 + k * beat + beat * 0.66, 0.07)
				_kick(buf, t0, 0.2)
	# normalise and convert
	var peak := 0.0001
	for i in total:
		peak = maxf(peak, absf(buf[i]))
	var gain := 0.85 / peak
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


static func _note(buf: PackedFloat32Array, start: float, dur: float, midi: int, vol: float, wave: int, attack: float, sustain: bool) -> void:
	var f: float = 440.0 * pow(2.0, float(midi - 69) / 12.0)
	var n: int = int(dur * RATE)
	var n0: int = int(start * RATE)
	var size := buf.size()
	for i in n:
		var t: float = float(i) / RATE
		var env: float = minf(1.0, t / attack)
		if sustain:
			env *= minf(1.0, (dur - t) / 0.25)
		else:
			env *= exp(-3.2 * t / dur)
		var ph: float = f * t
		var s: float
		if wave == 0:
			s = sin(TAU * ph)
		elif wave == 1:
			s = 2.0 * absf(2.0 * (ph - floor(ph + 0.5))) - 1.0
		else:
			s = sin(TAU * ph) + 0.33 * sin(TAU * ph * 3.0) + 0.2 * sin(TAU * ph * 5.0)
		var idx: int = (n0 + i) % size
		buf[idx] += s * env * vol


static func _kick(buf: PackedFloat32Array, start: float, vol: float) -> void:
	var n: int = int(0.16 * RATE)
	var n0: int = int(start * RATE)
	var size := buf.size()
	var ph := 0.0
	for i in n:
		var t: float = float(i) / RATE
		var f: float = 40.0 + 90.0 * exp(-t * 28.0)
		ph += f / RATE
		buf[(n0 + i) % size] += sin(TAU * ph) * exp(-t * 18.0) * vol


static func _hat(buf: PackedFloat32Array, start: float, vol: float) -> void:
	var n: int = int(0.04 * RATE)
	var n0: int = int(start * RATE)
	var size := buf.size()
	var seed_v: int = n0 * 7 + 13
	for i in n:
		seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
		var noise: float = float(seed_v % 2000) / 1000.0 - 1.0
		buf[(n0 + i) % size] += noise * exp(-float(i) / RATE * 90.0) * vol
