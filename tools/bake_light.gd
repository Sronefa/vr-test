extends SceneTree
## Works out where light reaches in every room and saves it in props/light. Run it again
## after moving furniture: godot --headless -s tools/bake_light.gd (some minutes,
## or with "-- maps" only one, which leaves out the soft light)

const BEAM_SIZE := Vector2i(1024, 1024)
const LAMP_SIZE := 1024
const RAYS := 128

var solid: TriangleMesh
var kitchen: Kitchen
var _out: PackedFloat32Array
var _directions := PackedVector3Array()
var _room := 0
var _panes := {}  # points in the window of each room


func _initialize() -> void:
	HouseLight.on = false
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	kitchen = game.kitchen
	await process_frame
	_gather()
	for i in RAYS:
		var y := 1.0 - 2.0 * (i + 0.5) / RAYS
		var a := i * 2.39996
		_directions.append(Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)))
	for i in HouseLight.ROOMS.size():
		_room = i
		_panes[i] = PackedVector3Array()
		for x in 6:
			for y in 4:
				_panes[i].append(_in_window(Vector2((x + 0.5) / 3.0 - 1.0, (y + 0.5) / 2.0 - 1.0) * 0.96, 0.5))
		_map(BEAM_SIZE, _beam_far, "beam_%d" % i)
		_map(Vector2i.ONE * LAMP_SIZE, _lamp_far, "lamp_%d" % i)
	if not "maps" in OS.get_cmdline_user_args():
		_probe()
	quit()


## A spot of this room's window, from -1 to 1 both ways, and `far` from it into the room.
func _in_window(q: Vector2, far: float) -> Vector3:
	var r: Dictionary = HouseLight.ROOMS[_room]
	var w: Vector2 = r.middle + r.half * q
	return r.along * w.x + Vector3.UP * w.y + r.inward * (far - r.off)


static func _way(r: Dictionary) -> Vector3:
	return r.along * r.fall.x + Vector3.UP * r.fall.y + r.inward


func _run(size: Vector2i, row: Callable) -> void:
	var started := Time.get_ticks_msec()
	var rows := []
	rows.resize(size.y)
	var task := WorkerThreadPool.add_group_task(func(y: int) -> void: rows[y] = row.call(y), size.y)
	WorkerThreadPool.wait_for_group_task_completion(task)
	_out = PackedFloat32Array()
	for r: PackedFloat32Array in rows:
		_out.append_array(r)
	print("%s in %.1f s" % [size, (Time.get_ticks_msec() - started) / 1000.0])


func _save(image: Image, name: String) -> void:
	ResourceSaver.save(image, HouseLight.FOLDER + name + ".res", ResourceSaver.FLAG_COMPRESS)


## Everything in the house that stays where it is, as one heap of triangles.
func _gather() -> void:
	var faces := PackedVector3Array()
	var skip: Array[Node] = [kitchen.laundry, kitchen.phone]
	for g: Dictionary in kitchen.gums:
		skip.append(g.node)
	var nodes: Array = kitchen._halves + [kitchen.door, kitchen.bedroom.door, kitchen.hall.door, kitchen.hall.front, kitchen.living.door, kitchen.living.sofa, kitchen.living.lounge]
	for half: Node in nodes:
		for m: MeshInstance3D in half.find_children("*", "MeshInstance3D", true, false):
			if skip.any(func(n: Node) -> bool: return n.is_ancestor_of(m)):
				continue
			var paint := m.material_override
			if paint is StandardMaterial3D or paint == Toon.room(Toon.Kind.PAINT, Kitchen.LAMPSHADE) or paint == Living.shade():
				continue  # the panes, the bulbs and their shades
			for p in m.mesh.get_faces():
				faces.append(m.global_transform * p / Kitchen.K)
	@warning_ignore("integer_division")
	print("%d triangles" % (faces.size() / 3))
	solid = TriangleMesh.new()
	solid.create_from_faces(faces)


func _far(from: Vector3, dir: Vector3) -> float:
	var hit := solid.intersect_ray(from, dir)
	return INF if hit.is_empty() else from.distance_to(hit.position)


