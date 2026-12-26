class_name Gear
extends RefCounted
## Plastic things of your size: what stands in the dollhouse from the nineties, and what
## your printer makes. Fronts face -Z. Each is one mesh per colour.

const GREY := "d3cddb"
const DARK := "57516c"
const INK := "2f2b3d"
const PINK := "ff5c9a"
const BEIGE := "ece4d2"
const FLAT := Vector3(PI / 2.0, 0, 0)  # a cylinder that points to the front
const ACROSS := Vector3(0, 0, PI / 2.0)


static func _m(color: String, line := 0.0) -> ShaderMaterial:
	return Toon.mat(Color(color), line)


static func _glow(color: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color)
	return m


static func _add(to: Node3D, part: MeshInstance3D, at: Vector3, turn := Vector3.ZERO) -> void:
	part.position = at
	part.rotation = turn
	to.add_child(part)


## A box with round corners seen from above, and a soft edge at the top and the bottom.
static func shell(size: Vector3, corner: float, cut: float, material: Material, top := 1.0) -> MeshInstance3D:
	var half := Vector2(size.x, size.z) / 2.0
	var h := size.y / 2.0
	var rings: Array[PackedVector3Array] = []
	for r: Array in [[-h, 0.0], [-h, cut], [-h + cut, 0.0], [h - cut, 0.0], [h, cut], [h, 0.0]]:
		var middle := rings.is_empty() or rings.size() == 5
		var wide := half * (top if r[0] > 0.0 else 1.0)
		var ring := Toon.slab(wide - Vector2.ONE * r[1], maxf(corner - r[1], cut * 0.3), Vector3(0, r[0], 0), 4)
		if middle:
			for i in ring.size():
				ring[i] = Vector3(ring[i].x * 0.02, r[0], ring[i].z * 0.02)
		rings.append(ring)
	return Toon.loft(rings, material)


## A round button or knob with a rim.
static func knob(radius: float, tall: float, material: Material) -> MeshInstance3D:
	return Toon.lathe(PackedVector2Array([Vector2(radius, 0.0), Vector2(radius, tall * 0.6), Vector2(radius * 0.78, tall), Vector2(radius * 0.02, tall * 0.92)]), material, 14)


static func screw(to: Node3D, at: Vector3, turn := Vector3.ZERO) -> void:
	var holder := Node3D.new()
	holder.position = at
	holder.rotation = turn
	to.add_child(holder)
	_add(holder, Toon.cylinder(0.008, 0.004, _m("8d87a0")), Vector3.ZERO)
	for i in 2:
		_add(holder, Toon.box(Vector3(0.011, 0.002, 0.002), _m(INK)), Vector3(0, 0.002, 0), Vector3(0, i * PI / 2.0 + 0.4, 0))


