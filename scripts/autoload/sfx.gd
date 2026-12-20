extends Node
## Procedural sound effects autoload ("Sfx").
##
## Synthesizes every sound effect at startup into 16-bit mono AudioStreamWAV
## resources at 22050 Hz. No audio files are used.
##
## Public API:
##   Sfx.play(&"laser", 0.0, 0.05)
##   Sfx.muted = true

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 12
const PEAK: float = 0.85

var muted: bool = false

var _streams: Dictionary[StringName, AudioStreamWAV] = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _warned_unknown: Dictionary[StringName, bool] = {}


func _ready() -> void:
	_build_streams()
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.name = "Voice%d" % i
		add_child(player)
		_players.append(player)


func play(sound_name: StringName, volume_db: float = 0.0, pitch_jitter: float = 0.05) -> void:
	if muted:
		return
	if not _streams.has(sound_name):
		if not _warned_unknown.has(sound_name):
			_warned_unknown[sound_name] = true
			push_warning("Sfx.play: unknown sound '%s'" % String(sound_name))
		return
	if _players.is_empty():
		return
	var player: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = _streams[sound_name] as AudioStream
	player.volume_db = volume_db
	var jitter: float = maxf(0.0, pitch_jitter)
	player.pitch_scale = maxf(0.05, 1.0 + randf_range(-jitter, jitter))
	player.play()


# --- Synthesis -----------------------------------------------------------------

func _build_streams() -> void:
	_streams[&"laser"] = _finalize(_synth_laser(0.08), 0.002, 0.012)
	_streams[&"whoosh"] = _finalize(_synth_whoosh(0.5), 0.03, 0.08)
	_streams[&"lock"] = _finalize(_synth_lock(0.12), 0.001, 0.02)
	_streams[&"boom"] = _finalize(_synth_boom(1.0), 0.003, 0.2)
	_streams[&"alarm"] = _finalize(_synth_alarm(1.2), 0.003, 0.03)
	_streams[&"gameover"] = _finalize(_synth_gameover(1.5), 0.004, 0.06)
	_streams[&"win"] = _finalize(_synth_win(1.2), 0.004, 0.06)
	_streams[&"hit"] = _finalize(_synth_hit(0.15), 0.002, 0.03)
	_streams[&"kill"] = _finalize(_synth_kill(0.06), 0.002, 0.012)
	_streams[&"place"] = _finalize(_synth_place(0.15), 0.002, 0.015)
	_streams[&"emp"] = _finalize(_synth_emp(0.4), 0.002, 0.05)
	_streams[&"wave"] = _finalize(_synth_wave(0.6), 0.02, 0.06)
	_streams[&"click"] = _finalize(_synth_click(0.03), 0.0005, 0.008)


func _make_buffer(duration: float) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(int(roundf(duration * float(SAMPLE_RATE))))
	return buf


## Applies a smooth attack/release envelope, normalizes to `peak`, clamps, and
## packs the samples into a 16-bit little-endian mono AudioStreamWAV.
func _finalize(buf: PackedFloat32Array, attack_s: float, release_s: float, peak: float = PEAK) -> AudioStreamWAV:
	var n: int = buf.size()
	var half: int = maxi(1, n >> 1)
	var attack_n: int = clampi(int(roundf(attack_s * float(SAMPLE_RATE))), 1, half)
	var release_n: int = clampi(int(roundf(release_s * float(SAMPLE_RATE))), 1, half)
	for i in n:
		var env: float = 1.0
		if i < attack_n:
			env = float(i) / float(attack_n)
		elif i >= n - release_n:
			env = float(n - 1 - i) / float(release_n)
		if env < 1.0:
			env = env * env * (3.0 - 2.0 * env)
			buf[i] *= env
	var max_abs: float = 0.0
	for i in n:
		var a: float = absf(buf[i])
		if a > max_abs:
			max_abs = a
	var gain: float = (peak / max_abs) if max_abs > 0.0001 else 1.0
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var v: float = clampf(buf[i] * gain, -1.0, 1.0)
		var s: int = clampi(int(roundf(v * 32767.0)), -32768, 32767)
		bytes.encode_s16(i * 2, s)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	stream.data = bytes
	return stream


