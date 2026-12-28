class_name CarModel
extends Node3D
## How a toy car looks: the shapes and pictures from props/cars, which tools/cars makes from
## the user's own drawings. Forward is -Z, and the ground is at 0. Its doors open, its wheels
## turn, its lamps burn, and it keeps every dent, crack and lost part. See Car.

const FILE := "res://props/cars/cars.glb"
const BITS := preload("res://props/cars/cars_bits.png")
const PICTURES := {
	"race": [preload("res://props/cars/car_race.png"), preload("res://props/cars/car_race_lights.png")],
	"van": [preload("res://props/cars/car_van.png"), preload("res://props/cars/car_van_lights.png")],
	"city": [preload("res://props/cars/car_city.png"), preload("res://props/cars/car_city_lights.png")],
}
const SHADER := preload("res://shaders/car.gdshader")
const GLASS := preload("res://shaders/car_glass.gdshader")
const DENTS := 12
const NEAR := 30.0  # metres: from farther away nobody sees that there is an inside
const LOOSE := ["bumper", "mirror_l", "mirror_r", "wing", "rack"]  # may hang, and then be gone
const OPENS := {"door_l": 62.0, "door_r": -62.0, "back_l": -105.0, "back_r": 105.0}  # degrees

static var facts := {}
static var _meshes := {}
static var _noise: Texture2D

var kind := ""
var parts := {}  # everything that moves by itself, by name
var wheels: Array[Node3D] = []  # front left, front right, rear left, rear right: they turn with the steering
var spins: Array[Node3D] = []
var panes := {}  # the glass
var open := {}  # 0 to 1 for each door
var hangs := {}  # 0 fast, 1 hanging, 2 gone
var dents: Array = []  # [where, which way, how deep, how wide]
var cracks := {}  # by pane: [[Vector2, how far], ..]
var crush := 0.0
var crush_at := Vector2.ZERO
var paint := Color(1, 1, 1, 0)
var lights := false
var braking := false
var goo := 0.0
var snot := 0.0
var smeared := 0.0
var wipe := 0.0  # radians
var seen_near := false
var _looks: Array[ShaderMaterial] = []
var _glasses := {}
var _insides: Array[Node3D] = []
var _wipers: Array[Node3D] = []


static func load_facts() -> Dictionary:
	if facts.is_empty():
		facts = JSON.parse_string(FileAccess.get_file_as_string("res://props/cars/cars.json"))
	return facts


static func v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func shape_of(name: String) -> Mesh:
	if _meshes.is_empty():
		_meshes = Toon._meshes_of(FILE)
	return _meshes.get(name)


func setup(which: String) -> void:
	kind = which
	load_facts()
	if _noise == null:
		_noise = Toon.room(Toon.Kind.PAINT, Color.WHITE).get_shader_parameter("noise")
	var skin := _look(PICTURES[kind][0], PICTURES[kind][1], 1.0)
	var bits := _look(BITS, null, 0.25)
	var f: Dictionary = facts[kind]
	for part: String in f:
		if part in ["wheels", "radius"]:
			continue
		var at := self as Node3D
		var hinge := _hinge(part)
		if part.begins_with("g_"):
			at = parts.get(_door_of(part), self)
			var pane := Toon.mesh(shape_of("%s_%s" % [kind, part]), _glass(part, f[part]))
			_add(at, pane)
			pane.sorting_offset = -0.5
			panes[part] = pane
			continue
		if part != "body":
			at = Node3D.new()
			at.name = part
			at.position = hinge
			at.set_meta("home", hinge)
			add_child(at)
			parts[part] = at
			if part in LOOSE:
				hangs[part] = 0
			else:
				open[part] = 0.0
		_add(at, Toon.mesh(shape_of("%s_%s" % [kind, part]), skin))
		var inside := shape_of("%s_%s_in" % [kind, part])
		if inside != null:
			var lining := Toon.mesh(inside, bits)
			_add(at, lining)
			if part != "body":
				_insides.append(lining)
	# Doors come after glass in the list, so what belongs to them moves over now.
	for part: String in panes:
		var door: Node3D = parts.get(_door_of(part))
		if door != null and panes[part].get_parent() != door:
			remove_child(panes[part])
			_add(door, panes[part])
	for i in 4:
		var turn := Node3D.new()
		turn.position = v(f.wheels[i])
		add_child(turn)
		var spin := Node3D.new()
		turn.add_child(spin)
		var tyre := Toon.mesh(shape_of(kind + "_tyre"), bits)
		spin.add_child(tyre)
		var brake := Toon.mesh(shape_of(kind + "_brake"), bits)
		turn.add_child(brake)
		if i % 2 == 0:
			tyre.rotation.y = PI
			brake.rotation.y = PI
		if i >= 2:
			spin.scale = Vector3(1.0, f.radius[1] / f.radius[0], f.radius[1] / f.radius[0])
		wheels.append(turn)
		spins.append(spin)
	_make_wipers()
	show_all()