## A flap over the game, two sockets and a lamp that still burns.
static func console() -> MeshInstance3D:
	var out := MeshInstance3D.new()
	_add(out, shell(Vector3(0.44, 0.07, 0.34), 0.03, 0.012, _m(GREY, 0.008)), Vector3(0, 0.018, 0))
	_add(out, shell(Vector3(0.425, 0.04, 0.325), 0.025, 0.006, _m(DARK, 0.008)), Vector3(0, -0.035, 0))
	for x: float in [-0.17, 0.17]:
		for z: float in [-0.12, 0.12]:
			_add(out, Toon.cylinder(0.018, 0.01, _m(INK)), Vector3(x, -0.058, z))
	# The game stands in its slot.
	_add(out, shell(Vector3(0.24, 0.014, 0.12), 0.015, 0.004, _m("bdb6c9", 0.005)), Vector3(-0.03, 0.057, 0.0))
	_add(out, Toon.box(Vector3(0.17, 0.006, 0.03), _m(INK)), Vector3(-0.03, 0.064, 0.0))
	_add(out, shell(Vector3(0.15, 0.05, 0.022), 0.006, 0.003, _m("6e6785", 0.005)), Vector3(-0.03, 0.085, 0.0))
	_add(out, Toon.box(Vector3(0.11, 0.03, 0.002), _m("ffd166")), Vector3(-0.03, 0.09, -0.012))
	_add(out, Toon.box(Vector3(0.11, 0.012, 0.002), _m(PINK)), Vector3(-0.03, 0.084, -0.0125))
	# Warm air comes out at the back.
	for i in 7:
		_add(out, Toon.box(Vector3(0.018, 0.004, 0.06), _m(DARK)), Vector3(-0.15 + 0.05 * i, 0.053, 0.115))
	# Power and reset, with a stripe in three colours between them.
	for b: Array in [[-0.165, PINK], [-0.115, "8a84a0"]]:
		_add(out, shell(Vector3(0.042, 0.016, 0.028), 0.008, 0.004, _m(b[1], 0.003)), Vector3(b[0], 0.06, -0.125))
	for i in 3:
		_add(out, Toon.box(Vector3(0.012, 0.003, 0.05), _m(["5c8bff", "ffd166", PINK][i])), Vector3(0.12 + 0.016 * i, 0.053, -0.11), Vector3(0, 0.35, 0))
	for x: float in [-0.08, 0.03]:
		_add(out, Toon.lathe(PackedVector2Array([Vector2(0.024, 0.0), Vector2(0.024, 0.008), Vector2(0.017, 0.008), Vector2(0.016, 0.002)]), _m("a69fb8", 0.003), 16), Vector3(x, 0.018, -0.168), -FLAT)
		_add(out, Toon.cylinder(0.017, 0.002, _m(INK)), Vector3(x, 0.018, -0.171), FLAT)
		for i in 5:
			var a := PI * i / 4.0
			_add(out, Toon.cylinder(0.002, 0.005, _m("ffd98a")), Vector3(x + 0.01 * cos(a), 0.015 + 0.01 * sin(a), -0.172), FLAT)
	_add(out, Toon.ball(0.01, _glow("ff3a4a")), Vector3(0.17, 0.02, -0.17))
	# Dust in the seam and a scratch.
	_add(out, Toon.box(Vector3(0.09, 0.002, 0.003), _m("f4f0f8")), Vector3(0.12, 0.054, 0.03), Vector3(0, 0.7, 0))
	Toon.fuse(out)
	return out