## Short bright beep for the firewall burn tick.
func _synth_laser(duration: float) -> PackedFloat32Array:
	var buf: PackedFloat32Array = _make_buffer(duration)
	var n: int = buf.size()
	var phase: float = 0.0
	for i in n:
		var u: float = float(i) / float(n)
		var t: float = float(i) / float(SAMPLE_RATE)
		var freq: float = lerpf(1900.0, 880.0, sqrt(u))
		phase += TAU * freq / float(SAMPLE_RATE)
		var wave: float = sin(phase) + 0.35 * sin(phase * 2.0) + 0.18 * sin(phase * 3.0)
		buf[i] = wave * exp(-t * 14.0)
	return buf


## Slow-pulse filtered-noise sweep down for the rate limiter.
func _synth_whoosh(duration: float) -> PackedFloat32Array:
	var buf: PackedFloat32Array = _make_buffer(duration)
	var n: int = buf.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x57484F4F
	var lp: float = 0.0
	var lp2: float = 0.0
	for i in n:
		var u: float = float(i) / float(n)
		var t: float = float(i) / float(SAMPLE_RATE)
		var sweep: float = u * u * (3.0 - 2.0 * u)
		var cutoff: float = lerpf(4200.0, 220.0, sweep)
		var a: float = 1.0 - exp(-TAU * cutoff / float(SAMPLE_RATE))
		var noise: float = rng.randf_range(-1.0, 1.0)
		lp += a * (noise - lp)
		lp2 += a * (lp - lp2)
		var base_env: float = pow(sin(PI * u), 0.7)
		var pulse: float = 0.55 + 0.45 * sin(TAU * 5.0 * t - PI * 0.5)
		buf[i] = (lp * 0.6 + lp2 * 0.7) * base_env * pulse
	return buf


## Two-part mechanical click/clack for the sandbox trap.
func _synth_lock(duration: float) -> PackedFloat32Array:
	var buf: PackedFloat32Array = _make_buffer(duration)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x4C4F434B
	var lp_click: float = 0.0
	var lp_clack: float = 0.0
	var phase: float = 0.0
	for i in buf.size():
		var t: float = float(i) / float(SAMPLE_RATE)
		var sample: float = 0.0
		# Bright noise transient at the start.
		if t < 0.03:
			var noise: float = rng.randf_range(-1.0, 1.0)
			lp_click += 0.35 * (noise - lp_click)
			sample += (noise - lp_click) * exp(-t * 260.0) * 0.9
		# Lower resonant clack slightly later.
		var t2: float = t - 0.045
		if t2 >= 0.0 and t2 < 0.08:
			var noise2: float = rng.randf_range(-1.0, 1.0)
			var a: float = 1.0 - exp(-TAU * 1400.0 / float(SAMPLE_RATE))
			lp_clack += a * (noise2 - lp_clack)
			var clack_env: float = exp(-t2 * 65.0)
			var freq: float = lerpf(210.0, 120.0, clampf(t2 / 0.08, 0.0, 1.0))
			phase += TAU * freq / float(SAMPLE_RATE)
			sample += (sin(phase) * 0.8 + lp_clack * 0.9) * clack_env
		buf[i] = sample
	return buf


## Big low explosion (noise + falling sine) for the approver nuke.
func _synth_boom(duration: float) -> PackedFloat32Array:
	var buf: PackedFloat32Array = _make_buffer(duration)
	var n: int = buf.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x424F4F4D
	var lp: float = 0.0
	var lp2: float = 0.0
	var phase: float = 0.0
	var phase_sub: float = 0.0
	for i in n:
		var t: float = float(i) / float(SAMPLE_RATE)
		var u: float = float(i) / float(n)
		var cutoff: float = lerpf(1400.0, 90.0, pow(u, 0.45))
		var a: float = 1.0 - exp(-TAU * cutoff / float(SAMPLE_RATE))
		var noise: float = rng.randf_range(-1.0, 1.0)
		lp += a * (noise - lp)
		lp2 += a * (lp - lp2)
		var f1: float = lerpf(120.0, 30.0, pow(u, 0.6))
		phase += TAU * f1 / float(SAMPLE_RATE)
		phase_sub += TAU * (f1 * 0.5) / float(SAMPLE_RATE)
		var tone: float = (sin(phase) + 0.55 * sin(phase_sub)) * exp(-t * 3.4)
		var rumble: float = (lp * 1.2 + lp2 * 1.6) * exp(-t * 4.2)
		var punch: float = lp * 0.5 * exp(-t * 18.0)
		buf[i] = tone + rumble + punch
	return buf


