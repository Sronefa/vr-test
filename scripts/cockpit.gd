class_name Cockpit
extends Node3D
## The inside of a toy car, made for your hands: the ignition key, a gear stick, the steering
## wheel with the horn in its middle, lights, wipers, a handbrake, a glovebox, a needle for
## the battery and a mirror that shows what is behind you. In the space of the car.

const PLACES := {
	"race": {eye = Vector3(-0.34, 0.83, 0.05), hip = Vector3(-0.34, 0.225, 0.17), wheel = Vector3(-0.34, 0.62, -0.40), dash = Vector2(0.70, -0.98),
		wide = 0.76, floor = 0.17, lean = 0.42, seat = "c8322e", dark = "191b22", trim = "ff7a2e", glow = "ff8a3c"},
	"van": {eye = Vector3(-0.40, 1.62, -0.52), hip = Vector3(-0.40, 0.90, -0.44), wheel = Vector3(-0.40, 1.27, -0.94), dash = Vector2(1.33, -1.62),
		wide = 0.82, floor = 0.30, lean = 0.12, seat = "8a7a66", dark = "3a3f3c", trim = "8fb79c", glow = "ffd9a0"},
	"city": {eye = Vector3(-0.36, 1.10, 0.06), hip = Vector3(-0.36, 0.42, 0.12), wheel = Vector3(-0.36, 0.80, -0.37), dash = Vector2(0.88, -0.86),
		wide = 0.78, floor = 0.22, lean = 0.26, seat = "4a5674", dark = "20253a", trim = "2ec8c8", glow = "57e6ff"},
}
const RIM := 0.165  # metres, of the steering wheel
const TILT := 0.42  # radians the wheel leans away from you
const TURNS := 2.3  # radians either way until it stops
const HOLDS := 0.11  # metres from a thing to take it
const BED := Vector3(0.42, 0.62, 1.35)  # in the van
const BENCH := Vector3(-0.40, 0.74, 1.15)

var car: Car
var p: Dictionary
var turned := 0.0  # radians of the wheel
var gear := 1  # 0 back, 1 none, 2 forward
var brake := 0.0  # the handbrake
var glove := 0.0  # how far the glovebox is open
var curtains := 0.0
var held := ["", ""]  # by each hand
var spots := {}  # name: where, in the space of the car
var mirror: SubViewport
var _wheel := Node3D.new()
var _key := Node3D.new()
var _stick := Node3D.new()
var _lever := Node3D.new()
var _needle := Node3D.new()
var _speedo := Node3D.new()
var _flap := Node3D.new()
var _glass: MeshInstance3D
var _back_eye := Camera3D.new()
var _lamps := {}
var _drapes: Array[Node3D] = []
var _grab_from := [0.0, 0.0]
var _touch := {}
var _beat := 0


func setup(of: Car) -> void:
	car = of
	p = PLACES[car.kind]
	var fixed := Node3D.new()
	add_child(fixed)
	_build(fixed)
	if car.kind == "van":
		_furnish(fixed)
	Toon.paint(fixed)
	_moving()


static func _m(color: String) -> ShaderMaterial:
	return Toon.mat(Color(color))


func _put(to: Node3D, m: MeshInstance3D, at: Vector3, turn := Vector3.ZERO) -> MeshInstance3D:
	m.position = at
	m.rotation = turn
	to.add_child(m)
	return m