## Gone a little yellow. One sticker says it is hers.
static func tower() -> MeshInstance3D:
	var out := MeshInstance3D.new()
	_add(out, shell(Vector3(0.2, 0.40, 0.35), 0.012, 0.008, _m(BEIGE, 0.008)), Vector3(0, 0.01, 0.005))
	_add(out, shell(Vector3(0.205, 0.024, 0.36), 0.012, 0.004, _m("b8ad98", 0.006)), Vector3(0, -0.2, 0))
	# The front is a separate piece.
	_add(out, shell(Vector3(0.19, 0.016, 0.385), 0.012, 0.005, _m("f6efdf", 0.005)), Vector3(0, 0.012, -0.175), FLAT)
	_add(out, Toon.box(Vector3(0.15, 0.036, 0.006), _m("d8cdb6")), Vector3(0, 0.16, -0.185))
	_add(out, Toon.box(Vector3(0.14, 0.003, 0.002), _m(INK)), Vector3(0, 0.158, -0.189))
	_add(out, Toon.box(Vector3(0.022, 0.008, 0.006), _m("b8ad98")), Vector3(0.055, 0.148, -0.189))
	_add(out, Toon.box(Vector3(0.12, 0.03, 0.006), _m("d8cdb6")), Vector3(-0.012, 0.105, -0.185))
	_add(out, Toon.box(Vector3(0.095, 0.006, 0.002), _m(INK)), Vector3(-0.015, 0.108, -0.189))
	_add(out, Toon.box(Vector3(0.014, 0.01, 0.006), _m("5c8bff")), Vector3(0.036, 0.097, -0.189))
	_add(out, knob(0.02, 0.012, _m("b8ad98", 0.003)), Vector3(0.05, 0.03, -0.183), -FLAT)
	_add(out, knob(0.009, 0.01, _m("8a8070", 0.002)), Vector3(0.05, -0.012, -0.183), -FLAT)
	_add(out, Toon.ball(0.007, _glow("5cff8a")), Vector3(0.018, 0.034, -0.185))
	_add(out, Toon.ball(0.006, _glow("ffb347")), Vector3(0.018, 0.016, -0.185))
	for i in 7:
		_add(out, Toon.box(Vector3(0.13, 0.006, 0.004), _m("8a8070")), Vector3(0, -0.06 - 0.016 * i, -0.184))
	# A heart that peels at one corner.
	for s: float in [-1.0, 1.0]:
		_add(out, Toon.cylinder(0.014, 0.003, _m("ff7fae")), Vector3(-0.05 + s * 0.0095, 0.034, -0.185), FLAT)
	_add(out, Toon.box(Vector3(0.0275, 0.0275, 0.003), _m("ff7fae")), Vector3(-0.05, 0.0235, -0.185), Vector3(0, 0, PI / 4.0))
	# Slots in the side, and screws in the back.
	for i in 6:
		_add(out, Toon.box(Vector3(0.003, 0.012, 0.1), _m("a89d88")), Vector3(0.1, 0.12 - 0.022 * i, 0.05))
		_add(out, Toon.box(Vector3(0.003, 0.012, 0.1), _m("a89d88")), Vector3(-0.1, 0.12 - 0.022 * i, 0.05))
	_add(out, Toon.cylinder(0.05, 0.004, _m(INK)), Vector3(0, 0.1, 0.18), FLAT)
	for i in 3:
		_add(out, Toon.mesh(Item._ring(0.012 + 0.015 * i, 0.002), _m("b8ad98")), Vector3(0, 0.1, 0.183), FLAT)
	for i in 4:
		_add(out, Toon.box(Vector3(0.12, 0.01, 0.003), _m("c9d3e0")), Vector3(-0.01, 0.0 - 0.03 * i, 0.181))
		screw(out, Vector3(0.07, 0.0 - 0.03 * i, 0.182), FLAT)
	Toon.fuse(out)
	return out


static func game_pad() -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var grey := _m(GREY, 0.006)
	# One smooth outline with two grips.
	var rings: Array[PackedVector3Array] = []
	for r: Array in [[-0.022, 0.05], [-0.022, 0.86], [-0.008, 1.0], [0.012, 1.0], [0.025, 0.88], [0.027, 0.04]]:
		var ring := PackedVector3Array()
		for i in 28:
			var a := -TAU * i / 28.0
			var x := cos(a)
			var z := sin(a)
			var grip := smoothstep(0.35, 0.85, absf(x)) * smoothstep(-0.1, 0.8, z)
			ring.append(Vector3((signf(x) * pow(absf(x), 0.75) * 0.145) * r[1], r[0] - 0.012 * grip, (signf(z) * pow(absf(z), 0.7) * 0.055 + 0.055 * grip) * r[1]))
		rings.append(ring)
	_add(out, Toon.loft(rings, grey), Vector3.ZERO)
	# Cross, four buttons, two slanted ones, and the shoulders.
	_add(out, Toon.cylinder(0.04, 0.004, _m("b4adc2")), Vector3(-0.085, 0.026, -0.005))
	for size: Vector3 in [Vector3(0.06, 0.016, 0.02), Vector3(0.02, 0.016, 0.06)]:
		_add(out, shell(size, 0.004, 0.003, _m(INK, 0.003)), Vector3(-0.085, 0.034, -0.005))
	_add(out, Toon.cylinder(0.044, 0.004, _m("b4adc2")), Vector3(0.085, 0.026, -0.005))
	for i in 4:
		var a := i * PI / 2.0
		_add(out, knob(0.012, 0.013, _m([PINK, "ffd166", "5fd08a", "5c8bff"][i], 0.003)), Vector3(0.085 + 0.025 * cos(a), 0.027, -0.005 + 0.025 * sin(a)))
	for x: float in [-0.016, 0.016]:
		_add(out, shell(Vector3(0.022, 0.008, 0.009), 0.004, 0.002, _m(DARK)), Vector3(x, 0.03, 0.005), Vector3(0, 0.5, 0))
	for x: float in [-0.085, 0.085]:
		_add(out, shell(Vector3(0.07, 0.018, 0.02), 0.008, 0.004, _m(DARK, 0.003)), Vector3(x, 0.006, -0.05))
	_add(out, Toon.cord(PackedVector3Array([Vector3(0, 0, -0.05), Vector3(0.0, 0.0, -0.075), Vector3(0.012, -0.004, -0.095), Vector3(0.035, -0.01, -0.1)]), 0.006, _m(INK, 0.002)), Vector3.ZERO)
	screw(out, Vector3(-0.03, -0.023, 0.01), Vector3(PI, 0, 0))
	screw(out, Vector3(0.03, -0.023, 0.01), Vector3(PI, 0, 0))
	Toon.fuse(out)
	return out