## Low two-tone alarm for prompt injection events.
func _synth_alarm(duration: float) -> PackedFloat32Array:
	var buf: PackedFloat32Array = _make_buffer(duration)
	var seg_len: float = 0.3
	var hi: float = 311.13
	var lo: float = 233.08
	for i in buf.size():
		var t: float = float(i) / float(SAMPLE_RATE)
		var seg_index: int = int(t / seg_len)
		var t_local: float = t - float(seg_index) * seg_len
		var freq: float = hi if (seg_index % 2) == 0 else lo
		var phase: float = TAU * freq * t_local
		var wave: float = sin(phase) + 0.42 * sin(phase * 3.0) + 0.22 * sin(phase * 5.0) + 0.1 * sin(phase * 7.0)
		var seg_env: float = 1.0
		if t_local < 0.012:
			seg_env = t_local / 0.012
		elif t_local > seg_len - 0.03:
			seg_env = maxf(0.0, (seg_len - t_local) / 0.03)
		buf[i] = tanh(wave * 1.2) * seg_env
	return buf


## Descending sad sting for game over.
func _synth_gameover(duration: float) -> PackedFloat32Array:
	var buf: PackedFloat32Array = _make_buffer(duration)
	var n: int = buf.size()
	var notes: Array[float] = [440.0, 349.23, 293.66, 220.0]
	var starts: Array[float] = [0.0, 0.28, 0.56, 0.84]
	var lens: Array[float] = [0.36, 0.36, 0.36, 0.66]
	for i in n:
		var t: float = float(i) / float(SAMPLE_RATE)
		var sample: float = 0.0
		for k in notes.size():
			var tl: float = t - starts[k]
			if tl < 0.0 or tl >= lens[k]:
				continue
			var phase: float = TAU * notes[k] * tl
			var wave: float = sin(phase) + 0.28 * sin(phase * 2.0) + 0.12 * sin(phase * 3.0)
			var decay_rate: float = 2.2 if k < notes.size() - 1 else 1.6
			var env: float = minf(1.0, tl / 0.015) * exp(-tl * decay_rate)
			var remain: float = lens[k] - tl
			if remain < 0.04:
				env *= remain / 0.04
			sample += wave * env
		buf[i] = sample
	return buf


## Ascending arpeggio for the win screen.
func _synth_win(duration: float) -> PackedFloat32Array:
	var buf: PackedFloat32Array = _make_buffer(duration)
	var n: int = buf.size()
	var notes: Array[float] = [523.25, 659.25, 783.99, 1046.5]
	var starts: Array[float] = [0.0, 0.17, 0.34, 0.51]
	var lens: Array[float] = [0.24, 0.24, 0.24, 0.69]
	for i in n:
		var t: float = float(i) / float(SAMPLE_RATE)
		var sample: float = 0.0
		for k in notes.size():
			var tl: float = t - starts[k]
			if tl < 0.0 or tl >= lens[k]:
				continue
			var phase: float = TAU * notes[k] * tl
			var wave: float = sin(phase) + 0.3 * sin(phase * 2.0) + 0.15 * sin(phase * 3.0)
			var decay_rate: float = 5.0 if k < notes.size() - 1 else 2.4
			var env: float = minf(1.0, tl / 0.008) * exp(-tl * decay_rate)
			var remain: float = lens[k] - tl
			if remain < 0.04:
				env *= remain / 0.04
			sample += wave * env
		buf[i] = sample
	return buf


## Short noisy thud when the base takes damage.
func _synth_hit(duration: float) -> PackedFloat32Array:
	var buf: PackedFloat32Array = _make_buffer(duration)
	var n: int = buf.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x484954
	var lp: float = 0.0
	var phase: float = 0.0
	for i in n:
		var t: float = float(i) / float(SAMPLE_RATE)
		var u: float = float(i) / float(n)
		var noise: float = rng.randf_range(-1.0, 1.0)
		var a: float = 1.0 - exp(-TAU * 900.0 / float(SAMPLE_RATE))
		lp += a * (noise - lp)
		var freq: float = lerpf(150.0, 55.0, sqrt(u))
		phase += TAU * freq / float(SAMPLE_RATE)
		var thud: float = sin(phase) * exp(-t * 28.0)
		var grit: float = lp * exp(-t * 45.0) * 1.4
		buf[i] = thud + grit
	return buf


## Tiny pop/blip on enemy death.
func _synth_kill(duration: float) -> PackedFloat32Array:
	var buf: PackedFloat32Array = _make_buffer(duration)
	var n: int = buf.size()
	var phase: float = 0.0
	for i in n:
		var t: float = float(i) / float(SAMPLE_RATE)
		var u: float = float(i) / float(n)
		var freq: float = lerpf(620.0, 1560.0, sqrt(u))
		phase += TAU * freq / float(SAMPLE_RATE)
		buf[i] = (sin(phase) + 0.25 * sin(phase * 2.0)) * exp(-t * 38.0)
	return buf