func _clear(from: Vector3, to: Vector3) -> bool:
	return _far(from, (to - from).normalized()) > from.distance_to(to) - 0.05


## Stores how far light gets in each cell. A cell with an edge in it gets a closer look, and
## then stores both distances and how much of it the farther one takes. In shaders/
## house_light.gdshaderinc that gives smooth edges from few cells.
## Red and half of green: the near distance. The other half and blue: the far one. Alpha: its share.
func _map(size: Vector2i, far: Callable, file: String) -> void:
	_run(size, func(y: int) -> PackedFloat32Array:
		var out := PackedFloat32Array()
		for x in size.x:
			out.append(far.call(Vector2(x + 0.5, y + 0.5) / Vector2(size)))
		return out)
	var first := _out
	_run(size, func(y: int) -> PackedFloat32Array:
		var out := PackedFloat32Array()
		for x in size.x:
			var d := first[y * size.x + x]
			var low := d
			var high := d
			for o: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1)]:
				var c := (Vector2i(x, y) + o).clamp(Vector2i.ZERO, size - Vector2i.ONE)
				low = minf(low, first[c.y * size.x + c.x])
				high = maxf(high, first[c.y * size.x + c.x])
			if high - low < 0.8:
				out.append_array([d, d, 1.0])
				continue
			var seen: Array[float] = []
			for i in 36:
				@warning_ignore("integer_division")
				seen.append(far.call((Vector2(x, y) + Vector2(i % 6 + 0.5, i / 6 + 0.5) / 6.0) / Vector2(size)))
			seen.sort()
			var cut := 1
			for i in range(2, seen.size()):
				if seen[i] - seen[i - 1] > seen[cut] - seen[cut - 1]:
					cut = i
			if seen[cut] - seen[cut - 1] < 0.6:
				out.append_array([seen[18], seen[18], 1.0])
			else:
				out.append_array([seen[cut - 1], seen[(cut + seen.size()) >> 1], 1.0 - cut / 36.0])
		return out)
	var bytes := PackedByteArray()
	for i in size.x * size.y:
		var near := clampi(roundi(_out[i * 3] / 0.025), 0, 4095)
		var away := clampi(roundi(_out[i * 3 + 1] / 0.025), 0, 4095)
		bytes.append_array([near >> 4, (near & 15) << 4 | away >> 8, away & 255, roundi(_out[i * 3 + 2] * 255.0)])
	_save(Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, bytes), file)


## How far light gets along the beam, for a spot of the window.
func _beam_far(q: Vector2) -> float:
	var way := _way(HouseLight.ROOMS[_room])
	return minf(_far(_in_window(q * 2.0 - Vector2.ONE, 0.0), way.normalized()) / way.length(), 90.0)


## How far it gets from the lamp. All directions, folded into a square: k_fold() in the shader.
func _lamp_far(p: Vector2) -> float:
	var q := p * 2.0 - Vector2.ONE
	var up := absf(q.x) + absf(q.y) - 1.0
	if up > 0.0:
		q = Vector2((1.0 - absf(q.y)) * signf(q.x), (1.0 - absf(q.x)) * signf(q.y))
	return minf(_far(HouseLight.ROOMS[_room].lamp, Vector3(q.x, up, q.y).normalized()), 90.0)