static func mouse() -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var rings: Array[PackedVector3Array] = []
	for r: Array in [[-0.022, 0.05], [-0.022, 0.95], [-0.012, 1.0], [0.004, 0.93], [0.017, 0.7], [0.0225, 0.35], [0.0235, 0.03]]:
		var ring := PackedVector3Array()
		for p in Toon.circle(1.0, 0.0, 20):
			ring.append(Vector3(p.x * 0.04 * r[1], r[0] + (0.004 * p.z * r[1] if r[0] > 0.0 else 0.0), p.z * 0.06 * r[1]))
		rings.append(ring)
	_add(out, Toon.loft(rings, _m("cfc9d8", 0.005)), Vector3.ZERO)
	_add(out, Toon.box(Vector3(0.002, 0.012, 0.045), _m(DARK)), Vector3(0, 0.014, -0.033), Vector3(-0.28, 0, 0))
	_add(out, Toon.box(Vector3(0.07, 0.003, 0.0025), _m(DARK)), Vector3(0, 0.0135, -0.008))
	_add(out, Toon.cylinder(0.011, 0.009, _m(PINK, 0.002)), Vector3(0, 0.013, -0.031), ACROSS)
	for i in 5:
		_add(out, Toon.box(Vector3(0.0095, 0.002, 0.002), _m(INK)), Vector3(0, 0.013 + 0.011 * sin(0.5 + 0.5 * i), -0.031 + 0.011 * cos(0.5 + 0.5 * i)))
	Toon.fuse(out)
	return out


## Eight grooves like a real one, and a worn spot where it always lands.
static func ball() -> MeshInstance3D:
	var out := MeshInstance3D.new()
	_add(out, Toon.ball(0.17, _m("ff8a5c", 0.008)), Vector3.ZERO)
	var seam := _m("4a2a35")
	for turn: Vector3 in [Vector3.ZERO, FLAT]:
		_add(out, Toon.mesh(Item._ring(0.1685, 0.0035), seam), Vector3.ZERO, turn)
	for s: float in [-1.0, 1.0]:
		var way := PackedVector3Array()
		for i in 33:
			var a := TAU * i / 32.0
			way.append(Vector3(s * (0.1 + 0.035 * cos(2.0 * a)), 0.13 * cos(a), 0.13 * sin(a)).normalized() * 0.1695)
		_add(out, Toon.cord(way, 0.0035, seam, 5), Vector3.ZERO)
	# Little bumps, and the valve.
	var dots := _m("e8703f")
	for i in 60:
		var y := 1.0 - 2.0 * (i + 0.5) / 60.0
		var a := i * 2.39996
		var way := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		var bump := CylinderMesh.new()
		bump.top_radius = 0.004
		bump.bottom_radius = 0.0055
		bump.height = 0.003
		bump.radial_segments = 6
		bump.rings = 1
		var m := Toon.mesh(bump, dots)
		m.basis = Basis(Quaternion(Vector3.UP, way)) if way.y > -0.99 else Basis(Vector3.RIGHT, PI)
		m.position = way * 0.1702
		out.add_child(m)
	_add(out, Toon.cylinder(0.008, 0.003, _m("fff0d8")), Vector3(0.12, 0.12, 0.0).normalized() * 0.171, Vector3(0, 0, -PI / 4.0))
	Toon.fuse(out)
	return out


