extends "res://tests/headset_tests.gd"
## Pictures of your own body: tools/body_shots.gd -- FOLDER OUTFIT [stand walk run down sit poses]
## Standing, a strip of walking and running, what you see when you look down, and the poses.

var out := ""
var wanted: PackedStringArray = []


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	Character.outfit = args[1]
	wanted = args.slice(2)
	root.size = Vector2i(640, 640)
	RenderingServer.render_loop_enabled = false  # only while a picture is taken
	await process_frame
	for k in 2:
		var t := XRControllerTracker.new()
		t.name = ["left_hand", "right_hand"][k]
		t.type = XRServer.TRACKER_CONTROLLER
		t.hand = XRPositionalTracker.TRACKER_HAND_LEFT if k == 0 else XRPositionalTracker.TRACKER_HAND_RIGHT
		XRServer.add_tracker(t)
		hands.append(t)
	_light()
	var sfx := Sfx.new()
	root.add_child(sfx)
	root.add_child(kitchen)
	root.add_child(player)
	player.setup(false, sfx)
	player.active = true
	player.reset(Vector3(-10, 0.05, 20), 0.0)
	at = [Vector3(-0.3, 0.95, -0.12), Vector3(0.3, 0.95, -0.12)]
	held = [Basis(Vector3.RIGHT, PI * 0.0), Basis(Vector3.RIGHT, PI * 0.0)]
	await step(150)
	for what in wanted:
		player.reset(Vector3(-10, 0.05, 20), 0.0)
		head = Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))
		await step(100)
		await call("_" + what)
	quit()


## Plain daylight, so that nothing hides in a coloured shadow.
func _light() -> void:
	HouseLight.on = false
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("ffe9d2")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9b8e8")
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 0.7
	root.add_child(sun)


func _stand() -> void:
	for n in 4:
		await around("stand%d" % n, Vector3(0, 0.95, -2.6).rotated(Vector3.UP, TAU * n / 4.0 + 0.4), 0.8)


func _walk() -> void:
	await stride("walk", 1.0, false)


func _sprint() -> void:
	await stride("run", 1.0, true)


func stride(named: String, push: float, fast: bool) -> void:
	hands[0].set_input("primary", Vector2(0, push))
	await step(4)
	if fast:
		hands[0].set_input("trigger", 1.0)
	for n in 60:
		swing(n, fast)
		await step()
	for n in 8:
		for i in 5 if fast else 7:
			swing(60 + n * 7 + i, fast)
			await step()
		await around("%s%d" % [named, n], Vector3(2.5, 0.8, 0), 0.75)
		if n % 2 == 0:
			await down("%s_eyes%d" % [named, n / 2])
		if n % 4 == 0:
			await around("%s_front%d" % [named, n / 4], Vector3(0.4, 0.9, -2.5), 0.75)
	hands[0].set_input("primary", Vector2.ZERO)
	hands[0].set_input("trigger", 0.0)
	await step(40)


func swing(n: int, fast: bool) -> void:
	var a := sin(n * (0.17 if fast else 0.1)) * 0.2
	at = [Vector3(-0.3, 0.95, -0.12 - a), Vector3(0.3, 0.95, -0.12 + a)]


func _feet() -> void:
	for n in 6:
		await around("feet%d" % n, [Vector3(0.7, 0.3, -0.7), Vector3(-0.7, 0.3, -0.7), Vector3(0.6, 0.2, 0.7), Vector3(0, 0.9, -0.5), Vector3(0.9, 0.1, 0), Vector3(-0.2, 0.1, 0.9)][n], 0.12)


func _down() -> void:
	await down("down")
	at = [Vector3(-0.3, 1.0, -0.4), Vector3(0.3, 1.0, -0.4)]
	head = Transform3D(Basis(Vector3.RIGHT, -1.0), Vector3(0, 1.0, -0.1))
	await step(60)
	await down("down_crouched", 0.0)
	await around("crouched", Vector3(2.0, 0.9, -1.4), 0.6)