func _seat(to: Node3D, at: Vector3, lean: float) -> void:
	var cloth := _m(p.seat)
	var dark := _m(p.dark)
	var trim := _m(p.trim)
	var root := Node3D.new()
	root.position = at
	to.add_child(root)
	var low := at.y - (p.floor as float)
	_put(root, Toon.bevel(Vector3(0.48, 0.13, 0.50), cloth, 0.04), Vector3(0, -0.10, -0.10))
	for s: float in [-1.0, 1.0]:
		_put(root, Toon.bevel(Vector3(0.09, 0.17, 0.50), dark, 0.03), Vector3(s * 0.235, -0.06, -0.10))
		_put(root, Toon.bevel(Vector3(0.09, 0.44, 0.15), dark, 0.03), Vector3(s * 0.225, 0.22 * cos(lean), 0.17 + 0.26 * sin(lean)), Vector3(lean, 0, 0))
		_put(root, Toon.box(Vector3(0.014, 0.44, 0.012), trim), Vector3(s * 0.12, 0.24 * cos(lean), 0.115 + 0.24 * sin(lean)), Vector3(lean, 0, 0))
	_put(root, Toon.bevel(Vector3(0.42, 0.56, 0.12), cloth, 0.04), Vector3(0, 0.26 * cos(lean), 0.18 + 0.26 * sin(lean)), Vector3(lean, 0, 0))
	if car.kind != "race":
		_put(root, Toon.bevel(Vector3(0.26, 0.15, 0.09), dark, 0.03), Vector3(0, 0.62 * cos(lean), 0.19 + 0.60 * sin(lean)), Vector3(lean, 0, 0))
	if low > 0.2:
		_put(root, Toon.box(Vector3(0.40, low - 0.14, 0.40), dark), Vector3(0, -0.15 - (low - 0.14) / 2.0, -0.06))


