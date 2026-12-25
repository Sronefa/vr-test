extends "res://tests/headset_tests.gd"
## Draws the pictures of the pose menu and the shadow of the stretching routine:
##   godot --path . --fixed-fps 72 -s tools/pose_pictures.gd -- FOLDER OUTFIT [names or "shadow"]
## Then tools/pose_sheets.py puts them together in props/. Needs a display (xvfb-run is enough).

const FLOOR := 5.0  # high up, so that legs can hang over the edge
const SHOTS := {  # where you stand, hands and head from your eyes, camera from your feet, what it looks at, how wide
	"circle": [Vector3.ZERO, [Vector3(-0.2, -0.45, -0.3), Vector3(0.2, -0.45, -0.3)], Vector3(-0.15, 0, 0), Vector3(1.5, 0.95, -2.6), Vector3(0, 0.42, -0.15), 1.9],
	"back": [Vector3.ZERO, [Vector3(-0.12, -0.06, 0.1), Vector3(0.12, -0.06, 0.1)], Vector3(0.1, 0, 0), Vector3(2.9, 1.2, -0.9), Vector3(0, 0.2, -0.62), 2.6],
	"hug": [Vector3.ZERO, [Vector3(-0.1, -0.42, -0.42), Vector3(0.1, -0.42, -0.42)], Vector3(-0.35, 0, 0), Vector3(2.7, 0.7, -1.3), Vector3(0, 0.42, -0.12), 1.9],
	"edge": [Vector3(0, 0, -2.6), [Vector3(-0.3, -0.62, 0.02), Vector3(0.3, -0.62, 0.02)], Vector3(-0.1, 0.4, 0), Vector3(1.9, 0.6, -2.4), Vector3(0, 0.22, -0.15), 2.3],
	"calm": [Vector3.ZERO, [Vector3(-0.32, -0.5, -0.22), Vector3(0.32, -0.5, -0.22)], Vector3(-0.05, 0, 0), Vector3(0.7, 0.8, -2.9), Vector3(0, 0.42, -0.1), 1.9],
	"tidy": [Vector3.ZERO, [Vector3(-0.12, 0.03, 0.03), Vector3(0.2, -0.45, -0.16)], Vector3(-0.1, 0, 0.12), Vector3(1.5, 0.8, -2.5), Vector3(0, 0.48, -0.1), 1.9],
	"wall": [Vector3(0, 0, 2.4), [Vector3(0.1, -0.36, -0.12), Vector3(-0.1, -0.4, -0.2)], Vector3(-0.1, 0.35, 0), Vector3(1.7, 1.2, -2.6), Vector3(0, 0.88, 0), 2.6],
	"doodle": [Vector3.ZERO, [Vector3(-0.2, -0.38, -0.25), Vector3(0.1, -0.33, -0.36)], Vector3(-0.35, 0, 0), Vector3(1.9, 0.9, -2.0), Vector3(0, 0.33, 0.12), 2.4],
	"routine": [Vector3.ZERO, [Vector3(-0.32, -0.6, 0.0), Vector3(-0.2, 0.34, -0.04)], Vector3(0.0, 0, 0.25), Vector3(0.7, 1.1, -3.0), Vector3(-0.08, 1.02, 0), 2.3],
}

var out := ""
var _slabs: Array[MeshInstance3D] = []  # what you sit on or lean against


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	Character.outfit = args[1]
	var wanted := args.slice(2)
	root.transparent_bg = true
	RenderingServer.render_loop_enabled = false
	await process_frame
	for k in 2:
		var t := XRControllerTracker.new()
		t.name = ["left_hand", "right_hand"][k]
		t.type = XRServer.TRACKER_CONTROLLER
		t.hand = XRPositionalTracker.TRACKER_HAND_LEFT if k == 0 else XRPositionalTracker.TRACKER_HAND_RIGHT
		XRServer.add_tracker(t)
		hands.append(t)
	_stage()
	var sfx := Sfx.new()
	root.add_child(sfx)
	root.add_child(player)
	player.setup(false, sfx)
	player.active = true
	player.camera.remove_child(player.fx)
	for c in player.camera.get_children():
		c.visible = false
	player.update_wrist()
	if "shadow" in wanted:
		await _shadow()
	else:
		for named: String in SHOTS:
			if wanted.is_empty() or named in wanted:
				await _pose(named)
	quit()


## A floor that ends 3 m ahead and a wall 3 m behind you.
func _stage() -> void:
	for part: Array in [[Vector3(6, 1, 6), Vector3(0, FLOOR - 0.5, 0)], [Vector3(6, 3, 0.5), Vector3(0, FLOOR + 1.5, 3.0)]]:
		var body := StaticBody3D.new()
		body.collision_layer = Layers.WORLD
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = part[0]
		shape.shape = box
		body.add_child(shape)
		body.position = part[1]
		root.add_child(body)
	for part: Array in [[Vector3(1.3, 0.05, 1.0), Vector3(0, FLOOR - 0.03, -2.5)], [Vector3(1.0, 1.75, 0.05), Vector3(0, FLOOR + 0.87, 2.78)]]:
		var slab := Toon.box(part[0], Toon.mat(Color("efe6ff"), 0.004))
		slab.position = part[1]
		slab.visible = false
		root.add_child(slab)
		_slabs.append(slab)
	HouseLight.on = false
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d8ccf0")
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 150, 0)
	sun.light_energy = 0.7
	root.add_child(sun)


