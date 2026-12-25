class_name Sfx
extends Node3D
## Every sound is synthesised at start-up, so the project ships no audio files.

const RATE := 22050
const VOICES := 10

static var _made := {}

var sounds := {}
var _pool: Array[AudioStreamPlayer3D] = []
var _next := 0
var _filter := AudioEffectLowPassFilter.new()
var heart := AudioStreamPlayer.new()
var breath := AudioStreamPlayer.new()
var hum := AudioStreamPlayer3D.new()
var motor := AudioStreamPlayer3D.new()  # the vacuum cleaner
var fan := AudioStreamPlayer3D.new()  # on the bedroom floor
var tune := AudioStreamPlayer3D.new()  # her records, and the music of a film
var room := AudioStreamPlayer.new()  # fridge and clock; you notice it when it stops


func _ready() -> void:
	if _made.is_empty():
		_made = _make()
	sounds = _made
	AudioServer.add_bus_effect(0, _filter)
	_filter.cutoff_hz = 20500.0
	for i in VOICES:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 11.2 * Kitchen.K
		p.max_distance = 158.0 * Kitchen.K
		add_child(p)
		_pool.append(p)
	heart.stream = sounds.heart
	breath.stream = sounds.breath
	hum.stream = sounds.hum
	room.stream = sounds.room
	motor.stream = sounds.motor
	motor.unit_size = 16.0 * Kitchen.K
	fan.stream = sounds.fan
	fan.unit_size = 7.0 * Kitchen.K
	tune.stream = sounds.tune
	tune.unit_size = 12.0 * Kitchen.K
	hum.unit_size = 14.0 * Kitchen.K
	hum.volume_db = -8.0
	for p: Node in [heart, breath, hum, room, motor, fan, tune]:
		add_child(p)


## Only once: this takes a while, and the world is built again when a setting changes.
func _make() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	return {
		"thud": _synth(0.8, func(t: float) -> float:
			return sin(TAU * (48.0 - 22.0 * t) * t) * exp(-6.0 * t) + rng.randf_range(-0.35, 0.35) * exp(-25.0 * t)),
		"crack": _synth(0.45, func(t: float) -> float:
			var snap := exp(-60.0 * t) + 0.8 * exp(-70.0 * absf(t - 0.09)) + 0.6 * exp(-50.0 * absf(t - 0.2))
			return rng.randf_range(-1.0, 1.0) * snap + sin(TAU * 90.0 * t) * exp(-12.0 * t) * 0.5),
		"slap": _synth(0.25, func(t: float) -> float: return rng.randf_range(-1.0, 1.0) * exp(-22.0 * t)),
		"rustle": _synth(0.45, func(t: float) -> float:
			return rng.randf_range(-0.45, 0.45) * pow(sin(PI * t / 0.45), 2.0) * (0.6 + 0.4 * sin(TAU * 9.0 * t))),
		"pop": _synth(0.15, func(t: float) -> float: return sin(TAU * (500.0 + 1500.0 * t) * t) * exp(-20.0 * t) * 0.6),
		"sneeze": _synth(0.9, func(t: float) -> float:
			return rng.randf_range(-1.0, 1.0) * exp(-5.0 * t) + sin(TAU * (320.0 - 180.0 * t) * t) * exp(-9.0 * t) * 0.6),
		"burp": _synth(1.1, func(t: float) -> float:
			return sin(TAU * 70.0 * t) * signf(sin(TAU * 31.0 * t)) * sin(PI * t / 1.1) * 0.7 + rng.randf_range(-0.12, 0.12)),
		"buzz": _synth(1.2, func(t: float) -> float: return signf(sin(TAU * 150.0 * t)) * 0.4 * float(fmod(t, 0.4) < 0.28)),
		"bell": _synth(0.9, func(t: float) -> float:
			return (sin(TAU * 2350.0 * t) + 0.6 * sin(TAU * 3710.0 * t) + 0.3 * sin(TAU * 5200.0 * t)) * exp(-7.0 * t) * 0.35),
		"zap": _synth(0.7, func(t: float) -> float:
			return signf(sin(TAU * 100.0 * t)) * rng.randf_range(0.0, 0.7) * exp(-3.0 * t) * float(fmod(t * 7.0, 1.0) < 0.6)),
		"snore": _synth(3.9, func(t: float) -> float:
			var inward := 0.55 * sin(PI * clampf(t / 1.7, 0.0, 1.0)) * (0.55 + 0.45 * sin(TAU * 24.0 * t))
			var outward := 0.3 * sin(PI * clampf((t - 2.0) / 1.8, 0.0, 1.0))
			return rng.randf_range(-0.5, 0.5) * (inward + outward) + inward * 0.5 * sin(TAU * 62.0 * t)),
		"fan": _synth(1.0, func(t: float) -> float:
			return rng.randf_range(-0.16, 0.16) * (0.8 + 0.2 * sin(TAU * 13.0 * t)) + 0.12 * sin(TAU * 90.0 * t), true),
		"heart": _synth(0.9, func(t: float) -> float:
			return sin(TAU * 52.0 * t) * (exp(-160.0 * pow(t - 0.08, 2.0) * 4.0) + 0.7 * exp(-160.0 * pow(t - 0.32, 2.0) * 4.0)), true),
		"breath": _synth(2.4, func(t: float) -> float:
			return rng.randf_range(-0.5, 0.5) * pow(absf(sin(PI * t / 1.2)), 2.0) * (1.0 if t < 1.2 else 0.6), true),
		"hum": _synth(4.0, _hum, true),
		"tune": _synth(4.0, _tune, true),
		"motor": _synth(1.0, func(t: float) -> float:
			return rng.randf_range(-0.35, 0.35) + 0.3 * sin(TAU * 120.0 * t) + 0.15 * sin(TAU * 240.0 * t) + 0.1 * sin(TAU * 1130.0 * t), true),
		"room": _synth(2.0, func(t: float) -> float:
			var tick := exp(-90.0 * fmod(t, 1.0)) * sin(TAU * (2100.0 if t < 1.0 else 1700.0) * t) * 0.35
			return sin(TAU * 50.0 * t) * 0.22 + sin(TAU * 100.0 * t) * 0.12 + tick, true),
	}