func _look(picture: Texture2D, lamps: Texture2D, gloss: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("picture", picture)
	if lamps != null:
		m.set_shader_parameter("lamps", lamps)
	else:
		m.set_shader_parameter("lamps", _black())
	m.set_shader_parameter("noise", _noise)
	m.set_shader_parameter("gloss", gloss)
	m.set_meta("skin", lamps != null)
	_looks.append(m)
	return m


static func _black() -> Texture2D:
	var image := Image.create(4, 4, false, Image.FORMAT_RGB8)
	return ImageTexture.create_from_image(image)


func _glass(part: String, f: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GLASS
	m.set_shader_parameter("noise", _noise)
	if kind == "race" and part != "g_wind":
		m.set_shader_parameter("tint", Color(0.03, 0.03, 0.05, 0.42))
	elif part != "g_wind" and not part.begins_with("g_door"):
		m.set_shader_parameter("tint", Color(0.03, 0.04, 0.06, 0.4))
	var half := (v(f.hi) - v(f.lo)) / 2.0
	var up := v(f.up)
	var side := up.cross(v(f.out)).normalized()
	m.set_shader_parameter("half_size", Vector3(absf(side.x) * half.x + absf(side.z) * half.z, up.abs().dot(half), 0))
	_glasses[part] = m
	return m


## The mesh is drawn in the space of the whole car, wherever its hinge is.
func _add(to: Node3D, m: MeshInstance3D) -> void:
	m.position = -to.position if to != self else Vector3.ZERO
	m.extra_cull_margin = 0.4
	to.add_child(m)


func _door_of(pane: String) -> String:
	return pane.trim_prefix("g_") if pane.trim_prefix("g_") in OPENS or pane.begins_with("g_slide") else ""


func _hinge(part: String) -> Vector3:
	var f: Dictionary = facts[kind][part]
	if f is not Dictionary or part.begins_with("g_") or part == "body":
		return Vector3.ZERO
	var lo := v(f.lo)
	var hi := v(f.hi)
	var mid := (lo + hi) / 2.0
	match part:
		"door_l":
			return Vector3(lo.x + 0.06, mid.y, lo.z + 0.02)
		"door_r":
			return Vector3(hi.x - 0.06, mid.y, lo.z + 0.02)
		"back_l":
			return Vector3(lo.x + 0.03, mid.y, hi.z - 0.05)
		"back_r":
			return Vector3(hi.x - 0.03, mid.y, hi.z - 0.05)
		"bumper":
			return Vector3(hi.x - 0.2, mid.y, hi.z - 0.2)
		"wing":
			return Vector3(lo.x + 0.45, lo.y, mid.z)
		"mirror_l":
			return Vector3(hi.x, lo.y, mid.z)
		"mirror_r":
			return Vector3(lo.x, lo.y, mid.z)
		"rack":
			return Vector3(hi.x, lo.y, mid.z)
	return mid


func _make_wipers() -> void:
	var f: Dictionary = facts[kind].g_wind
	var out := v(f.out).normalized()
	out.x = 0.0
	out = out.normalized()
	var up := Vector3.RIGHT.cross(out) * -1.0
	if up.y < 0.0:
		up = -up
	var low := v(f.mid) - up * ((v(f.hi) - v(f.lo)).length() * 0.0 + absf(up.y) * (v(f.hi).y - v(f.lo).y) * 0.5 + absf(up.z) * (v(f.hi).z - v(f.lo).z) * 0.5) * 0.93
	low.x = 0.0
	var ink := Toon.mat(Color("15161b"))
	for side: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.basis = Basis(Vector3.RIGHT, out, Vector3.RIGHT.cross(out)).orthonormalized()
		arm.position = low + Vector3(side * 0.36 - 0.12, 0, 0) + out * 0.03
		var long := 0.42 if kind == "race" else 0.5
		var stick := Toon.box(Vector3(0.018, 0.014, long), ink)
		stick.position = Vector3(0, 0.012, -long / 2.0)
		arm.add_child(stick)
		var blade := Toon.box(Vector3(0.012, 0.02, long * 0.8), ink)
		blade.position = Vector3(0.014, 0.0, -long * 0.6)
		arm.add_child(blade)
		add_child(arm)
		arm.set_meta("rest", arm.basis)
		_wipers.append(arm)
	_glasses.g_wind.set_shader_parameter("wiper", Vector3(0.0, 0.5, 1.15))


# --- What changes ---------------------------------------------------------

## Everything as the numbers say, after a break or a repair.
func show_all() -> void:
	show_dents()
	for part: String in hangs:
		hang(part, hangs[part])
	for part: String in open:
		swing(part, open[part])
	show_cracks()
	show_lights(lights, braking)
	show_goo()
	for m in _looks:
		m.set_shader_parameter("paint", paint if m.get_meta("skin") else Color(1, 1, 1, 0))


func swing(door: String, to: float) -> void:
	open[door] = clampf(to, 0.0, 1.0)
	var node: Node3D = parts.get(door)
	if node == null:
		return
	if door.begins_with("slide"):
		var side := -1.0 if door.ends_with("l") else 1.0
		var home: Vector3 = node.get_meta("home")
		node.position = home + Vector3(side * 0.13 * minf(1.0, open[door] * 6.0), 0, 1.06 * open[door])
	else:
		node.rotation.y = deg_to_rad(OPENS[door]) * open[door]


func hang(part: String, how: int) -> void:
	if not parts.has(part):
		return
	hangs[part] = how
	var node: Node3D = parts[part]
	node.visible = how < 2
	node.rotation = Vector3.ZERO
	if how == 1:
		node.rotation = {"bumper": Vector3(0.05, 0.04, 0.16), "wing": Vector3(0.1, 0.12, -0.35), "mirror_l": Vector3(0.4, 0.2, 1.3),
			"mirror_r": Vector3(0.4, -0.2, -1.3), "rack": Vector3(0.02, 0.05, -0.14)}[part]


## `at` and `way` in the space of the car.
func dent(at: Vector3, way: Vector3, deep: float, wide: float) -> void:
	for d: Array in dents:
		if (d[0] as Vector3).distance_to(at) < wide * 0.5:
			d[2] = minf(0.34, d[2] + deep * 0.6)
			d[1] = ((d[1] as Vector3) * 2.0 + way).normalized()
			d[3] = maxf(d[3], wide)
			show_dents()
			return
	dents.append([at, way.normalized(), minf(deep, 0.34), wide])
	if dents.size() > DENTS:
		dents.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
		dents.resize(DENTS)
	show_dents()


func show_dents() -> void:
	var a := PackedVector4Array()
	var b := PackedVector4Array()
	for i in DENTS:
		if i < dents.size():
			var d: Array = dents[i]
			a.append(Vector4(d[0].x, d[0].y, d[0].z, d[2]))
			b.append(Vector4(d[1].x, d[1].y, d[1].z, d[3]))
		else:
			a.append(Vector4.ZERO)
			b.append(Vector4.ZERO)
	for m: ShaderMaterial in _looks + _glasses.values():
		m.set_shader_parameter("dents", a)
		m.set_shader_parameter("ways", b)
		m.set_shader_parameter("dent_count", dents.size())
		m.set_shader_parameter("crush", Vector3(crush, crush_at.y, crush_at.x))


func flatten(how: float, at := Vector2.ZERO) -> void:
	crush = how
	crush_at = at
	show_dents()
	var low := 1.0 - 0.74 * crush
	for w in wheels:
		w.rotation.z = signf(w.position.x) * 0.5 * crush
		w.scale.y = lerpf(1.0, 0.8, crush)
	for w in _wipers:
		w.visible = crush < 0.2
	for part: String in hangs:
		if hangs[part] < 2 and parts[part].get_meta("home").y > 0.7:
			parts[part].position.y = 0.12 + (parts[part].get_meta("home").y - 0.12) * low


func crack(pane: String, at: Vector2, far: float) -> void:
	if not panes.has(pane):
		return
	var all: Array = cracks.get_or_add(pane, [])
	if all.size() < 4:
		all.append([at, far])
	else:
		all[randi() % 4][1] += far * 0.4
	show_cracks()


func show_cracks() -> void:
	for pane: String in _glasses:
		var m: ShaderMaterial = _glasses[pane]
		var all: Array = cracks.get(pane, [])
		var out := PackedVector4Array()
		for i in 4:
			out.append(Vector4(all[i][0].x, all[i][0].y, all[i][1], i * 1.37 + 0.5) if i < all.size() else Vector4.ZERO)
		m.set_shader_parameter("cracks", out)
		m.set_shader_parameter("crack_count", all.size())


func show_lights(on: bool, brakes: bool) -> void:
	lights = on
	braking = brakes
	for m in _looks:
		m.set_shader_parameter("lit", Vector2(float(on), 1.0 if brakes else (0.55 if on else 0.0)))


func show_goo() -> void:
	var m: ShaderMaterial = _glasses.g_wind
	m.set_shader_parameter("goo", goo)
	m.set_shader_parameter("snot", snot)
	m.set_shader_parameter("smeared", smeared)


func turn_wipers(to: float) -> void:
	wipe = to
	for w in _wipers:
		w.basis = (w.get_meta("rest") as Basis) * Basis(Vector3.UP, lerpf(1.45, -0.75, to))


func dirty(how: float) -> void:
	for m in _looks:
		m.set_shader_parameter("dust", how)


func steer(angle: float) -> void:
	wheels[0].rotation.y = angle
	wheels[1].rotation.y = angle


## The inside of the doors only while somebody is near.
func watch(eye: Vector3) -> void:
	var near := global_position.distance_to(eye) < NEAR
	if near == seen_near:
		return
	seen_near = near
	for n in _insides:
		n.visible = near


# --- Where things are -----------------------------------------------------

func size() -> AABB:
	var f: Dictionary = facts[kind].body
	return AABB(v(f.lo), v(f.hi) - v(f.lo))


func middle_of(part: String) -> Vector3:
	var f: Dictionary = facts[kind][part]
	return (v(f.lo) + v(f.hi)) / 2.0


func radius(i: int) -> float:
	return facts[kind].radius[0 if i < 2 else 1]