func _build(root: Node3D) -> void:
	var dark := _m(p.dark)
	var black := _m("101116")
	var trim := _m(p.trim)
	var grey := _m("5b6070")
	var w: Vector3 = p.wheel
	var top: float = p.dash.x
	var far: float = p.dash.y
	var wide: float = p.wide
	var face := w.z - 0.13
	_seat(root, p.hip, p.lean)
	_seat(root, (p.hip as Vector3) * Vector3(-1, 1, 1), p.lean)
	# The dashboard, rounded toward you, with a hood over the dials.
	var line: Array[PackedVector3Array] = []
	for x: float in [-wide, wide]:
		line.append(PackedVector3Array([Vector3(x, top, far), Vector3(x, top + 0.005, face - 0.06), Vector3(x, top - 0.02, face - 0.01), Vector3(x, top - 0.07, face + 0.015),
			Vector3(x, top - 0.15, face), Vector3(x, top - 0.24, face - 0.05), Vector3(x, top - 0.30, face - 0.14), Vector3(x, top - 0.28, far)]))
	_put(root, Toon.loft(line, dark), Vector3.ZERO)
	_put(root, Toon.box(Vector3(wide * 2.0 - 0.02, 0.012, 0.012), trim), Vector3(0, top - 0.085, face + 0.016))
	for x: float in [-wide, wide]:  # the ends of it
		_put(root, Toon.box(Vector3(0.02, 0.27, face - far - 0.05), dark), Vector3(x, top - 0.145, (face + far) / 2.0 - 0.02))
	_put(root, Toon.bevel(Vector3(0.44, 0.10, 0.12), black, 0.03), Vector3(w.x, top + 0.035, face - 0.05))
	# Dials: charge on the left, speed on the right.
	for s: float in [-1.0, 1.0]:
		var at := Vector3(w.x + s * 0.095, top + 0.035, face + 0.014)
		_put(root, Toon.cylinder(0.047, 0.008, _m("e9ecf2")), at, Vector3(PI / 2.0, 0, 0))
		_put(root, Toon.cylinder(0.043, 0.010, black), at, Vector3(PI / 2.0, 0, 0))
		for i in 7:
			var a := lerpf(-2.2, 2.2, i / 6.0)
			var c: String = "ff4a3c" if s < 0.0 and i == 0 or s > 0.0 and i == 6 else p.glow
			_put(root, Toon.box(Vector3(0.004, 0.011, 0.012), _m(c)), at + Vector3(sin(a), cos(a), 0) * 0.035, Vector3(0, 0, -a))
	# Vents, a little radio, and a shelf between the seats.
	for x: float in [-wide + 0.10, 0.0, wide - 0.10]:
		for i in 3:
			_put(root, Toon.box(Vector3(0.11, 0.007, 0.012), black), Vector3(x, top - 0.035 - 0.017 * i, face + 0.004))
	_put(root, Toon.bevel(Vector3(0.20, 0.065, 0.02), black, 0.01), Vector3(0.0, top - 0.145, face + 0.008))
	_put(root, Toon.box(Vector3(0.09, 0.022, 0.024), _m(p.glow)), Vector3(-0.03, top - 0.14, face + 0.008))
	var floor_y: float = p.floor
	var tunnel := w.y - 0.20
	var back: float = p.hip.z + 0.16
	var shelf := Toon.bevel(Vector3(0.20, tunnel - floor_y, back - face + 0.02), dark, 0.03)
	_put(root, shelf, Vector3(0, (tunnel + floor_y) / 2.0, (back + face) / 2.0 - 0.02))
	spots.gear = Vector3(0.0, tunnel + 0.13, (face + back) / 2.0 - 0.12)
	spots.brake = Vector3(0.0, tunnel + 0.07, (face + back) / 2.0 + 0.12)
	_put(root, Toon.box(Vector3(0.11, 0.008, 0.20), black), Vector3(0, tunnel + 0.003, spots.gear.z))
	for i in 3:
		if i == 0 and car.kind == "race":
			continue
		_put(root, Toon.box(Vector3(0.022, 0.004, 0.006), _m("f2f4f8" if i != 0 else "ff5a4c")), Vector3(0.042, tunnel + 0.009, spots.gear.z + 0.07 - 0.07 * i))
	# A tub around your legs, or you would see the floor of the house go by.
	var deep := minf(face - 0.22, w.z - 0.34)
	var end: float = {"race": 0.62, "van": 2.45, "city": 1.55}[car.kind]
	var broad := 0.87 if car.kind == "race" else 0.92
	_put(root, Toon.box(Vector3(broad * 2.0, 0.03, end - deep), dark), Vector3(0, floor_y - 0.01, (end + deep) / 2.0))
	_put(root, Toon.box(Vector3(broad * 2.0, top - 0.24 - floor_y, 0.03), dark), Vector3(0, (top - 0.24 + floor_y) / 2.0, deep))
	for s: float in [-1.0, 1.0]:
		_put(root, Toon.box(Vector3(0.03, 0.2, end - deep), dark), Vector3(s * broad, floor_y + 0.09, (end + deep) / 2.0))
	if car.kind == "race":
		_put(root, Toon.box(Vector3(broad * 2.0, 0.62, 0.03), dark), Vector3(0, floor_y + 0.30, end))
	else:
		if car.kind == "city":
			_put(root, Toon.box(Vector3(broad * 2.0, 0.80, 0.03), dark), Vector3(0, floor_y + 0.39, end - 0.04))
		for i: int in [2, 3]:
			var at := CarModel.v(CarModel.facts[car.kind].wheels[i])
			var r: float = car.model.radius(i)
			_put(root, Toon.bevel(Vector3(0.36, at.y + r + 0.12 - floor_y, r * 2.0 + 0.2), dark, 0.04), Vector3(signf(at.x) * (absf(at.x) - 0.03), (at.y + r + 0.12 + floor_y) / 2.0, at.z))
	# Pedals.
	for i in 2:
		_put(root, Toon.bevel(Vector3(0.07, 0.10, 0.02), grey, 0.008), Vector3(w.x - 0.07 + 0.14 * i, floor_y + 0.12, minf(face - 0.12, w.z - 0.24)), Vector3(-0.6, 0, 0))
	spots.pedal = Vector3(w.x + 0.07, floor_y + 0.14, minf(face - 0.10, w.z - 0.22))
	spots.key = Vector3(w.x + 0.23, top - 0.125, face + 0.03)
	_put(root, Toon.cylinder(0.022, 0.03, grey), spots.key - Vector3(0, 0, 0.02), Vector3(PI / 2.0, 0, 0))
	spots.lights = Vector3(w.x - 0.23, top - 0.125, face + 0.02)
	spots.wipers = Vector3(w.x + 0.23, top - 0.195, face + 0.01)
	spots.glove = Vector3(0.40, top - 0.16, face + 0.02)
	spots.horn = w
	spots.wheel = w
	spots.door = Vector3(-wide - 0.02 if car.kind != "race" else -0.70, w.y - 0.06, p.hip.z - 0.30)
	spots.boost = Vector3(w.x + 0.115, top - 0.19, face + 0.01)
	_put(root, Toon.bevel(Vector3(0.03, 0.03, 0.10), _m("d8dce6"), 0.008), spots.door)
	spots.pocket = spots.glove + Vector3(0, -0.01, -0.09)
	if car.kind == "race":
		# A cage, because it was built to crash.
		var bar := _m("30333d")
		for s: float in [-1.0, 1.0]:
			_put(root, Toon.cord(PackedVector3Array([Vector3(s * 0.62, 0.2, 0.52), Vector3(s * 0.60, 0.72, 0.50), Vector3(s * 0.50, 0.985, 0.40), Vector3(s * 0.46, 1.0, 0.0), Vector3(s * 0.50, 0.95, -0.36)]), 0.016, bar), Vector3.ZERO)
		_put(root, Toon.cord(PackedVector3Array([Vector3(-0.49, 0.985, 0.40), Vector3(0.49, 0.985, 0.40)]), 0.016, bar), Vector3.ZERO)
		_put(root, Toon.cord(PackedVector3Array([Vector3(-0.6, 0.35, 0.51), Vector3(0.49, 0.97, 0.41)]), 0.014, bar), Vector3.ZERO)
	# The mirror's shell.
	spots.mirror = _mirror_at()
	var small := 0.78 if car.kind == "race" else 1.0
	_put(root, Toon.bevel(Vector3(0.26 * small, 0.085 * small, 0.022), black, 0.01), spots.mirror, Vector3(0.0, _mirror_turn(), 0))


