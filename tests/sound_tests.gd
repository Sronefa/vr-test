extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/sound_tests.gd
## Where sounds seem to come from, and what goes quiet when. Nobody listens here:
## tools/record_sounds.gd writes what the game really plays, to hear or to measure.

var _failed := 0
var _count := 0
var game: Node3D
var pl: Player
var fr: Friend
var sfx: Sfx


func _initialize() -> void:
	Rig.use_packed = false
	_run()


func check(ok: bool, what: String) -> void:
	_count += 1
	if not ok:
		_failed += 1
	print(("ok    " if ok else "FAIL  ") + what)


func wait(seconds: float) -> void:
	for i in int(seconds * 72):
		await physics_frame


func at(x: float, z: float, y := 0.5) -> Vector3:
	return Vector3(x, y, z) * Kitchen.K


## What the pool played last.
func last() -> AudioStreamPlayer3D:
	return sfx._pool[(sfx._next + Sfx.VOICES - 1) % Sfx.VOICES]


func shut_all() -> void:
	for r: int in sfx._doors:
		sfx._doors[r][0].angle = 0.0


func _run() -> void:
	# Its own, or a test that runs beside it changes the size of everything.
	load("res://scripts/game.gd").SETTINGS = "user://test_sound_settings_%s.cfg" % "".join(OS.get_cmdline_user_args())
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await wait(0.2)
	pl = game.player
	fr = game.friend
	sfx = game.sfx
	_files()
	_places()
	_carrying()
	await _quiet()
	await _wrapped()
	await _voices()
	await _under_her_foot()
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func _files() -> void:
	var used := RegEx.create_from_string("(?:sfx|_sfx|player\\.sfx)\\.play\\(\"(\\w+)\"")
	var missing := []
	for file in ResourceLoader.list_directory("res://scripts"):
		if file.ends_with(".gd"):
			for m in used.search_all(FileAccess.get_file_as_string("res://scripts/" + file)):
				if not sfx.sounds.has(m.get_string(1)) and not Sfx.ONLY_RECORDED.has(m.get_string(1)):
					missing.append(m.get_string(1))
	check(missing.is_empty(), "every sound the code asks for exists %s" % [missing])
	check(Sfx.LOOPS.all(func(s: String) -> bool: return not sfx.sounds.has(s) and Sfx.ONLY_RECORDED.has(s) or sfx.sounds[s].loop_mode == AudioStreamWAV.LOOP_FORWARD), "every loop exists and loops")
	check(sfx.sounds.step_wood is AudioStreamRandomizer and sfx.sounds.step_wood.streams_count == 3, "a step has three takes")
	var stand_ins := Sfx.ONLY_RECORDED.values().filter(func(s: String) -> bool: return s != "" and not sfx.sounds.has(s))
	check(stand_ins.is_empty(), "without the recordings there is something else to hear %s" % [stand_ins])
	if DirAccess.dir_exists_absolute("res://recorded"):
		var gone := Sfx.ONLY_RECORDED.keys().filter(func(s: String) -> bool: return not sfx.sounds.has(s))
		check(gone.is_empty(), "every recording is there %s" % [gone])
		check(sfx.sounds.step_wood.get_stream(0).resource_path.begins_with(Sfx.RECORDED), "and takes the place of the old one")


