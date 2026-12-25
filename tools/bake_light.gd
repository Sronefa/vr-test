extends SceneTree
## Works out where light reaches in the kitchen and saves it in props/light. Run it again
## after moving furniture: godot --headless -s tools/bake_light.gd

const BEAM_SIZE := Vector2i(1200, 800)
const LAMP_SIZE := 1024
const RAYS := 128

var solid: TriangleMesh
var kitchen: Kitchen
var _out: PackedFloat32Array
var _directions := PackedVector3Array()
var _panes := PackedVector3Array()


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
	for x in 6:
		for y in 4:
			_panes.append(Vector3(-28.0 + x * 3.2, 27.5 + y * 3.6, -28.9))
	_run(BEAM_SIZE, 1, _beam_row)
	_save(Image.create_from_data(BEAM_SIZE.x, BEAM_SIZE.y, false, Image.FORMAT_RF, _out.to_byte_array()), "beam")
	_run(Vector2i.ONE * LAMP_SIZE, 1, _lamp_row)
	_save(Image.create_from_data(LAMP_SIZE, LAMP_SIZE, false, Image.FORMAT_RF, _out.to_byte_array()), "lamp")
	_probe()
	quit()


func _run(size: Vector2i, channels: int, row: Callable) -> void:
	var started := Time.get_ticks_msec()
	_out = PackedFloat32Array()
	_out.resize(size.x * size.y * channels)
	var rows := []
	rows.resize(size.y)
	var task := WorkerThreadPool.add_group_task(func(y: int) -> void: rows[y] = row.call(y), size.y)
	WorkerThreadPool.wait_for_group_task_completion(task)
	_out = PackedFloat32Array()
	for r: PackedFloat32Array in rows:
		_out.append_array(r)
	print("%s in %.1f s" % [size, (Time.get_ticks_msec() - started) / 1000.0])


func _save(image: Image, name: String) -> void:
	if image.get_format() == Image.FORMAT_RF:
		image.convert(Image.FORMAT_RH)
	ResourceSaver.save(image, HouseLight.FOLDER + name + ".res", ResourceSaver.FLAG_COMPRESS)


## Everything in the kitchen that stays where it is, as one heap of triangles.
func _gather() -> void:
	var faces := PackedVector3Array()
	var skip: Array[Node] = [kitchen.laundry, kitchen.phone]
	for g: Dictionary in kitchen.gums:
		skip.append(g.node)
	var nodes: Array = [kitchen._halves[Kitchen.KITCHEN], kitchen.door, kitchen.bedroom.door, kitchen.hall.door]
	for half: Node in nodes:
		for m: MeshInstance3D in half.find_children("*", "MeshInstance3D", true, false):
			if skip.any(func(n: Node) -> bool: return n.is_ancestor_of(m)):
				continue
			var paint := m.material_override
			if paint is StandardMaterial3D or paint == Toon.room(Toon.Kind.PAINT, Kitchen.LAMPSHADE):
				continue  # the panes, the bulb and its shade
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


## How far light gets along the beam, for each spot of the window.
func _beam_row(y: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var step := HouseLight.BEAM.length()
	for x in BEAM_SIZE.x:
		var w := HouseLight.PANE.position + HouseLight.PANE.size * (Vector2(x, y) + Vector2.ONE * 0.5) / Vector2(BEAM_SIZE)
		var from := Vector3(w.x, w.y, HouseLight.PANE_Z)
		out.append(minf(_far(from, HouseLight.BEAM.normalized()) / step, 90.0))
	return out


func _lamp_row(y: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for x in LAMP_SIZE:
		var q := (Vector2(x, y) + Vector2.ONE * 0.5) / LAMP_SIZE * 2.0 - Vector2.ONE
		var flat := Vector2(q.x + q.y, q.x - q.y) / 2.0
		var dir := Vector3(flat.x, -(1.0 - absf(flat.x) - absf(flat.y)), flat.y).normalized()
		out.append(minf(_far(HouseLight.LAMP, dir), 90.0))
	return out


func _probe() -> void:
	var n := HouseLight.CELLS
	_run(Vector2i(n.x, n.y * n.z), 5, _probe_row)
	var most := [1.0, 0.0001, 0.0001, 0.0001]
	for i in _out.size():
		if i % 5 in [1, 2, 3]:
			most[i % 5] = maxf(most[i % 5], _out[i])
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
			var v: float = _out[i * 5 + ch] / most[ch]
			bytes.append(roundi(clampf(v if ch == 0 else sqrt(v), 0.0, 1.0) * 255.0))
	print("brightest: ", most)
	_save(Image.create_from_data(n.x, n.y * n.z, false, Image.FORMAT_RGBA8, bytes), "probe")


## Openness, window, sunny patch, lamplit surfaces, and 1 where there is air.
func _probe_row(row: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n := HouseLight.CELLS
	for x in n.x:
		@warning_ignore("integer_division")
		var p := HouseLight.CORNER + (Vector3(x, row % n.y, row / n.y) + Vector3.ONE * 0.5) * HouseLight.CELL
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
			sunny += _sunlit(at)
			var to_lamp := HouseLight.LAMP - at
			if to_lamp.y > 0.09 * to_lamp.length() and to_lamp.dot(hit.normal) > 0.0 and _clear(at, HouseLight.LAMP):
				lamplit += to_lamp.normalized().dot(hit.normal) / (1.0 + to_lamp.length_squared() / 700.0)
		var window := 0.0
		for pane in _panes:
			var to := pane - p
			if to.z < 0.0 and _clear(p, pane):
				window += -to.normalized().z / maxf(to.length_squared(), 60.0)
		out.append_array([open / RAYS, window, sunny / RAYS, lamplit / RAYS, 0.0 if inside > RAYS * 0.25 else 1.0])
	return out


func _sunlit(p: Vector3) -> float:
	var far := p.z - HouseLight.PANE_Z
	var w := Vector2(p.x, p.y) - Vector2(HouseLight.BEAM.x, HouseLight.BEAM.y) * far
	if far <= 0.0 or absf(w.x + 20.0) > 9.4 or absf(w.y - 33.2) > 7.3:
		return 0.0
	return 1.0 if _clear(p, Vector3(w.x, w.y, HouseLight.PANE_Z)) else 0.0
