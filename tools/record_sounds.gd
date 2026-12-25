extends SceneTree
## Writes what the game really plays, both ears, as a WAV per scene, and measures it:
##   godot --headless --path . -s tools/record_sounds.gd -- folder [scene ...]
## It runs in real time, because the sound is mixed while it plays.

var game: Node3D
var pl: Player
var fr: Friend
var sfx: Sfx
var _out := ""
var _record := AudioEffectRecord.new()
var _before := AudioEffectCapture.new()  # what the limiter is given
var _over := 0
var _peak := 0.0


func _initialize() -> void:
	Rig.use_packed = false
	_run()


func at(x: float, z: float, y := 0.0) -> Vector3:
	return Vector3(x, y, z) * Kitchen.K


func wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		await process_frame
		_measure()


func _measure() -> void:
	for v in _before.get_buffer(_before.get_frames_available()):
		var size := maxf(absf(v.x), absf(v.y))
		_peak = maxf(_peak, size)
		_over += int(size > 1.0)


## `yaw` 0 looks north.
func stand(x: float, z: float, yaw := 0.0) -> void:
	pl.put(at(x, z), yaw)


func walk(x: float, z: float, to_x: float, to_z: float) -> void:
	fr._place_at(at(x, z), 0.0)
	fr._path = PackedVector3Array([at(to_x, to_z)])


func scene(title: String, play: Callable) -> void:
	var wanted := OS.get_cmdline_user_args().slice(1)
	if not wanted.is_empty() and title not in wanted:
		return
	game.to_menu()
	game.start(Friend.Mode.CLUELESS)
	fr.enabled = false
	pl.active = false
	await wait(0.6)
	_over = 0
	_peak = 0.0
	_record.set_recording_active(true)
	await play.call()
	var wav := _record.get_recording()
	_record.set_recording_active(false)
	if wav == null:
		print(title, ": nothing recorded")
		return
	wav.save_to_wav(_out.path_join(title + ".wav"))
	var data := wav.data
	var sum := 0.0
	var top := 0.0
	for i in data.size() / 2:
		var v := data.decode_s16(i * 2) / 32768.0
		sum += v * v
		top = maxf(top, absf(v))
	print("%-22s %5.1f s  average %6.1f dB  peak %5.1f dB  before the limiter %5.1f dB, %d samples over" % [title, wav.get_length(),
		linear_to_db(sqrt(sum / (data.size() / 2.0))), linear_to_db(top), linear_to_db(_peak), _over])


## She walks by herself while her thinking is switched off.
func stroll(seconds: float, speed := 8.0) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		fr._walk(1.0 / Engine.physics_ticks_per_second, speed * Kitchen.K)
		await physics_frame
		_measure()


func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	pl = game.player
	fr = game.friend
	sfx = game.sfx
	_before.buffer_length = 1.0
	AudioServer.add_bus_effect(0, _before, AudioServer.get_bus_effect_count(0) - 1)
	AudioServer.add_bus_effect(0, _record)
	print("mix rate ", AudioServer.get_mix_rate())
	await _scenes()
	quit()


func _scenes() -> void:
	await scene("kitchen_empty", func() -> void:
		stand(0, 0)
		fr._place_at(at(27, 110), 0.0)
		await wait(8.0))
	await scene("walks_past", func() -> void:
		stand(0, 0)
		walk(-32, -10, 36, -10)
		await stroll(10.0))
	await scene("comes_through_the_door", func() -> void:
		stand(4, 4)
		walk(-44, 46, -21, 46)
		fr._path.append(at(-20.5, 18))
		await stroll(11.0, 6.0))
	await scene("kneels_and_sniffs", func() -> void:
		stand(0, 0)
		fr._place_at(at(9, -11), 0.6)
		await wait(3.0)
		fr._crouch_goal = 1.0
		await wait(5.0)
		sfx.play("sniff", fr.body.eye(), 0.0, 0.9)
		await wait(4.0))
	await scene("stomps", func() -> void:
		stand(0, 0)
		for d: float in [30.0, 15.0, 5.0, 1.5]:
			sfx.step(at(d, 2), true, false)
			sfx.play("slap", pl.head(), 2.0)
			await wait(1.4))
	await scene("tiptoe_wood", func() -> void:
		stand(-20, 60)
		for i in 9:
			sfx.step(at(-4 - i * 1.5, 45 + i * 1.2), false, true)
			if i == 5:
				sfx.play("creak", at(-12, 50), -8.0)
			await wait(1.0))
	await scene("hums_then_sees_you", func() -> void:
		stand(0, 0)
		fr._place_at(at(8, -10), 0.0)
		sfx.hum.stream = sfx.sounds.hum_a
		sfx.set_loop(sfx.hum, true, -2.0)
		sfx.carry(sfx.hum, fr.body.eye(), -2.0)
		await wait(6.3)
		sfx.set_loop(sfx.hum, false)
		fr.state = Friend.State.NOTICED
		fr.enabled = true
		fr.set_physics_process(false)
		pl.dread = 1.0
		await wait(3.0)
		fr.set_physics_process(true)
		fr.enabled = false)
	for what: String in Sfx.AROUND:
		# She walks around you humming, with your own breath and hands in between.
		await scene("inside_" + (what if what != "" else "nothing"), func() -> void:
			stand(0, 0)
			pl.wrapped_in = what
			fr._place_at(at(9, -11), 0.0)
			sfx.hum.stream = sfx.sounds.hum_a
			sfx.set_loop(sfx.hum, true, -2.0)
			sfx.carry(sfx.hum, fr.body.eye(), -2.0)
			await wait(3.0)
			sfx.set_loop(sfx.hum, false)
			for i in 4:
				sfx.step(at(12 - i * 2, -11), false, false)
				await wait(0.8)
			sfx.step(at(4, -4), true, false)
			await wait(1.5)
			for i in 3:
				sfx.play("slap", pl.head() + Vector3(0, 0, -0.4), -6.0)
				await wait(0.7)
			pl.wrapped_in = "")
	await scene("own_steps", func() -> void:
		stand(0, 0)
		for i in 6:
			sfx.play("pat", pl.global_position, -20.6)
			await wait(0.5)
		for i in 12:
			sfx.play("pat", pl.global_position, -6.0)
			await wait(0.22))