func _sit() -> void:
	player.rest.sit()
	at = [Vector3(-0.3, 1.1, -0.15), Vector3(0.3, 1.1, -0.15)]
	await step(60)
	await _seated("sit")
	var pull := func(k: int, from: Vector3, to: Vector3, on := true) -> void:
		var into := player.origin.global_transform.affine_inverse()
		if on:
			at[k] = into * (player.global_position + from)
			await step(20)
			grip(k, true)
			await step(4)
		var start := at[k]
		for i in 30:
			at[k] = start.lerp(into * (player.global_position + to), (i + 1) / 30.0)
			await step()
	var rest := player.rest
	var shin := rest.ankles[0].lerp(player.own.rig.joint("leftLowerLeg") - player.global_position, 0.5)
	await pull.call(0, shin, shin + Vector3(-0.1, 0.1, -0.45))
	await _seated("stretch")
	print("stretch ", rest.stretch(0), " held ", rest.held, " stiff ", rest.stiff)
	grip(0, false)
	await step(80)
	for k in 2:
		var foot := rest.ankles[k] + rest.way * 0.08
		await pull.call(k, foot, foot + Vector3(-0.25 + 0.5 * k, 0.25, 0.0))
		if k == 0:
			await _seated("shoe")
		var aside := Vector3(-0.45 + 0.9 * k, 0.15, -0.25)
		await pull.call(k, Vector3.ZERO, aside, false)
		grip(k, false)
		await step(10)
	print("bare ", rest.bare, rest.shoes, rest.held)
	player.mind.level = 40.0
	for i in 200:
		for k in 2:
			at[k] = player.origin.global_transform.affine_inverse() * (player.global_position + rest.ankles[k] + rest.side(k) * 0.09 + rest.way * (0.08 + 0.05 * sin(i * 0.12)) + Vector3(0, 0.06, 0))
		await step()
	await _seated("rub")
	print("mind ", player.mind.level, " sore ", rest.sore)
	player.jump()
	await step(60)
	await around("up", Vector3(1.2, 0.9, -2.2), 0.75)


## The other poses as you see them yourself, and from outside.
func _poses() -> void:
	var k := Kitchen.K
	for kind: int in range(1, 9):
		var named: String = Rest.Kind.keys()[kind].to_lower()
		head = Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))
		at = [Vector3(-0.3, 0.95, -0.12), Vector3(0.3, 0.95, -0.12)]
		if kind == Rest.Kind.EDGE:
			player.reset(Vector3(13.5 * k + 0.4, 9.2 * k + 0.05, 20.0 * k), PI / 2.0)
		elif kind == Rest.Kind.WALL:
			player.reset(Vector3(-76.4, 0.05, 86.95), PI / 2.0)
		else:
			player.reset(Vector3(-10, 0.05, 20), 0.0)
		await step(80)
		print(named, " ", player.rest.begin(kind))
		await step(100)
		if kind == Rest.Kind.DOODLE:
			var now: Doodle = player.rest.now
			for part: Array in [[2, [Vector3(-0.17, 0, 0.1), Vector3(0.17, 0, 0.1)]], [1, [Vector3(-0.1, 0, 0.1), Vector3(-0.1, 0, 0.0), Vector3(-0.02, 0, -0.07), Vector3(0.06, 0, 0.0), Vector3(0.06, 0, 0.1)]]]:
				for i in part[1].size() - 1:
					now.sheet.line(part[1][i], part[1][i + 1], Doodle.COLORS[part[0]])
			now.holds[1] = 3
			player.hands[1].around = 0.8
			at[1] = player.origin.global_transform.affine_inverse() * (now.sheet.global_transform * Vector3(0.12, 0.09, 0.0))
			await step(30)
		elif kind == Rest.Kind.WALL:
			at = [head.origin + Vector3(0.1, -0.36, -0.12), head.origin + Vector3(-0.1, -0.4, -0.2)]
			await step(30)
		elif kind == Rest.Kind.CALM:
			await step(150)
		elif kind == Rest.Kind.ROUTINE:
			await step(130)
		var lean: float = {Rest.Kind.BACK: 0.0, Rest.Kind.WALL: -0.7, Rest.Kind.ROUTINE: 0.1, Rest.Kind.CALM: -0.4, Rest.Kind.DOODLE: -0.8}.get(kind, -0.75)
		await down(named + "_eyes", lean)
		var turn := Basis.looking_at(player.rest.way)
		await around(named + "_out", turn * Vector3(1.5, 1.0, -2.2), 0.4 if player.rest.low() else 0.9)


func _seated(named: String) -> void:
	print(named, " hips ", player.own.rig.joint("leftUpperLeg").y - player.global_position.y, " eyes ", player.head().y - player.global_position.y)
	await down(named + "_eyes", -0.75)
	await around(named + "_front", Vector3(0.7, 0.9, -1.6), 0.35)
	await around(named + "_side", Vector3(1.7, 0.6, -0.2), 0.35)
	await around(named + "_above", Vector3(0.05, 2.2, -0.6), 0.1)


## What you see, looking down by `lean` radians more.
func down(named: String, lean := -1.15) -> void:
	var before := head
	head = Transform3D(Basis(Vector3.RIGHT, lean) * head.basis, head.origin + Vector3(0, -0.05, -0.08) * absf(lean))
	await step(3)
	await still(named)
	head = before
	await step(1)


func around(named: String, from: Vector3, height: float) -> void:
	var cam := Camera3D.new()
	root.add_child(cam)
	var middle := player.global_position + Vector3(0, height, 0)
	cam.look_at_from_position(player.global_position + from, middle)
	cam.fov = 42.0
	cam.current = true
	player.camera.remove_child(player.fx)
	await still(named)
	player.camera.add_child(player.fx)
	cam.queue_free()
	player.camera.current = true


func still(named: String) -> void:
	paused = true
	RenderingServer.render_loop_enabled = true
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out.path_join(named + ".jpg"), 0.9)
	RenderingServer.render_loop_enabled = false
	paused = false