# --- From the printer -----------------------------------------------------

## The lines a printer leaves, all around something `size` large.
static func layers(to: Node3D, size: Vector3, at: Vector3, count: int, color: String, turn := Vector3.ZERO) -> void:
	for i in count:
		var y := size.y * ((i + 0.5) / count - 0.5)
		_add(to, Toon.box(Vector3(size.x + 0.0025, size.y / count * 0.22, size.z + 0.0025), _m(color)), at + Basis.from_euler(turn) * Vector3(0, y, 0), turn)


## The claw comes on by itself, see Gadgets.
static func gun() -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var mint := _m("6fd0c0", 0.006)
	_add(out, shell(Vector3(0.05, 0.07, 0.2), 0.012, 0.01, mint), Vector3.ZERO)
	layers(out, Vector3(0.05, 0.046, 0.18), Vector3.ZERO, 6, "58b5a6")
	_add(out, shell(Vector3(0.036, 0.13, 0.05), 0.012, 0.008, mint), Vector3(0, -0.08, 0.05), Vector3(0.25, 0, 0))
	for i in 5:  # rubber where you hold it
		_add(out, Toon.box(Vector3(0.041, 0.01, 0.054), _m(INK)), Vector3(0, -0.055 - 0.018 * i, 0.045 - 0.0045 * i), Vector3(0.25, 0, 0))
	_add(out, Toon.cord(PackedVector3Array([Vector3(0, -0.03, 0.015), Vector3(0, -0.065, 0.005), Vector3(0, -0.075, -0.02), Vector3(0, -0.06, -0.045), Vector3(0, -0.03, -0.05)]), 0.006, mint), Vector3.ZERO)
	_add(out, Toon.cord(PackedVector3Array([Vector3(0, -0.03, -0.012), Vector3(0, -0.045, -0.02), Vector3(0, -0.06, -0.016)]), 0.005, _m("e0405a", 0.002)), Vector3.ZERO)
	_add(out, Toon.lathe(PackedVector2Array([Vector2(0.026, 0.0), Vector2(0.026, 0.02), Vector2(0.021, 0.026), Vector2(0.021, 0.115), Vector2(0.027, 0.12), Vector2(0.027, 0.14), Vector2(0.016, 0.14), Vector2(0.015, 0.11)]), mint, 16), Vector3(0, 0.01, -0.09), -FLAT)
	# The reel: thread between two discs with holes, and a crank.
	for x: float in [-0.045, 0.045]:
		_add(out, Toon.cylinder(0.07, 0.01, mint), Vector3(x, 0.05, 0.03), ACROSS)
		for i in 5:
			var a := i * TAU / 5.0
			_add(out, Toon.cylinder(0.013, 0.0115, _m("2f6b66")), Vector3(x, 0.05 + 0.044 * cos(a), 0.03 + 0.044 * sin(a)), ACROSS)
	for i in 6:
		_add(out, Toon.mesh(Item._ring(0.049, 0.0075), _m("e0405a" if i % 2 else "c22f4a")), Vector3(-0.034 + 0.0136 * i, 0.05, 0.03), ACROSS)
	_add(out, Toon.cord(PackedVector3Array([Vector3(0.05, 0.05, 0.03), Vector3(0.066, 0.05, 0.03), Vector3(0.068, 0.078, 0.05), Vector3(0.085, 0.08, 0.052)]), 0.006, _m("c9d3e0", 0.002)), Vector3.ZERO)
	_add(out, Toon.ball(0.011, _m("ffd166", 0.002)), Vector3(0.09, 0.08, 0.052))
	_add(out, Toon.cord(PackedVector3Array([Vector3(0, 0.1, 0.02), Vector3(0, 0.07, -0.05), Vector3(0, 0.036, -0.1), Vector3(0, 0.014, -0.2)]), 0.004, _m("e0405a")), Vector3.ZERO)
	Toon.fuse(out)
	return out