func _mirror_at() -> Vector3:
	var e: Vector3 = p.eye
	return Vector3(0.0, e.y + {"race": 0.105, "van": 0.16, "city": 0.075}[car.kind], e.z - {"race": 0.46, "van": 0.62, "city": 0.40}[car.kind])


func _mirror_turn() -> float:
	return -0.35


func _moving() -> void:
	var w: Vector3 = p.wheel
	var black := _m("14151b")
	var trim := _m(p.trim)
	add_child(_wheel)
	_wheel.position = w
	_wheel.basis = Basis(Vector3.RIGHT, -TILT)
	var ring := TorusMesh.new()
	ring.inner_radius = RIM - 0.014
	ring.outer_radius = RIM + 0.014
	ring.rings = 28
	ring.ring_segments = 8
	var hub := Node3D.new()
	hub.name = "Turn"
	_wheel.add_child(hub)
	_put(hub, Toon.mesh(ring, black), Vector3.ZERO, Vector3(PI / 2.0, 0, 0))
	for a: float in [0.0, PI, -PI / 2.0]:
		_put(hub, Toon.box(Vector3(RIM, 0.026, 0.012), _m("4b5060")), Vector3(cos(a), sin(a), 0) * RIM * 0.5, Vector3(0, 0, a))
	_put(hub, Toon.cylinder(0.052, 0.03, black), Vector3(0, 0, 0.004), Vector3(PI / 2.0, 0, 0))
	_put(hub, Toon.cylinder(0.022, 0.034, trim), Vector3(0, 0, 0.004), Vector3(PI / 2.0, 0, 0))
	_put(hub, Toon.box(Vector3(0.03, 0.03, 0.031), trim), Vector3(0, RIM, 0))
	Toon.paint(hub)
	_put(self, Toon.cylinder(0.022, 0.20, black), w - _wheel.basis.z * 0.11, Vector3(PI / 2.0 - TILT, 0, 0))
	add_child(_key)
	_key.position = spots.key
	_put(_key, Toon.box(Vector3(0.010, 0.036, 0.03), _m("d8dce6")), Vector3(0, 0, 0.016))
	_put(_key, Toon.cord(PackedVector3Array([Vector3(0, -0.01, 0.03), Vector3(0.008, -0.05, 0.032), Vector3(0.004, -0.085, 0.03)]), 0.003, _m("8b8f9c")), Vector3.ZERO)
	_put(_key, Toon.ball(0.017, trim), Vector3(0.004, -0.098, 0.03))
	add_child(_stick)
	_stick.position = spots.gear - Vector3(0, 0.13, 0)
	_put(_stick, Toon.cylinder(0.009, 0.12, _m("b9bfcc")), Vector3(0, 0.06, 0))
	_put(_stick, Toon.ball(0.028, trim), Vector3(0, 0.13, 0))
	add_child(_lever)
	_lever.position = spots.brake + Vector3(0, -0.05, 0.10)
	_put(_lever, Toon.bevel(Vector3(0.03, 0.03, 0.20), black, 0.01), Vector3(0, 0.012, -0.10))
	_put(_lever, Toon.cylinder(0.011, 0.02, _m("ff4a3c")), Vector3(0, 0.012, -0.21), Vector3(PI / 2.0, 0, 0))
	for n: Array in [[_needle, -1.0], [_speedo, 1.0]]:
		add_child(n[0])
		n[0].position = Vector3(w.x + n[1] * 0.095, p.dash.x + 0.035, w.z - 0.13 + 0.021)
		_put(n[0], Toon.box(Vector3(0.005, 0.034, 0.003), _m("ff4a3c")), Vector3(0, 0.014, 0))
	add_child(_flap)
	_flap.position = spots.glove - Vector3(0, 0.05, 0)
	_put(_flap, Toon.bevel(Vector3(0.30, 0.10, 0.016), _m(p.dark).duplicate(), 0.006), Vector3(0, 0.05, 0))
	_put(_flap, Toon.box(Vector3(0.05, 0.012, 0.022), trim), Vector3(0, 0.085, 0.004))
	for s: Array in [["lights", "57b8ff"], ["wipers", "e9ecf2"], ["boost", "ff4a3c"]]:
		var look := DenGear.glow(Color(s[1]))
		_lamps[s[0]] = look
		var b := _put(self, Toon.cylinder(0.017, 0.02, look), spots[s[0]], Vector3(PI / 2.0, 0, 0))
		b.name = s[0].capitalize()
	get_node("Boost").visible = false
	# What the mirror shows is drawn small and only now and then.
	mirror = SubViewport.new()
	mirror.size = Vector2i(224, 72)
	mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	mirror.msaa_3d = Viewport.MSAA_DISABLED
	add_child(mirror)
	mirror.add_child(_back_eye)
	_back_eye.fov = 30.0
	_back_eye.near = 0.05
	_back_eye.far = 120.0 * Kitchen.K
	_back_eye.cull_mask = Layers.BLURRED
	var pane := QuadMesh.new()
	pane.size = Vector2(0.235, 0.072) * (0.78 if car.kind == "race" else 1.0)
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.albedo_texture = mirror.get_texture()
	shine.uv1_scale = Vector3(-1, 1, 1)  # it is a mirror
	shine.albedo_color = Color(0.92, 0.95, 1.0)
	_glass = _put(self, Toon.mesh(pane, shine), spots.mirror + Vector3(sin(_mirror_turn()), 0, cos(_mirror_turn())) * 0.013, Vector3(0, _mirror_turn(), 0))
	if car.kind == "van":
		_hang_curtains()
	show_things()