func _exit_tree() -> void:
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) == _filter:
			AudioServer.remove_bus_effect(0, i)
			break


func play(sound: String, pos: Vector3, volume := 0.0, pitch := 1.0) -> void:
	var p := _pool[_next]
	_next = (_next + 1) % VOICES
	p.stream = sounds[sound]
	p.global_position = pos
	p.volume_db = volume
	p.pitch_scale = pitch
	p.play()


## 0 is clear, 1 is as if a foot were over your ears.
func muffle(amount: float) -> void:
	_filter.cutoff_hz = lerpf(20500.0, 260.0, sqrt(clampf(amount, 0.0, 1.0)))


func set_loop(player: Node, on: bool, volume := 0.0, pitch := 1.0) -> void:
	if on != player.playing:
		if on:
			player.play()
		else:
			player.stop()
	player.volume_db = volume
	player.pitch_scale = pitch


func _hum(t: float) -> float:
	const NOTES := [392.0, 440.0, 494.0, 392.0, 330.0, 392.0, 294.0, 330.0]
	var i := int(t * 2.0) % NOTES.size()
	var local := fmod(t, 0.5)
	var env := minf(local * 12.0, 1.0) * minf((0.5 - local) * 12.0, 1.0)
	return (sin(TAU * NOTES[i] * t) + 0.3 * sin(TAU * NOTES[i] * 2.0 * t)) * env * 0.35


## Four bars of a slow waltz with a crackle.
func _tune(t: float) -> float:
	const BASS := [110.0, 146.8, 164.8, 110.0]
	const LEAD := [440.0, 523.3, 659.3, 587.3, 523.3, 440.0, 493.9, 415.3, 329.6, 440.0, 523.3, 440.0]
	var beat := t * 3.0
	var into := fmod(beat, 1.0)
	var env := minf(into * 20.0, 1.0) * (1.0 - into)
	var low: float = BASS[int(t) % 4]
	var high: float = LEAD[int(beat) % 12]
	var pluck := sin(TAU * low * (1.0 if int(beat) % 3 == 0 else 3.0) * t) * env * 0.35
	return pluck + sin(TAU * high * t + 0.5 * sin(TAU * high * 2.0 * t)) * env * 0.22 + (0.12 if hash(int(t * 900.0)) % 97 == 0 else 0.0)


func _synth(length: float, f: Callable, loop := false) -> AudioStreamWAV:
	var n := int(length * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(f.call(float(i) / RATE), -1.0, 1.0) * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = n
	return s