func _afresh(pos: Vector3) -> void:
	head = Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))
	at = [Vector3(-0.3, 0.95, -0.12), Vector3(0.3, 0.95, -0.12)]
	for k in 2:
		grip(k, false)
	player.reset(pos + Vector3(0, FLOOR + 0.02, 0), 0.0)
	await step(80)


func _pose(named: String) -> void:
	root.size = Vector2i(576, 720)
	var s: Array = SHOTS[named]
	await _afresh(s[0])
	if not player.rest.begin(Rest.Kind.keys().find(named.to_upper())):
		push_error("no " + named)
		return
	await step(80)
	head = Transform3D(Basis.from_euler(s[2]), head.origin + Vector3(0, 0, 0))
	for k in 2:
		at[k] = head.origin + s[1][k]
	# Hands turned the way they lie in each pose.
	if named in ["hug", "back"]:
		held = [Basis(Vector3.UP, -0.8) * held[0], Basis(Vector3.UP, 0.8) * held[1]]
	if named == "wall":
		held = [Basis(Vector3.UP, -1.4) * held[0], Basis(Vector3.UP, 1.4) * held[1]]
	if named == "doodle":
		player.rest.now.holds[1] = 1
		player.hands[1].around = 0.8
	await step(50)
	var shown := []
	for n in player.find_children("*", "MeshInstance3D", true, false):
		if n.top_level or n.get_parent() is Node3D and n.get_parent().top_level and n.get_parent() != player.own:
			shown.append(n)
	_slabs[0].visible = named == "edge"
	_slabs[1].visible = named == "wall"
	if named in ["calm", "routine"]:
		for n: Node3D in shown:
			n.visible = false
	await _still(named, s[3], s[4], s[5])
	held = [Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)]


## Every move from standing to stretched, seen from behind, so left stays left.
func _shadow() -> void:
	root.size = Vector2i(480, 576)
	for m in Routine.MOVES.size():
		await _afresh(Vector3.ZERO)
		player.rest.begin(Rest.Kind.ROUTINE)
		for n in player.rest.now._rings + [player.rest.now._shadow]:
			n.mesh = null  # they show themselves again every frame
		for f in Routine.FRAMES:
			var by := smoothstep(0.0, 1.0, float(f) / (Routine.FRAMES - 1))
			var goals: Array = Routine.MOVES[m].slice(1)
			var lean := 0.0
			var bow := 0.0
			match m:
				1: lean = -0.24
				2: lean = 0.24
				4: bow = 1.0
				5: lean = -0.08
				6: lean = 0.08
			head = Transform3D(Basis(Vector3.BACK, -lean * 1.4 * by) * Basis(Vector3.RIGHT, -1.1 * bow * by),
				Vector3(lean * by, 1.6 - (0.7 * bow + absf(lean) * 0.35) * by, -0.42 * bow * by))
			for k in 2:
				var to: Vector3 = Vector3(goals[k].x, 1.6 + goals[k].y, -goals[k].z)
				if m == 4:
					to = Vector3(goals[k].x, 0.16, -0.36)
				var from := Vector3(0.3 * (k * 2 - 1), 0.95, -0.08)
				# Around the shoulder, not through it.
				var mid := (from + to) / 2.0 + Vector3(0.3 * (k * 2 - 1), 0, -0.12) * float(m != 4)
				at[k] = from.lerp(mid, by).lerp(mid.lerp(to, by), by)
				var up := clampf((at[k].y - 1.1) / 0.6, 0.0, 1.0)
				held[k] = Basis(Vector3.RIGHT, 1.4 * up - 1.2 * (1.0 - up)) * Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
			await step(40)
			await _still("shadow_%d_%d" % [m, f], Vector3(0, Routine.TALL / 2.0 - 0.02, 6.0), Vector3(0, Routine.TALL / 2.0 - 0.02, 0), Routine.TALL)


func _still(named: String, from: Vector3, look: Vector3, tall: float) -> void:
	paused = true
	var rig := player.own.rig
	rig.skeleton.set_bone_pose_scale(rig.bones.head, Vector3.ONE)
	var parts: Array[MeshInstance3D] = []
	for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		if m.skin != null and not m.visible and not String(m.name).to_lower().begins_with("bare"):
			parts.append(m)
			m.visible = true
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = tall
	cam.look_at_from_position(player.global_position + from, player.global_position + look)
	cam.current = true
	RenderingServer.render_loop_enabled = true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(named + ".png"))
	RenderingServer.render_loop_enabled = false
	for m in parts:
		m.visible = false
	cam.queue_free()
	player.camera.current = true
	paused = false