# --- The van ---------------------------------------------------------------

## What makes a home of it: a matchbox bed, a tiny lamp, a photo, a hook, a box for things.
func _furnish(root: Node3D) -> void:
	var wood := _m("b98a5c")
	var blanket := _m("d8655a")
	var low: float = p.floor
	_put(root, Toon.bevel(Vector3(0.66, 0.24, 1.75), wood, 0.02), Vector3(BED.x, low + 0.13, BED.z))
	_put(root, Toon.bevel(Vector3(0.60, 0.10, 1.70), _m("efe6d6"), 0.04), Vector3(BED.x, low + 0.29, BED.z))
	_put(root, Toon.bevel(Vector3(0.63, 0.09, 1.10), blanket, 0.04), Vector3(BED.x, low + 0.325, BED.z - 0.26))
	for i in 3:
		_put(root, Toon.box(Vector3(0.635, 0.094, 0.05), _m("f2c14e")), Vector3(BED.x, low + 0.326, BED.z - 0.62 + 0.30 * i))
	_put(root, Toon.bevel(Vector3(0.44, 0.10, 0.26), _m("f7f3ea"), 0.04), Vector3(BED.x, low + 0.38, BED.z + 0.62))
	# A bench along the other side, a box under it, and a rug.
	_put(root, Toon.bevel(Vector3(0.42, 0.10, 1.5), _m(p.seat), 0.04), Vector3(BENCH.x - 0.12, low + 0.37, BENCH.z + 0.15))
	_put(root, Toon.box(Vector3(0.38, 0.32, 1.46), wood), Vector3(BENCH.x - 0.12, low + 0.16, BENCH.z + 0.15))
	_put(root, Toon.box(Vector3(0.30, 0.012, 1.5), _m("7d5a8c")), Vector3(-0.09, low + 0.035, BED.z))
	for i in 5:
		_put(root, Toon.box(Vector3(0.302, 0.013, 0.03), _m("e9c46a")), Vector3(-0.09, low + 0.036, BED.z - 0.6 + 0.3 * i))
	# Fairy lights under the roof, a photo of two people, a bag hook.
	var string := PackedVector3Array()
	for i in 13:
		string.append(Vector3(0.70, 1.80 + 0.03 * cos(i * PI), 0.35 + 0.14 * i))
	_put(root, Toon.cord(string, 0.004, _m("2c2f3a")), Vector3.ZERO)
	_put(root, Toon.box(Vector3(0.012, 0.17, 0.13), _m("f7f3ea")), Vector3(-0.775, 1.36, 1.25))
	_put(root, Toon.box(Vector3(0.014, 0.12, 0.10), _m("86b8d8")), Vector3(-0.774, 1.37, 1.25))
	for z: float in [1.225, 1.275]:
		_put(root, Toon.ball(0.018, _m("ffd9c0")), Vector3(-0.768, 1.375, z))
		_put(root, Toon.box(Vector3(0.008, 0.045, 0.034), _m("e0405a" if z < 1.25 else "4d7cff")), Vector3(-0.768, 1.335, z))
	spots.hook = Vector3(-0.72, 1.62, 0.62)
	_put(root, Toon.cord(PackedVector3Array([spots.hook + Vector3(-0.05, 0.05, 0), spots.hook + Vector3(0, 0.03, 0), spots.hook, spots.hook + Vector3(0.03, -0.02, 0), spots.hook + Vector3(0.05, 0.01, 0)]), 0.007, _m("d8dce6")), Vector3.ZERO)
	spots.lamp = Vector3(0.66, 1.42, 2.05)
	_put(root, Toon.cylinder(0.03, 0.02, _m("8b8f9c")), spots.lamp - Vector3(0, 0.07, 0))
	spots.curtain = Vector3(0.66, 1.52, 0.66)
	spots.slide = Vector3(-0.74, 1.12, 0.30)
	_put(root, Toon.bevel(Vector3(0.03, 0.03, 0.12), _m("d8dce6"), 0.008), spots.slide)


