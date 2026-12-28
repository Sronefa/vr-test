extends SceneTree
## The sock has to make room for you: no part of you may poke through the cloth.
## godot --headless --path . --fixed-fps 72 -s tests/cloth_tests.gd

const SIN := 0.574  # as in the shader
const COS := 0.819

var game: Node3D
var failed := 0
var near := Vector2.ZERO  # least and most metres from your eyes to the lining
var mesh: Array  # of the sock at rest


func _initialize() -> void:
	_run()


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])
	failed += int(not ok)


func wait(seconds: float) -> void:
	for i in int(seconds * 72):
		await physics_frame
	await process_frame


func _run() -> void:
	# Its own, or a test that runs beside it changes the size of everything.
	load("res://scripts/game.gd").SETTINGS = "user://test_cloth_settings_%s.cfg" % "".join(OS.get_cmdline_user_args())
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await wait(0.3)
	game.start(Friend.Mode.CLUELESS)
	game.friend.enabled = false
	var pl: Player = game.player
	var smells: Smells = game.kitchen.smells
	var cloth: Cloth = game.kitchen.cloth
	var k := Kitchen.K
	var sock := smells.socks[0]
	mesh = sock.mesh.mesh.surface_get_arrays(0)

	# From outside it is as low as it looks.
	pl.global_position = Vector3(-4, 0, 22.5) * k + Vector3(0, 0.05, 0)
	for i in 150:
		pl.velocity = Vector3(0, -2, 3)
		pl.move_and_slide()
		await physics_frame
	var side: float = pl.global_position.z - sock.position.z - Sock.slice_at(-4.0).z
	check(not smells.sock_open and side < -1.6 and side > -2.6, "you walk up against its side (%.2f m from the middle)" % side)

	# In through the opening, all the way, then up.
	for lane: float in [0.0, 0.9, -0.9]:
		pl.global_position = Vector3(-8.2, 0.02, 25.2) * k
		pl._set_prone(true, Vector3.RIGHT)
		await wait(0.2)
		var worst := 0
		near = Vector2(INF, 0.0)
		var tested := 0
		for x: float in [-7.0, -5.5, -4.0, -2.5, -1.0, 0.3]:
			var goal := Vector3(x * k, 0, sock.position.z + Sock.slice_at(x).z + lane)
			for i in 200:
				var way := (goal - pl.global_position) * Vector3(1, 0, 1)
				if way.length() < 0.15:
					break
				pl.velocity = way.normalized() * 3.0 + Vector3(0, -2, 0)
				pl.move_and_slide()
				await physics_frame
			await process_frame
			tested += 1
			worst += _through(cloth, smells) + _through(cloth, smells, true)
		check(smells.sock_open and tested == 6, "you crawl in, %.1f m off the middle" % lane)
		check(near.x > 0.004 and near.y < (0.03 if lane == 0.0 else 0.45), "the wool is right on your face, and never in your eyes (%.3f to %.3f m)" % [near.x, near.y])
		check(worst == 0, "nothing of you pokes through the cloth (%d of your points)" % worst)
	pl._set_prone(false, Vector3.RIGHT)
	await wait(1.0)
	near = Vector2(INF, 0.0)
	check(_through(cloth, smells) == 0 and near.x > 0.1, "not when you stand up in it either (eyes at %.2f m, wool %.2f m from them)" % [pl.head().y, near.x])
	for h in pl.hands:
		h.position = Vector3(0.6 * (h.index * 2 - 1), 1.9, -0.3)
	await wait(0.2)
	check(_through(cloth, smells) == 0, "or push at it with both hands")
	pl.global_position = Vector3(-10, 0.02, 25) * k
	await wait(0.2)
	check(not smells.sock_open, "outside again, it is back as it was")

	# What all this costs each frame on the processor.
	pl.global_position = Vector3(-3, 0.02, 25.6) * k
	pl._set_prone(true, Vector3.RIGHT)
	await wait(0.5)
	var from := Time.get_ticks_usec()
	for i in 200:
		cloth._process(1.0 / 72)
	print("  %.2f ms per frame for you in the sock, %d balls, %d points of cloth" % [(Time.get_ticks_usec() - from) / 200000.0, cloth.balls.size(), mesh[Mesh.ARRAY_VERTEX].size()])
	_worn(game)
	print("%d failed" % failed)
	quit(mini(failed, 1))


## How many of your points can't be reached from the middle of the sock without crossing its lining.
## A worn sock in a jar: it fills the glass, stays inside, and knows how deep you stand in it.
func _worn(game: Node3D) -> void:
	var sock := WornSock.in_round(1.9, 0.9, 1.0, 2.0)
	game.add_child(sock)
	sock.global_position = Vector3(3, 20, 4)
	var before: int = game.kitchen.cloth.pieces.size()
	sock.soften(game.kitchen.cloth)
	var out := 0.0
	var high := 0.0
	var skin: PackedVector3Array = sock.get_child(0).mesh.get_faces()
	for p in skin:
		out = maxf(out, Vector2(p.x, p.z).length())
		high = maxf(high, p.y)
	check(out < 1.91 and out > 1.85 and high < 0.95 and high > 0.6, "a sock fills a jar and stays in it (%.2f, %.2f)" % [out, high])
	check(sock.height_at(Vector3(3, 20, 4)) > 0.4 and sock.height_at(Vector3(5.2, 20, 4)) == 0.0, "it knows how deep it lies")
	check(game.kitchen.cloth.pieces.size() == before + 1, "it gives way")
	sock.free()
	check(game.kitchen.cloth.pieces.size() == before, "and leaves nothing behind")