## Her voice and yours. Without the recordings she stays silent, and you sound as you did before.
func _voices() -> void:
	game.start(Friend.Mode.HUNTER)
	pl.put(at(0, 0, 0.0), 0.0)
	fr.set_physics_process(false)
	fr.state = Friend.State.ROUTINE
	await wait(0.3)
	fr.hush()
	pl.voice.hush()
	Talk.fixed = true
	if not Voice.any():
		fr.say("Finally home. My feet are killing me.")
		check(not fr.voice.talking() and not pl.voice.cry("ouch"), "without the recordings nobody speaks")
		Talk.fixed = false
		return
	check(Voice.key("Hi, 2!") == 193493768, "a line has the same key here as in the tool (%d)" % Voice.key("Hi, 2!"))
	Talk.read()
	var known := {Voice.file_of("It has a tiny driver! Out you come."): true}
	for m: Dictionary in Talk.moments.values():
		for l: Dictionary in m.lines:
			known[Voice.file_of(l.text)] = true
	var left := Voice._files.keys().filter(func(f: String) -> bool: return f.begins_with("line_") and not known.has(f))
	check(left.size() <= 11, "nearly every line that was recorded can come up (%d can't)" % left.size())
	fr.say("Finally home. My feet are killing me.")
	var takes := Voice.stream_of(Voice.file_of("Finally home. My feet are killing me.")).get_length()
	check(fr.voice.talking() and fr.voice.said.begins_with("line_"), "she says a line out loud")
	check(fr._bubble_time >= takes, "and you can read it for as long")
	check(fr.voice.global_position.distance_to(fr.body.eye()) < 3.0 * Kitchen.K, "it comes out of her mouth")
	fr.hush()
	check(not fr.voice.talking(), "and she can be cut short")
	await wait(3.5)
	fr.say("This is a line nobody has recorded.")
	check(fr.voice.said.begins_with("her_"), "for any other line she murmurs (%s)" % fr.voice.said)
	Talk.fixed = false
	pl.health.damage(BodyHealth.Part.STOMACH, 8.0, "a test")
	check(pl.voice.last == "ouch" and pl.voice.talking(), "a knock hurts")
	pl.health.damage(BodyHealth.Part.L_LEG, 40.0, "a test")
	await wait(0.4)
	check(pl.voice.last == "broken", "a bone that breaks makes you scream (%s)" % pl.voice.last)
	pl.voice.cry("bite")
	check(pl.voice.last == "broken", "and nothing smaller gets in between")
	for part: String in OwnVoice.RANK.keys() + OwnVoice.AGAIN.keys():
		if Voice.takes("you_" + part) == 0:
			check(false, "there is a recording for %s" % part)
	pl.health.damage(BodyHealth.Part.HEAD, 999.0, "a test")
	check(not pl.voice.talking(), "the dead are silent")


## Her foot comes down on you and you hear it, however the scene moves it.
func _under_her_foot() -> void:
	fr.set_physics_process(true)
	game.rehearse("crush", "flat")
	var heard := {}
	var from := sfx._next
	for i in 72 * 16:
		await physics_frame
		while from != sfx._next:
			for sound: String in ["stomp", "sole_press", "foot_peel", "weight", "crush"]:
				if sfx.sounds.has(sound) and sfx._pool[from].stream == sfx.sounds[sound]:
					heard[sound] = true
			from = (from + 1) % Sfx.VOICES
	check(heard.has("stomp") and heard.has("crush"), "her foot is heard as it comes down on you %s" % [heard.keys()])
	check(not DirAccess.dir_exists_absolute("res://recorded") or heard.size() == 5, "and as it lifts, presses and leans")
	game.to_menu()


func _places() -> void:
	check(Sfx.place_of(at(0, 0)) == Sfx.KITCHEN and Sfx.place_of(at(60, 0)) == Sfx.BATH and Sfx.place_of(at(-20, 60)) == Sfx.BEDROOM
		and Sfx.place_of(at(27, 70)) == Sfx.HALL and Sfx.place_of(at(70, 60)) == Sfx.LIVING and Sfx.place_of(at(27, 100)) == Sfx.OUTSIDE,
		"every place is known, also the bathroom and the stairs")
	check(Sfx._doors_between(Sfx.BATH, Sfx.LIVING) == ([Sfx.BATH, Sfx.HALL, Sfx.LIVING] as Array[int]), "bathroom to living room leads through three doors")
	check(Sfx._doors_between(Sfx.LIVING, Sfx.OUTSIDE) == ([Sfx.LIVING, Sfx.OUTSIDE] as Array[int]), "living room to stairs leads through two")