func _hang_curtains() -> void:
	var glow := DenGear.glow(Color("ffdf9e"))
	_lamps.lamp = glow
	_put(self, Toon.ball(0.045, glow), spots.lamp)
	for i in 6:
		_put(self, Toon.ball(0.013, glow), Vector3(0.70, 1.765, 0.42 + 0.28 * i))
	for part: String in ["g_slide_l", "g_slide_r", "g_rear_l", "g_rear_r", "g_back_l", "g_back_r"]:
		var f: Dictionary = CarModel.facts.van[part]
		var lo := CarModel.v(f.lo)
		var hi := CarModel.v(f.hi)
		var node := Node3D.new()
		node.set_meta("part", part)
		var back := part.begins_with("g_back")
		var long := (hi.x - lo.x if back else hi.z - lo.z) + 0.07
		var tall := hi.y - lo.y + 0.09
		var rings: Array[PackedVector3Array] = []
		for r in 2:
			var ring := PackedVector3Array()
			for n in 25:
				var t := n / 24.0
				ring.append(Vector3((t - 0.5) * long, -tall * r, 0.014 * sin(t * TAU * 6.0) * (0.6 + 0.4 * r)))
			for n in range(24, -1, -1):
				ring.append(ring[n] + Vector3(0, 0, 0.004))
			rings.append(ring)
		var cloth := Toon.loft(rings, _m("b5524a"))
		cloth.name = "Cloth"
		node.add_child(cloth)
		var mid := (lo + hi) / 2.0
		if back:
			node.position = Vector3(mid.x, hi.y + 0.04, lo.z - 0.05)
		else:
			node.position = Vector3(signf(mid.x) * (absf(mid.x) - 0.075), hi.y + 0.04, mid.z)
			node.rotation.y = PI / 2.0
		_put(node, Toon.cylinder(0.006, long, _m("8b8f9c")), Vector3(0, 0.004, 0), Vector3(0, 0, PI / 2.0))
		add_child(node)
		_drapes.append(node)