## With `outside`, as others see it: there your skull is in the way of the wool.
func _through(cloth: Cloth, smells: Smells, outside := false) -> int:
	cloth._process(0.0001)
	var sock := smells.socks[0]
	var balls := cloth.balls_in(sock)
	var points: PackedVector3Array = mesh[Mesh.ARRAY_VERTEX]
	var extra: PackedVector2Array = mesh[Mesh.ARRAY_TEX_UV2]
	var colors: PackedColorArray = mesh[Mesh.ARRAY_COLOR]
	var index: PackedInt32Array = mesh[Mesh.ARRAY_INDEX]
	var low := INF
	var high := -INF
	for b in balls:
		low = minf(low, b.x)
		high = maxf(high, b.x)
	var moved := {}
	var faces := PackedVector3Array()
	for t in range(0, index.size(), 3):
		if colors[index[t]].a < 0.5 or colors[index[t + 1]].a < 0.5 or colors[index[t + 2]].a < 0.5:
			continue
		if points[index[t]].x < low - 1.0 or points[index[t]].x > high + 1.0:
			continue
		for c in 3:
			var i := index[t + c]
			if not moved.has(i):
				moved[i] = sock.home * _give(points[i], extra[i], balls, cloth.hug(sock), Vector4.ZERO if outside else cloth.face(sock), cloth.face_way(sock))
			faces.append(moved[i])
	var eyes: Vector3 = game.player.camera.global_position
	var side: Vector3 = game.player.camera.global_basis.x.normalized() * 0.032
	var gap := INF
	for t in range(0, faces.size(), 3):
		if eyes.distance_squared_to(faces[t]) > 9.0:
			continue
		for eye: Vector3 in [eyes - side, eyes + side]:
			gap = minf(gap, eye.distance_to(SolePress._closest(eye, faces[t], faces[t + 1], faces[t + 2])))
	if not outside:
		near = Vector2(minf(near.x, gap), maxf(near.y, gap if smells.sock_open else 0.0))
	var lining := TriangleMesh.new()
	lining.create_from_faces(faces)
	var out := 0
	var pl: Player = game.player
	var skin := PackedVector3Array([pl.head() + Vector3(0, 0.15, 0) * float(outside), pl.hands[0].global_position, pl.hands[1].global_position])
	var parts := pl.body_points()
	for part in range(1, parts.size()):
		var thick: float = Footprint.THICK[part]
		var line: PackedVector3Array = parts[part]
		for i in line.size() - 1:
			for step in 4:
				var p := line[i].lerp(line[i + 1], step / 4.0)
				for off: Vector3 in [Vector3(0, thick, 0), Vector3(0, 0, thick), Vector3(0, 0, -thick)]:
					skin.append(p + off)
	var mouth: float = smells.line("sock")[0].x
	for p in skin:
		if p.x < mouth + 0.05 or p.y < 0.1:
			continue
		var middle := Vector3(p.x, 0.12, _middle(Vector3(p.x, 0, sock.position.z + Sock.slice_at(p.x / Kitchen.K).z), cloth.balls))
		if not lining.intersect_segment(middle, p).is_empty():
			out += 1
	return out


func _middle(at: Vector3, balls: PackedVector4Array) -> float:
	var sum := Vector2(at.z, 1.0) * 0.02
	for b in balls:
		sum += Vector2(b.z, 1.0) * exp(-(at.x - b.x) * (at.x - b.x) * 1.5) * float(absf(b.z - at.z) <= 6.0)
	return sum.x / sum.y


static func _over(a: float, b: float, by: float) -> float:
	var h := maxf(by - absf(a - b), 0.0) / by
	return maxf(a, b) + h * h * by * 0.25


## The same sums as give() in shaders/cloth.gdshader, for the lining of a tube you are in.
func _give(p: Vector3, extra: Vector2, balls: PackedVector4Array, hug: Vector2, face: Vector4, face_way: Vector4) -> Vector3:
	var from := Vector3(p.x, extra.y, _middle(Vector3(p.x, 0, extra.x), balls))
	var r := from.distance_to(p)
	var along := (p - from) / r
	var most := -100.0
	for b in balls:
		var to := Vector3(b.x, b.y, b.z) - from
		var t := to.dot(along)
		var away := sqrt(maxf(0.0, to.length_squared() - t * t))
		var tent := sqrt(b.w * b.w - away * away) if away < b.w * SIN else (b.w - away * SIN) / COS
		most = _over(most, t + tent, 0.08)
	var close := hug.y * (1.0 - smoothstep(1.4, 4.2, absf(p.x - hug.x)))
	var now := _over(lerpf(r, minf(r, maxf(most, 0.2)), close), most, 0.12)
	var q := from + along * now
	var ground := minf(p.y, 0.03)
	if q.y < ground and along.y < 0.0:
		q = from + along * minf(now, (from.y - ground) / -along.y)
	if face.w > 0.0:
		var way := Vector3(face_way.x, face_way.y, face_way.z)
		var d := q - Vector3(face.x, face.y, face.z)
		var a := d.dot(way)
		if a > face.w:
			var on := (1.0 - smoothstep(0.3, 0.75, (d - a * way).length())) * (1.0 - smoothstep(0.35, 0.8, a - face.w))
			q -= way * (a - face.w) * on * face_way.w
	return q