func _carrying() -> void:
	shut_all()
	sfx.listen(at(0, 0))
	var here := at(20, -10)
	check(sfx.way(here).pos == here and sfx.way(here).walls == 0, "in the same room nothing changes")
	var bed := at(-30, 70)
	check(sfx.way(bed).walls == 1 and sfx.way(bed).pos == bed, "a closed door dulls it, and it comes straight through the wall")
	check(sfx.way(at(70, 60)).walls == 2, "two closed doors dull it more")
	sfx._doors[Sfx.BEDROOM][0].angle = 1.0
	var open := sfx.way(bed)
	var door := sfx._middle(Sfx.BEDROOM)
	var to_door := Vector2(door.x, door.z).normalized()
	var heard := Vector2(open.pos.x, open.pos.z).normalized()
	check(open.walls == 0 and heard.dot(to_door) > 0.99, "through an open door it comes from the doorway")
	check(open.pos.length() > bed.length(), "and as far as the way around")
	# No jump as you walk through the doorway.
	var worst := 0.0
	var before := Vector3.INF
	for i in 200:
		sfx.listen(at(-20.5, 21.0 + i * 0.1))
		var p: Vector3 = sfx.way(bed).pos - sfx._ears
		if before != Vector3.INF:
			worst = maxf(worst, before.normalized().angle_to(p.normalized()))
		before = p
	check(worst < 0.2, "it does not jump when you walk through the doorway (%.2f radians at most)" % worst)
	shut_all()
	sfx.listen(at(-20.5, 28))
	check(sfx.way(bed).gain > 0.0, "with your ear to a door you hear more")
	check(sfx.way(at(-20.5, 32)).walls == 0, "the door itself is never behind itself")
	sfx.listen(at(0, 0))
	sfx.play("pop", at(0.5, 0), -18.0)
	check(is_equal_approx(last().max_db, -18.0), "a quiet sound stays quiet up close")
	sfx.step(at(60, 0), false, false)
	check(last().stream == sfx.sounds.step_bath and last().bus == &"Wall", "steps in the bathroom sound like it, behind the door")
	sfx.step(at(70, 60), true, false)
	check(last().stream == sfx.sounds.stomp and last().bus == &"Walls", "a stomp two doors away")


func _quiet() -> void:
	game.start(Friend.Mode.CLUELESS)
	pl.put(at(0, 0, 0.0), 0.0)
	fr.accidents.set_physics_process(false)
	await wait(1.5)
	var s: Soundscape = game.soundscape
	check(sfx.room.playing and s._fridge.playing and s._outside.playing and s._clock.playing, "the kitchen hums, ticks and has a street outside")
	check(s._her_breath.playing, "she breathes")
	fr.set_physics_process(false)
	fr.state = Friend.State.ROUTINE
	fr.hush()
	s._hum_in = 0.0
	s._hum_left = 0.0
	await wait(0.1)
	check(sfx.hum.playing and sfx.hum.stream != fr.voice.tune("hum_c"), "she hums at her chores")
	fr.hostile = true
	fr.state = Friend.State.INVESTIGATE
	await wait(0.05)
	check(not sfx.hum.playing, "and stops when she hears something")
	fr.state = Friend.State.PRETEND
	await wait(0.05)
	check(sfx.hum.playing and sfx.hum.stream == fr.voice.tune("hum_c"), "pretending has a tune of its own")
	fr.state = Friend.State.NOTICED
	await wait(0.05)
	check(not sfx.room.playing and not s._fridge.playing and not s._clock.playing and not s._outside.playing
		and not s._her_breath.playing and not sfx.hum.playing, "when she has seen you, everything stops at once")
	fr.state = Friend.State.ROUTINE
	pl.put(at(-20, 45, 0.0), 0.0)
	await wait(4.0)
	pl.health.damage(BodyHealth.Part.L_ARM, 40.0, "a test")
	check(pl.health.fractured[BodyHealth.Part.L_ARM] and last().stream == sfx.sounds.bone and last().bus == Sfx.CLOSE, "a bone that breaks is heard, close by")
	var before := sfx._next
	pl.health.break_bone(BodyHealth.Part.R_ARM)
	check(sfx._next == before, "two at once make one noise")
	check(sfx.room.stream == sfx.sounds.air_bedroom and s._clock.playing and s._spots[s._clock].is_equal_approx(Bed.CLOCK * Kitchen.K),
		"the bedroom has its own air, and her alarm clock ticks")
	check(sfx.fan.playing and sfx.fan.bus == &"World", "the fan runs beside you")
	pl.put(at(0, 0, 0.0), 0.0)
	game.kitchen.living.lounge.music = 60.0
	await wait(1.5)
	check(sfx.fan.playing and sfx.fan.bus == &"Wall", "and is dull from the kitchen")
	check(sfx.tune.playing and sfx.tune.bus == &"Walls", "her record is heard two doors away")
	sfx.set_loop(sfx.motor, true)
	game.to_menu()
	await wait(0.2)
	check(not sfx.fan.playing and not sfx.tune.playing and not sfx.motor.playing, "machines stop with the run")
	check(not s._her_breath.playing and sfx.room.playing, "in the menu only the house is heard")