## The one that she moves aside, 0 to 1. See VanScenes.
func part_curtain(part: String, by: float) -> void:
	for d in _drapes:
		if d.get_meta("part") == part:
			(d.get_node("Cloth") as Node3D).scale.x = maxf(0.12, curtains * (1.0 - by))
			(d.get_node("Cloth") as Node3D).position.x = by * 0.3


# --- Every moment ----------------------------------------------------------

func show_things() -> void:
	scale.y = car.low()  # all of it goes down with the roof
	position.y = 0.12 * (1.0 - scale.y)
	(_wheel.get_node("Turn") as Node3D).rotation.z = turned
	_stick.rotation.x = -0.5 * (gear - 1)
	_lever.rotation.x = 0.75 * brake
	_flap.rotation.x = 1.5 * glove
	_key.rotation.z = -0.9 if car.on else 0.0
	_needle.rotation.z = lerpf(2.2, -2.2, car.charge if car.on else 0.0)
	_speedo.rotation.z = lerpf(2.2, -2.2, clampf(car.speed() / Car.KINDS[car.kind].fast, 0.0, 1.0))
	(_lamps.lights as StandardMaterial3D).albedo_color = Color("57b8ff") if car.lights else Color("2c3a4c")
	(_lamps.wipers as StandardMaterial3D).albedo_color = Color("e9ecf2") if car.wiping else Color("5b6070")
	get_node("Boost").visible = car.extras.get("boost", false)
	for d in _drapes:
		(d.get_node("Cloth") as Node3D).scale.x = lerpf(0.12, 1.0, curtains)
		(d.get_node("Cloth") as Node3D).position.x = lerpf(-0.45, 0.0, curtains) * ((d.get_child(1) as MeshInstance3D).mesh.get_aabb().size.y)
	if _lamps.has("lamp"):
		(_lamps.lamp as StandardMaterial3D).albedo_color = Color("ffdf9e") if car.charge > 0.0 and car.cosy else Color("6e6258")


## Looks behind the car, for the mirror.
func look_back(yes: bool) -> void:
	_beat += 1
	if not yes:
		mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	_back_eye.global_transform = Transform3D(Basis.looking_at(car.global_basis.z.lerp(Vector3(car.global_basis.z.x, 0, car.global_basis.z.z).normalized(), 0.5) + Vector3(0, 0.10, 0)), car.to_global(Vector3(0, car.model.size().size.y + 0.15, 1.2)))
	mirror.render_target_update_mode = SubViewport.UPDATE_ONCE if _beat % 4 == 0 else SubViewport.UPDATE_DISABLED


## How far your eyes may move from where they belong, in metres.
func room() -> AABB:
	match car.place:
		"wreck": return AABB(Vector3(-0.25, -0.05, -0.2), Vector3(0.5, 0.07, 0.4))
		"bed": return AABB(Vector3(-0.22, -0.18, -0.9), Vector3(0.40, 0.75, 1.2))
		"bench": return AABB(Vector3(-0.8, -0.5, -0.30), Vector3(1.5, 0.75, 0.55))
	match car.kind:
		"race": return AABB(Vector3(-0.09, -0.35, -0.28), Vector3(0.42, 0.40, 0.42))
		"van": return AABB(Vector3(-0.18, -0.5, -0.32), Vector3(0.75, 0.66, 0.55))
	return AABB(Vector3(-0.10, -0.4, -0.28), Vector3(0.55, 0.47, 0.45))


## The angle at which `at` is around the steering wheel.
func _angle(at: Vector3) -> float:
	var q := _wheel.global_transform.affine_inverse() * at
	return atan2(q.y, q.x)


func _on_rim(at: Vector3, reach: float) -> bool:
	var q := _wheel.global_transform.affine_inverse() * at
	return absf(Vector2(q.x, q.y).length() - RIM) < reach and absf(q.z) < reach