## Packed cloth in a case, two straps with buckles, and the handle you pull.
static func pack() -> MeshInstance3D:
	var out := MeshInstance3D.new()
	_add(out, shell(Vector3(0.25, 0.09, 0.3), 0.045, 0.026, _m("ff8a5c", 0.008)), Vector3.ZERO, FLAT)
	for s: float in [-1.0, 1.0]:
		var strap := _m("4a3a4e", 0.003)
		_add(out, shell(Vector3(0.03, 0.1, 0.305), 0.01, 0.006, strap), Vector3(s * 0.075, 0, 0), FLAT)
		_add(out, shell(Vector3(0.044, 0.012, 0.034), 0.006, 0.003, _m("c9d3e0", 0.003)), Vector3(s * 0.075, 0.03, -0.053), FLAT)
		_add(out, Toon.box(Vector3(0.022, 0.012, 0.004), _m(INK)), Vector3(s * 0.075, 0.03, -0.0605))
		_add(out, Toon.box(Vector3(0.026, 0.05, 0.004), strap), Vector3(s * 0.075, -0.03, -0.0545), Vector3(0.12, 0, s * 0.06))
		# Loops for your arms.
		_add(out, Toon.cord(PackedVector3Array([Vector3(s * 0.075, 0.12, 0.045), Vector3(s * 0.085, 0.1, 0.085), Vector3(s * 0.095, 0.0, 0.1), Vector3(s * 0.09, -0.09, 0.08), Vector3(s * 0.08, -0.12, 0.045)]), 0.011, strap), Vector3.ZERO)
	# Stitches along the flap, where a bit of cloth sticks out.
	_add(out, shell(Vector3(0.19, 0.012, 0.085), 0.02, 0.005, _m("ffa27a", 0.004)), Vector3(0, 0.085, -0.045), FLAT)
	for i in 9:
		_add(out, Toon.box(Vector3(0.011, 0.003, 0.002), _m("fff3dc")), Vector3(-0.076 + 0.019 * i, 0.052, -0.0525))
	for i in 3:
		_add(out, Toon.ball(0.016 - 0.003 * i, _m("fff3dc", 0.003)), Vector3(-0.02 + 0.02 * i, 0.04, -0.048))
	_add(out, Toon.mesh(Item._ring(0.02, 0.005), _m("e0405a", 0.003)), Vector3(0.0, -0.065, -0.058), FLAT)
	_add(out, Toon.cord(PackedVector3Array([Vector3(0, -0.045, -0.056), Vector3(0.004, -0.02, -0.056), Vector3(0, 0.03, -0.05)]), 0.004, _m("e0405a")), Vector3.ZERO)
	_add(out, shell(Vector3(0.05, 0.004, 0.03), 0.004, 0.001, _m("fff3dc")), Vector3(0, -0.112, -0.046), FLAT)
	Toon.fuse(out)
	return out