func _wrapped() -> void:
	game.start(Friend.Mode.CLUELESS)
	fr.enabled = false
	pl.put(at(0, 0, 0.0), 0.0)
	await wait(0.3)
	var world := AudioServer.get_bus_index(&"World")
	var near := AudioServer.get_bus_index(&"Close")
	check(game.around_you() == "" and not AudioServer.is_bus_effect_enabled(world, 0) and not AudioServer.is_bus_effect_enabled(world, 1)
		and not AudioServer.is_bus_effect_enabled(near, 0), "in the open nothing is in the way")
	check(AudioServer.get_bus_send(AudioServer.get_bus_index(&"Wall")) == &"World", "what comes through a wall also comes through what you are in")
	for what: String in Sfx.AROUND:
		if what == "":
			continue
		pl.wrapped_in = what
		await wait(1.0)
		check(is_equal_approx(Sfx._veil.cutoff_hz, Sfx.AROUND[what].top) and AudioServer.is_bus_effect_enabled(world, 1), "the %s dulls the house" % what)
		sfx.play("pat", pl.global_position)
		check(last().bus == &"Close", "but not your own feet")
		sfx.play("pop", at(10, 0))
		check(last().bus == &"World", "only what is outside")
	pl.wrapped_in = ""
	await wait(1.5)
	check(Sfx._veil.cutoff_hz == Sfx.CLEAR and not AudioServer.is_bus_effect_enabled(near, 0), "out of it all is clear again")
	pl.held = true
	check(game.around_you() == "hand", "in her fingers")
	pl.held = false
	var smells: Smells = game.kitchen.smells
	for place: String in ["sock", "boot"]:
		var line := smells.line(place)
		var middle := line[line.size() / 2]
		pl.put(Vector3(middle.x, 0.05, middle.z), 0.0)
		pl._set_prone(true, pl.prone_dir)
		await wait(0.1)
		check(game.around_you() == place, "in the %s (%s)" % [place, game.around_you()])
		pl.put(line[0] + (line[0] - line[1]).normalized() * 3.0, 0.0)
		await wait(0.1)
		check(game.around_you() == "", "and not in front of it")
	pl.put(at(0, 0, 0.0), 0.0)
	await wait(0.3)
	pl.rest.begin(Rest.Kind.CALM)
	await wait(1.5)
	check(pl.rest.on, "you sit down")
	pl.rest.now.harmony = 1.0
	for h in pl.hands:
		h.still()
	game._on_step(at(10, 0, 0.0), 0.6)
	game.tremor.tick(pl, 0.0)
	check(pl.rest.now.harmony < 0.7 and pl.hands[0].shaking() > 0.2, "her step reaches your hands and your calm")
	pl.rest.leave()
	game.captivity = Captivity.new(game)
	game.add_child(game.captivity)
	game.phase = game.Phase.KEPT
	game.captivity.go_to("jar")
	check(game.around_you() == "jar", "in the jar")
	game.captivity.go_to("dollhouse")
	check(game.around_you() == "", "the dollhouse has windows")
	game.to_menu()
	check(game.around_you() == "", "and a new run starts in the open")