## What a hand would take here, or "".
func nearest(at: Vector3, reach := HOLDS) -> String:
	var here := car.global_transform.affine_inverse() * at
	if _on_rim(at, 0.075 if reach == HOLDS else reach) and car.place == "front":
		return "wheel"
	var best := ""
	var far := reach
	for s: String in (["gear", "brake", "key", "glove", "door"] if car.place == "front" else ["curtain", "slide"]):
		var d := here.distance_to(spots[s])
		if d < far:
			far = d
			best = s
	return best


## Takes hold. True if the hand is busy with this now.
func take(h: Hand) -> bool:
	if car.place == "wreck":
		return false
	var what := nearest(h.global_position, 0.34 if car._p.flat else HOLDS)
	if what == "":
		return false
	held[h.index] = what
	h.buzz(0.4, 0.04)
	match what:
		"wheel":
			_grab_from[h.index] = _angle(h.global_position)
		"key":
			car.turn_key()
		"glove":
			glove = 0.0 if glove > 0.5 else 1.0
			car.click(h.global_position, 1.2)
		"curtain":
			curtains = 0.0 if curtains > 0.5 else 1.0
			car.say_sound("cloth", h.global_position, -4.0, 0.9)
			car.told_curtains()
		"door", "slide":
			car.leave_by_hand()
	show_things()
	return true


func let_go(h: Hand) -> void:
	held[h.index] = ""


func steers() -> bool:
	return "wheel" in held


func tick(dt: float, hands: Array[Hand]) -> void:
	var by := 0.0
	var on_it := 0
	for h in hands:
		var what: String = held[h.index]
		if what != "" and not h.gripping:
			let_go(h)
			continue
		var here := car.global_transform.affine_inverse() * h.global_position
		match what:
			"wheel":
				var now := _angle(h.global_position)
				by += angle_difference(_grab_from[h.index], now)
				_grab_from[h.index] = now
				on_it += 1
				if not _on_rim(h.global_position, 0.30):
					let_go(h)  # your hand has slipped off
			"gear":
				if car._p.flat:
					continue
				var to := clampf((spots.gear.z - here.z) / 0.07, -1.0, 1.0)
				var want := 2 if to > 0.45 else (0 if to < -0.45 else 1)
				if want == 0 and car.kind == "race":
					want = 1
				shift(want, h)
			"brake":
				if car._p.flat:
					continue
				brake = clampf((here.y - spots.brake.y + 0.02) / 0.12, 0.0, 1.0)
	if on_it > 0:
		turned = clampf(turned + by / on_it, -TURNS, TURNS)
	elif not car._p.flat:
		# Rolling, the wheels straighten by themselves.
		turned = move_toward(turned, 0.0, dt * minf(3.0, car.speed() * 0.5))
	if "brake" not in held and not car._p.flat and brake < 0.8:
		brake = move_toward(brake, 0.0, dt * 5.0)
	_buttons(hands)
	show_things()


func shift(to: int, h: Hand = null) -> void:
	if to == gear:
		return
	gear = to
	car.click(car.to_global(spots.gear), 0.8)
	if h != null:
		h.buzz(0.6, 0.05)


## What only needs a touch: the lights, the wipers, the horn.
func _buttons(hands: Array[Hand]) -> void:
	if car.place != "front":
		return
	for b: String in ["lights", "wipers", "horn", "boost"]:
		if b == "boost" and not car.extras.get("boost", false):
			continue
		var by: Hand = null
		for h in hands:
			if held[h.index] != "" or h.item != null:
				continue
			if h.global_position.distance_to(car.to_global(spots[b])) < (0.055 if b != "horn" else 0.06) and not car._p.flat:
				by = h
		var was: bool = _touch.get(b, false)
		_touch[b] = by != null
		if by == null or b != "horn" and was:
			continue
		by.buzz(0.5, 0.04)
		press(b)


func press(b: String) -> void:
	match b:
		"lights":
			car.lights = not car.lights
			car.click(car.to_global(spots.lights), 1.5)
			car.show_lamps()
		"wipers":
			car.wiping = not car.wiping
			car.click(car.to_global(spots.wipers), 1.5)
		"horn":
			car.horn()
		"boost":
			car.boost()
	show_things()