## A work glove with stitched seams and a strap. The suckers sit on the palm.
static func glove(side: float) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var orange := _m("ff8a5c", 0.005)
	var light := _m("fff3dc", 0.004)
	_add(out, shell(Vector3(0.105, 0.05, 0.12), 0.03, 0.018, orange), Vector3(0, 0, 0.02))
	for i in 4:
		var x := -0.037 + 0.0245 * i
		var long := [0.066, 0.08, 0.076, 0.058][i] as float
		_add(out, Toon.cord(PackedVector3Array([Vector3(x * 0.95, 0, -0.03), Vector3(x, 0.002, -0.035 - long * 0.5), Vector3(x * 1.05, -0.004, -0.035 - long)]), 0.0135, orange, 8), Vector3.ZERO)
		_add(out, Toon.ball(0.0135, light), Vector3(x * 1.05, -0.004, -0.035 - long))
		_add(out, shell(Vector3(0.018, 0.012, 0.024), 0.005, 0.004, _m("4a3a4e")), Vector3(x, 0.022, -0.022))
	_add(out, Toon.cord(PackedVector3Array([Vector3(side * 0.045, -0.004, 0.035), Vector3(side * 0.068, -0.008, 0.005), Vector3(side * 0.073, -0.01, -0.025)]), 0.014, orange, 8), Vector3.ZERO)
	_add(out, Toon.ball(0.014, light), Vector3(side * 0.073, -0.01, -0.025))
	_add(out, Toon.lathe(PackedVector2Array([Vector2(0.046, 0.0), Vector2(0.05, 0.035), Vector2(0.056, 0.05), Vector2(0.048, 0.055), Vector2(0.042, 0.03)]), light, 18), Vector3(0, 0, 0.07), FLAT)
	_add(out, Toon.mesh(Item._ring(0.0495, 0.006), _m("4a3a4e", 0.002)), Vector3(0, 0, 0.085), FLAT)
	_add(out, shell(Vector3(0.022, 0.008, 0.016), 0.004, 0.002, _m("c9d3e0", 0.002)), Vector3(0, 0.054, 0.085))
	for i in 7:
		_add(out, Toon.box(Vector3(0.0025, 0.002, 0.008), light), Vector3(-0.036 + 0.012 * i, 0.0255, 0.045))
	Toon.fuse(out)
	return out


# --- First aid ------------------------------------------------------------