## Pleasant two-note confirm blip when a tower is placed.
func _synth_place(duration: float) -> PackedFloat32Array:
	var buf: PackedFloat32Array = _make_buffer(duration)
	var n: int = buf.size()
	var notes: Array[float] = [783.99, 1046.5]
	var starts: Array[float] = [0.0, 0.055]
	var lens: Array[float] = [0.1, 0.095]
	for i in n:
		var t: float = float(i) / float(SAMPLE_RATE)
		var sample: float = 0.0
		for k in notes.size():
			var tl: float = t - starts[k]
			if tl < 0.0 or tl >= lens[k]:
				continue
			var phase: float = TAU * notes[k] * tl
			var wave: float = sin(phase) + 0.2 * sin(phase * 2.0) + 0.08 * sin(phase * 3.0)
			var decay_rate: float = 18.0 if k == 0 else 11.0
			var env: float = minf(1.0, tl / 0.006) * exp(-tl * decay_rate)
			var remain: float = lens[k] - tl
			if remain < 0.006:
				env *= remain / 0.006
			sample += wave * env
		buf[i] = sample
	return buf


## Crackly electric zap for the vampire EMP.
func _synth_emp(duration: float) -> PackedFloat32Array:
	var buf: PackedFloat32Array = _make_buffer(duration)
	var n: int = buf.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x454D50
	var lp: float = 0.0
	var phase: float = 0.0
	var crackle: float = 0.0
	for i in n:
		var t: float = float(i) / float(SAMPLE_RATE)
		var u: float = float(i) / float(n)
		# Sample-and-hold crackle gate, retriggered every 14 samples.
		if i % 14 == 0:
			crackle = rng.randf_range(-1.0, 1.0) if rng.randf() < 0.55 else 0.0
		var noise: float = rng.randf_range(-1.0, 1.0)
		lp += 0.45 * (noise - lp)
		var hi_noise: float = noise - lp
		var freq: float = lerpf(920.0, 130.0, pow(u, 0.7))
		phase += TAU * freq / float(SAMPLE_RATE)
		var buzz: float = tanh(sin(phase) * 3.5) * 0.55
		var flutter: float = 0.65 + 0.35 * sin(TAU * 34.0 * t)
		var env: float = minf(1.0, t / 0.004) * (0.35 + 0.65 * exp(-t * 3.0))
		buf[i] = (buzz * flutter + hi_noise * crackle * 0.9 + hi_noise * 0.25) * env
	return buf


## Rising sweep at wave start.
func _synth_wave(duration: float) -> PackedFloat32Array:
	var buf: PackedFloat32Array = _make_buffer(duration)
	var n: int = buf.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x57415645
	var phase: float = 0.0
	var phase_hi: float = 0.0
	var lp: float = 0.0
	for i in n:
		var t: float = float(i) / float(SAMPLE_RATE)
		var u: float = float(i) / float(n)
		var sweep: float = u * u * (3.0 - 2.0 * u)
		var freq: float = 180.0 * pow(4.0, sweep) * (1.0 + 0.006 * sin(TAU * 7.0 * t))
		phase += TAU * freq / float(SAMPLE_RATE)
		phase_hi += TAU * (freq * 1.5) / float(SAMPLE_RATE)
		var noise: float = rng.randf_range(-1.0, 1.0)
		lp += 0.3 * (noise - lp)
		var tone: float = sin(phase) + 0.35 * sin(phase * 2.0) + 0.3 * sin(phase_hi)
		var env: float = pow(sin(PI * u), 0.55)
		buf[i] = (tone * 0.8 + lp * 0.35 * u) * env
	return buf


## Short UI click.
func _synth_click(duration: float) -> PackedFloat32Array:
	var buf: PackedFloat32Array = _make_buffer(duration)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x434C4943
	var phase: float = 0.0
	for i in buf.size():
		var t: float = float(i) / float(SAMPLE_RATE)
		var noise: float = rng.randf_range(-1.0, 1.0)
		var freq: float = lerpf(1800.0, 900.0, clampf(t / duration, 0.0, 1.0))
		phase += TAU * freq / float(SAMPLE_RATE)
		buf[i] = (sin(phase) * 0.7 + noise * 0.35) * exp(-t * 190.0)
	return buf