func _probe() -> void:
	var n := HouseLight.CELLS
	_run(Vector2i(n.x, n.y * n.z), _probe_row)
	# The brightest spot of each room counts as 1.
	var most := []
	for r in HouseLight.ROOMS.size():
		most.append([1.0, 0.0001, 0.0001, 0.0001])
	for i in n.x * n.y * n.z:
		var room := _room_of(i)
		for ch in [1, 2, 3]:
			if room >= 0:
				most[room][ch] = maxf(most[room][ch], _out[i * 5 + ch])
	# Cells inside furniture take over what their neighbours have.
	for turn in 3:
		var before := _out.duplicate()
		for i in n.x * n.y * n.z:
			if before[i * 5 + 4] > 0.0:
				continue
			@warning_ignore("integer_division")
			var c := Vector3i(i % n.x, i / n.x % n.y, i / n.x / n.y)
			var sum := [0.0, 0.0, 0.0, 0.0]
			var count := 0
			for d: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]:
				var o := c + d
				if o.clamp(Vector3i.ZERO, n - Vector3i.ONE) != o:
					continue
				var j := (o.x + n.x * (o.y + n.y * o.z)) * 5
				if before[j + 4] > 0.0:
					count += 1
					for ch in 4:
						sum[ch] += before[j + ch]
			if count > 0:
				for ch in 4:
					_out[i * 5 + ch] = sum[ch] / count
				_out[i * 5 + 4] = 1.0
	var bytes := PackedByteArray()
	for i in n.x * n.y * n.z:
		for ch in 4:
			# Roots keep the dark end smooth in eight bits.
			var v: float = _out[i * 5 + ch] / most[maxi(_room_of(i), 0)][ch]
			bytes.append(roundi(clampf(v if ch == 0 else sqrt(v), 0.0, 1.0) * 255.0))
	print("brightest: ", most)
	_save(Image.create_from_data(n.x, n.y * n.z, false, Image.FORMAT_RGBA8, bytes), "probe")


func _cell(i: int) -> Vector3:
	var n := HouseLight.CELLS
	@warning_ignore("integer_division")
	return HouseLight.CORNER + (Vector3(i % n.x, i / n.x % n.y, i / n.x / n.y) + Vector3.ONE * 0.5) * HouseLight.CELL


## The room a cell belongs to, or -1 inside the walls and outside the house.
func _room_of(i: int) -> int:
	var p := _cell(i)
	if p.z < 31.0 and p.x > 84.0 or p.z < -14.0 and p.x > 41.0 or p.x > 109.0:
		return -1
	return HouseLight.room_at(p)


## Openness, window, sunny patch, lamplit surfaces, and 1 where there is air.
func _probe_row(row: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n := HouseLight.CELLS
	for x in n.x:
		var p := _cell(row * n.x + x)
		var room := _room_of(row * n.x + x)
		if room < 0:
			out.append_array([0.0, 0.0, 0.0, 0.0, 0.0])
			continue
		var r: Dictionary = HouseLight.ROOMS[room]
		p.y = maxf(p.y, 0.6)
		var open := 0.0
		var sunny := 0.0
		var lamplit := 0.0
		var inside := 0
		for d in _directions:
			var hit := solid.intersect_ray(p, d)
			if hit.is_empty():
				open += 1.0
				continue
			var far := p.distance_to(hit.position)
			open += minf(far / 14.0, 1.0)
			if d.dot(hit.normal) > 0.0:
				inside += 1
				continue
			var at: Vector3 = hit.position + hit.normal * 0.06
			sunny += _sunlit(r, at)
			var to_lamp: Vector3 = r.lamp - at
			if to_lamp.y > r.shade * to_lamp.length() and to_lamp.dot(hit.normal) > 0.0 and _clear(at, r.lamp):
				lamplit += to_lamp.normalized().dot(hit.normal) / (1.0 + to_lamp.length_squared() / 700.0)
		var window := 0.0
		for pane: Vector3 in _panes[room]:
			var to := pane - p
			if to.dot(r.inward) < 0.0 and _clear(p, pane):
				window += -to.normalized().dot(r.inward) / maxf(to.length_squared(), 60.0)
		out.append_array([open / RAYS, window, sunny / RAYS, lamplit / RAYS, 0.0 if inside > RAYS * 0.25 else 1.0])
	return out


func _sunlit(r: Dictionary, p: Vector3) -> float:
	var far: float = p.dot(r.inward) + r.off
	var w: Vector2 = Vector2(p.dot(r.along), p.y) - r.fall * far
	if far <= 0.0 or absf(w.x - r.middle.x) > r.half.x or absf(w.y - r.middle.y) > r.half.y:
		return 0.0
	return 1.0 if _clear(p, p - _way(r) * far) else 0.0