## A roll of gauze with a red seam, a clip, and an end that comes loose and frays.
static func gauze() -> MeshInstance3D:
	const R := 0.1
	const TALL := 0.075  # half of it
	var out := MeshInstance3D.new()
	var cloth := _m("fff4e2", 0.004)
	var fold := _m("d3b59c")
	var seam := _m("e8566f")
	_add(out, Toon.lathe(PackedVector2Array([
		Vector2(0.026, -TALL + 0.012), Vector2(0.03, -TALL), Vector2(R - 0.006, -TALL), Vector2(R, -TALL + 0.006),
		Vector2(R, TALL - 0.006), Vector2(R - 0.006, TALL), Vector2(0.03, TALL), Vector2(0.026, TALL - 0.012), Vector2(0.026, -TALL + 0.012)]), cloth, 32), Vector3.ZERO)
	_add(out, Toon.cylinder(0.026, TALL * 2.0 - 0.03, _m("b98f7a")), Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		var wound := PackedVector3Array()
		for i in 73:
			var a := TAU * i / 18.0
			wound.append(Vector3(cos(a), 0, sin(a)) * lerpf(0.036, R - 0.004, i / 72.0) + Vector3(0, side * TALL, 0))
		_add(out, Toon.cord(wound, 0.0017, fold, 4), Vector3.ZERO)
	# The loose end leaves the roll straight on, then curls outward.
	var way := PackedVector2Array()
	for i in 9:
		way.append(Vector2.from_angle(-0.9 + 0.1125 * i) * (R + 0.0025))
	for i in 10:
		var t := (i + 1) / 10.0
		way.append(Vector2(R + 0.0025 + 0.035 * t * t + 0.012 * sin(t * 5.0) * t, 0.115 * t))
	_add(out, _strip(way, -TALL, TALL, 0.0022, cloth), Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		var band := TALL - 0.016
		_add(out, _strip(way, side * band - 0.0035, side * band + 0.0035, 0.0032, seam), Vector3.ZERO)
		_add(out, Toon.lathe(PackedVector2Array([Vector2(R + 0.0008, side * band - 0.0035), Vector2(R + 0.0008, side * band + 0.0035)]), seam, 32), Vector3.ZERO)
	# The weave, only hinted at.
	var weave := _m("ecd8c2")
	for i in 5:
		var y := -0.04 + 0.02 * i
		_add(out, Toon.lathe(PackedVector2Array([Vector2(R + 0.0006, y - 0.0007), Vector2(R + 0.0006, y + 0.0007)]), weave, 32), Vector3.ZERO)
	for i in 32:
		var a := TAU * i / 32.0
		_add(out, Toon.box(Vector3(0.0016, TALL * 2.0 - 0.042, 0.0014), weave), Vector3(cos(a), 0, sin(a)) * (R + 0.0002), Vector3(0, PI / 2.0 - a, 0))
	# Threads where it was torn off.
	var last := way[-1]
	for i in 7:
		var y := lerpf(-TALL + 0.008, TALL - 0.008, i / 6.0)
		var long := 0.012 + 0.014 * absf(sin(i * 2.3))
		_add(out, Toon.cord(PackedVector3Array([Vector3(last.x, y, last.y - 0.002), Vector3(last.x + 0.004, y + 0.004 * sin(i * 1.7), last.y + long * 0.6), Vector3(last.x + 0.012 * sin(i * 3.1), y + 0.009 * sin(i * 1.7), last.y + long)]), 0.0013, cloth, 4), Vector3.ZERO)
	# The clip that should have held it, and the red cross.
	var around := func(a: float, off: float) -> Vector3: return Vector3(cos(a), 0, sin(a)) * (R + off)
	var steel := _m("c9d3e0", 0.002)
	_add(out, shell(Vector3(0.026, 0.006, 0.05), 0.006, 0.002, steel), around.call(-1.15, 0.001), Vector3(PI / 2.0, 0, 0) + Vector3(0, PI / 2.0 + 1.15, 0))
	for y: float in [-0.018, 0.018]:
		_add(out, Toon.box(Vector3(0.018, 0.004, 0.003), _m(INK)), around.call(-1.15, 0.0068) + Vector3(0, y, 0), Vector3(0, PI / 2.0 + 1.15, 0))
	for size: Vector3 in [Vector3(0.018, 0.056, 0.006), Vector3(0.056, 0.018, 0.006)]:
		_add(out, Toon.box(size, seam), around.call(-2.6, -0.001), Vector3(0, PI / 2.0 + 2.6, 0))
	Toon.fuse(out)
	return out


## Cloth standing on its edge along `way`, seen from above.
static func _strip(way: PackedVector2Array, from: float, to: float, thick: float, material: Material) -> MeshInstance3D:
	var rings: Array[PackedVector3Array] = []
	for i in range(-1, way.size() + 1):
		var at := clampi(i, 0, way.size() - 1)
		var ahead := (way[mini(at + 1, way.size() - 1)] - way[maxi(at - 1, 0)]).normalized()
		var off := Vector2(ahead.y, -ahead.x) * thick / 2.0 * (1.0 if i == at else 0.01)
		var ring := PackedVector3Array()
		for c: Array in [[1.0, from], [1.0, to], [-1.0, to], [-1.0, from]]:
			var p: Vector2 = way[at] + off * c[0]
			ring.append(Vector3(p.x, c[1], p.y))
		rings.append(ring)
	return Toon.loft(rings, material)
