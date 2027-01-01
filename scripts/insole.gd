class_name Insole
extends Node3D
## The insole of her everyday boot, and everything that is used to make you a part of it: the
## boot, needle and thread, tweezers, scissors and clippers, the lamp, and the teeth in their
## row. What happens with them is in enthralled.gd. The node itself is the top of the insole:
## its toes point along -Z, and the boot stands around it. Lengths are in metres unless they
## say layout units.

const TOP := 0.67  # layout units from the floor to the top of it, in the boot
const TIPS := -2.6  # layout units, where the tips of her toes end up
const THREAD := Color("3a0f16")
const STEEL := Color("d5dceb")
const RED := Color("8c1220")
const MEAT := Color("a5202f")
const PALE_MOULD := Color("c9d3c0")
const DARK_MOULD := Color("46523c")

var boot: MeshInstance3D
var pad := Node3D.new()
var seams := Node3D.new()  # all stitches that hold you
var tufts := Node3D.new()
var print_: Node3D  # your back, when it has stayed behind
var face: Node3D  # what is left of you in the end
var lamp: MeshInstance3D
var needle := Node3D.new()
var thread: MeshInstance3D
var tweezers := Node3D.new()
var scissors := Node3D.new()
var clippers := Node3D.new()
var row := Node3D.new()  # of your teeth
var fluff := Node3D.new()
var loose := Node3D.new()  # whatever a scene puts there for a while
var _jaws: Array[Node3D] = []


func _init() -> void:
	_build_pad()
	for n: Node3D in [pad, seams, tufts]:
		add_child(n)
	boot = Toon.thing("boot")
	boot.scale *= Kitchen.K
	boot.position.y = -TOP * Kitchen.K
	add_child(boot)
	_build_needle()
	_build_tools()
	for n: Node3D in [needle, tweezers, scissors, clippers, row, fluff, loose]:
		n.top_level = true
		add_child(n)
	lamp = Toon.cylinder(1.5 * Kitchen.K, 0.06, _shine(Color("fff6df")))
	lamp.top_level = true
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lamp)
	var shade := Toon.lathe(PackedVector2Array([Vector2(1.62, -0.1), Vector2(1.55, 0.25), Vector2(0.9, 0.95), Vector2(0.25, 1.2), Vector2(0.01, 1.22)]), Toon.mat(Color("46506e"), 0.0))
	shade.scale = Vector3.ONE * Kitchen.K
	lamp.add_child(shade)
	put_away()


static func _shine(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	return m


## Every tool out of sight.
func put_away() -> void:
	for n: Node3D in [needle, tweezers, scissors, clippers, lamp]:
		n.visible = false
	if thread != null:
		thread.visible = false


# --- The insole -----------------------------------------------------------

## Its outline, as wide as the boot is inside. In layout units.
static func outline(share := 1.0) -> PackedVector3Array:
	var zs: Array = Shoe.INSIDE.boot.z
	var ring := PackedVector3Array()
	var mid := Vector3(0, 0, -0.1)
	for side: float in [1.0, -1.0]:
		for n in 15:
			var t := n / 14.0
			var z := lerpf(zs[0], zs[-1], 0.5 - 0.5 * cos(PI * (t if side > 0.0 else 1.0 - t)))
			var i := 0
			while i < zs.size() - 2 and z > zs[i + 1]:
				i += 1
			var wide: Array = Shoe.INSIDE.boot["right" if side > 0.0 else "left"]
			var x := lerpf(wide[i], wide[i + 1], inverse_lerp(zs[i], zs[i + 1], z)) * sqrt(maxf(0.0, 1.0 - pow(absf(2.0 * t - 1.0), 7.0)))
			ring.append(mid + (Vector3(side * maxf(x, 0.02), 0, z) - mid) * share)
	return ring


func _build_pad() -> void:
	var foam := Toon.room(Toon.Kind.CLOTH, Color("c9a98b"), Color("8d6a55"))
	var edge := Toon.room(Toon.Kind.CLOTH, Color("6d5148"))
	var k := Kitchen.K
	var rings: Array[PackedVector3Array] = []
	for share: float in [1.0, 0.55, 0.02]:
		rings.append(outline(share))
	var top := Toon.loft(rings, foam)
	var sides: Array[PackedVector3Array] = [_lower(outline(1.0), 0.05), outline(1.0)]
	for m: MeshInstance3D in [top, Toon.loft(sides, edge)]:
		m.scale = Vector3.ONE * k
		pad.add_child(m)
	# Where her foot has stood for years: the ball, the heel and five toes, dark and shiny.
	var worn := Toon.mat(Color("a4826c"), 0.0)
	var spots := [[Vector2(0.06, -1.2), Vector2(0.72, 0.62)], [Vector2(0.05, 1.45), Vector2(0.52, 0.66)], [Vector2(0.42, 0.1), Vector2(0.2, 0.9)],
		[Vector2(-0.38, -2.2), Vector2(0.2, 0.27)], [Vector2(-0.05, -2.24), Vector2(0.13, 0.19)], [Vector2(0.2, -2.14), Vector2(0.12, 0.18)], [Vector2(0.43, -1.98), Vector2(0.11, 0.17)], [Vector2(0.63, -1.78), Vector2(0.1, 0.15)]]
	for s: Array in spots:
		pad.add_child(_stain(s[0] * k, s[1] * k, worn, 0.004))


func _lower(ring: PackedVector3Array, by: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in ring:
		out.append(p - Vector3(0, by, 0))
	return out


## A flat patch on it, `high` above it.
func _stain(at: Vector2, half: Vector2, look: Material, high := 0.003) -> MeshInstance3D:
	var m := Toon.ball(1.0, look)
	m.scale = Vector3(half.x, high, half.y)
	m.position = Vector3(at.x, 0, at.y)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


## Your back on the leather, in your own shape. `eyes` is where your head lay, in here.
func leave_back(eyes: Vector3) -> void:
	if print_ == null:
		print_ = Node3D.new()
		var raw := Toon.mat(MEAT, 0.0, Color("c96a5c"), 0.05)
		for s: Array in [[Vector2(0, 0.02), Vector2(0.1, 0.13)], [Vector2(0, 0.47), Vector2(0.19, 0.3)], [Vector2(0, 0.8), Vector2(0.18, 0.15)], [Vector2(0.27, 0.5), Vector2(0.06, 0.34)], [Vector2(-0.27, 0.5), Vector2(0.06, 0.34)],
				[Vector2(0.1, 1.15), Vector2(0.075, 0.38)], [Vector2(-0.1, 1.15), Vector2(0.075, 0.38)]]:
			print_.add_child(_stain(s[0], s[1], raw, 0.014))
		add_child(print_)
	print_.position = Vector3(eyes.x, 0, eyes.z)
	print_.scale = Vector3(0.85, 1.0, 0.68)
	print_.visible = true


## A face that she has walked flat, and it smiles.
func flat_face(eyes: Vector3) -> void:
	if face != null:
		return
	face = Node3D.new()
	var skin := Toon.mat(Color("e9c3ae"), 0.0)
	var dark := Toon.mat(Color("4a1c22"), 0.0)
	face.add_child(_stain(Vector2.ZERO, Vector2(0.24, 0.27), skin, 0.02))
	face.add_child(_stain(Vector2(0, 0.62), Vector2(0.42, 0.4), skin, 0.014))
	for side: float in [-1.0, 1.0]:
		face.add_child(_stain(Vector2(0.09 * side, -0.04), Vector2(0.045, 0.016), dark, 0.026))
		face.add_child(_stain(Vector2(0.46 * side, 0.75), Vector2(0.07, 0.42), skin, 0.012))
	var smile := PackedVector3Array()
	for n in 11:
		var a := lerpf(-1.1, 1.1, n / 10.0)
		smile.append(Vector3(0.15 * sin(a), 0.02, 0.04 + 0.1 * cos(a)))
	face.add_child(Toon.cord(smile, 0.011, dark))
	for n in 14:
		var a := TAU * n / 14.0
		var from := Vector3(0.235 * sin(a), 0.014, 0.265 * cos(a))
		face.add_child(Toon.cord(PackedVector3Array([from, from * 1.07 + Vector3(0, 0.014, 0), from * 1.16]), 0.006, Toon.mat(THREAD)))
	face.position = Vector3(eyes.x, 0, eyes.z)
	add_child(face)


# --- Needle and thread ----------------------------------------------------

const NEEDLE := 1.6
const THICK := 0.011


func _build_needle() -> void:
	var steel := Toon.room(Toon.Kind.METAL, STEEL)
	# Its tip is the middle of it, and it goes up from there.
	var point := Toon.cylinder(0.0006, 0.16, steel, THICK)
	point.position.y = 0.08
	var shaft := Toon.cylinder(THICK, NEEDLE - 0.28, steel, THICK * 1.15)
	shaft.position.y = 0.16 + (NEEDLE - 0.28) / 2.0
	needle.add_child(point)
	needle.add_child(shaft)
	for side: float in [-1.0, 1.0]:
		var half := Toon.cylinder(0.004, 0.13, steel)
		half.position = Vector3(0.01 * side, NEEDLE - 0.06, 0)
		needle.add_child(half)
	var wet := Toon.cylinder(THICK * 1.06, 0.55, Toon.mat(RED, 0.0))
	wet.name = "Wet"
	wet.position.y = 0.44
	needle.add_child(wet)


## Red as far as it has been in you.
func needle_wet(on: bool) -> void:
	needle.get_node("Wet").visible = on


## The thread, hanging from one place to another. Made anew every time, so ask only as often as it moves.
func hang_thread(from: Vector3, to: Vector3, slack: float) -> void:
	if thread != null:
		thread.queue_free()
	var points := PackedVector3Array()
	for n in 9:
		var t := n / 8.0
		points.append(from.lerp(to, t) + Vector3(0.05 * slack * sin(t * 7.0), -slack * 4.0 * t * (1.0 - t), 0.05 * slack * sin(t * 5.0)))
	thread = Toon.cord(points, 0.0065, Toon.mat(THREAD), 5)
	thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	thread.top_level = true
	add_child(thread)


## A stitch over some part of you: from one hole beside it, over it, into the other one.
func stitch(at: Vector3, side: Vector3, half: float, high: float, black := 0.0) -> Node3D:
	var out := Node3D.new()
	var here := to_local(at)
	var along := global_basis.inverse() * side
	here.y = 0.0
	var points := PackedVector3Array()
	for n in 9:
		var a := lerpf(-1.0, 1.0, n / 8.0)
		points.append(along * half * a + Vector3(0, high * sqrt(maxf(0.0, 1.0 - pow(absf(a), 2.6))) + 0.003, 0))
	out.add_child(Toon.cord(points, 0.007, Toon.mat(THREAD), 5))
	for s: float in [-1.0, 1.0]:
		var hole := Toon.ball(0.02, Toon.mat(RED.lerp(Color("1c1410"), black), 0.0))
		hole.scale = Vector3(1.1, 0.45, 1.3)
		hole.position = along * half * s * 0.86 + Vector3(0, high * 0.45, 0)
		out.add_child(hole)
	out.position = here
	seams.add_child(out)
	return out


func unpick() -> void:
	for s in seams.get_children():
		s.queue_free()


# --- Mould ----------------------------------------------------------------

## `much` from 0 to 1, from the edges of it inward. Nothing of it ever gets near your face.
func grow(much: float, eyes: Vector3) -> void:
	for t in tufts.get_children():
		t.queue_free()
	if much <= 0.0:
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var pale := Toon.mat(PALE_MOULD, 0.0)
	var dark := Toon.mat(DARK_MOULD, 0.0)
	var k := Kitchen.K
	var rim := outline(0.93)
	for n in int(90 * much):
		var from: Vector3 = rim[dice.randi() % rim.size()] * k
		var at := from * dice.randf_range(1.0 - 0.75 * much, 1.0)
		if (at - eyes).length() < 0.42:
			continue
		var size := dice.randf_range(0.02, 0.075)
		var tuft := _stain(Vector2(at.x, at.z), Vector2(size, size * dice.randf_range(0.7, 1.2)), pale if dice.randf() < 0.6 else dark, size * dice.randf_range(0.2, 0.6))
		tufts.add_child(tuft)
	# Threads of it, from the foam into your sides.
	for n in int(26 * much):
		var side := -1.0 if n % 2 == 0 else 1.0
		var z := eyes.z + dice.randf_range(0.2, 1.05)
		var a := Vector3(eyes.x + side * dice.randf_range(0.45, 0.8), 0.005, z + dice.randf_range(-0.2, 0.2))
		var b := Vector3(eyes.x + side * dice.randf_range(0.12, 0.26), dice.randf_range(0.03, 0.12), z)
		tufts.add_child(Toon.cord(PackedVector3Array([a, a.lerp(b, 0.5) + Vector3(0, 0.05, 0), b]), 0.0035, pale, 4))
	var still: Array[Node] = []
	Toon.fuse(tufts, still)


# --- Tools ----------------------------------------------------------------

func _build_tools() -> void:
	var steel := Toon.room(Toon.Kind.METAL, STEEL)
	for side: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		var tip := Toon.cylinder(0.017, 0.5, steel, 0.05)
		tip.position.y = 0.25
		var rest_ := Toon.cylinder(0.05, 4.6, steel, 0.17)
		rest_.position.y = 0.5 + 2.3
		for m: MeshInstance3D in [tip, rest_]:
			m.scale = Vector3(0.45, 1, 1)
			arm.add_child(m)
		arm.set_meta("side", side)
		tweezers.add_child(arm)
		var blade := Node3D.new()
		var edge := Toon.cylinder(0.012, 4.0, steel, 0.11)
		edge.position.y = 2.0
		edge.scale = Vector3(0.35, 1, 1)
		blade.add_child(edge)
		blade.set_meta("side", side)
		scissors.add_child(blade)
		# Two curved edges that meet, as wide as you are, and the lever above them.
		var jaw := Node3D.new()
		var lip := Toon.bevel(Vector3(1.15, 0.05, 0.5), steel, 0.02)
		lip.position = Vector3(0, 0.0, 0.25)
		var back := Toon.bevel(Vector3(1.3, 0.3, 5.5), steel, 0.08)
		back.position = Vector3(0, 0.17, 3.2)
		jaw.add_child(lip)
		jaw.add_child(back)
		jaw.scale.y = side
		clippers.add_child(jaw)
		_jaws.append(jaw)
	squeeze(0.1)


## How far apart the tips of the tweezers, or the blades of the scissors, are. In metres.
func squeeze(apart: float) -> void:
	for arm: Node3D in tweezers.get_children():
		var side: float = arm.get_meta("side")
		arm.position.x = side * (apart / 2.0 + 0.008)
		arm.rotation.z = -side * 0.05


func snip(open: float) -> void:
	for blade: Node3D in scissors.get_children():
		blade.rotation.z = -open * float(blade.get_meta("side"))


func clip(open: float) -> void:
	for n in 2:
		_jaws[n].position.y = (open * 0.5 + 0.02) * (-1.0 if n == 0 else 1.0)
		_jaws[n].rotation.x = 0.0


## One tooth with its root, a bit larger than life, so that you can see it is yours.
func tooth(back: bool, broken := false) -> Node3D:
	var out := Node3D.new()
	var white := Toon.mat(Color("f3ead8"), 0.001)
	var crown := Toon.ball(0.011, white)
	crown.scale = Vector3(1.2 if back else 0.85, 1.1, 1.15 if back else 0.6)
	out.add_child(crown)
	if not broken:
		for side: float in ([-1.0, 1.0] if back else [0.0]):
			var root := Toon.cylinder(0.006, 0.024, Toon.mat(Color("d9b08a"), 0.001), 0.0015)
			root.position = Vector3(0.006 * side, 0.02, 0)
			root.rotation.z = -0.2 * side
			out.add_child(root)
	var gum := Toon.ball(0.008, Toon.mat(RED, 0.0))
	gum.scale = Vector3(1.3, 0.6, 1.0)
	gum.position.y = 0.009
	out.add_child(gum)
	return out


## Sock fluff, dust and hair, as much as `size`.
func wad(size: float, seed_: int) -> Node3D:
	var out := Node3D.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_
	var greys := [Color("8d8791"), Color("6f6a78"), Color("a39a94"), Color("5b5563")]
	for n in 6:
		var b := Toon.ball(size * dice.randf_range(0.35, 0.6), Toon.mat(greys[dice.randi() % 4], 0.0))
		b.position = Vector3(dice.randf_range(-1, 1), dice.randf_range(-0.5, 0.6), dice.randf_range(-1, 1)) * size * 0.5
		out.add_child(b)
	for n in 5:
		var line := PackedVector3Array()
		for i in 6:
			line.append(Vector3(dice.randf_range(-1, 1), dice.randf_range(-0.6, 1.0), dice.randf_range(-1, 1)) * size * 0.9)
		out.add_child(Toon.cord(line, 0.003, Toon.mat(Color("2c2433") if n % 2 == 0 else Color("b9b2bd")), 4))
	return out


## One of your ribs.
func rib() -> Node3D:
	var out := Node3D.new()
	var bone := PackedVector3Array()
	for n in 9:
		var a := lerpf(0.2, 2.6, n / 8.0)
		bone.append(Vector3(0.13 * cos(a), 0.1 * sin(a), 0.02 * sin(a * 2.0)))
	out.add_child(Toon.cord(bone, 0.011, Toon.mat(Color("efe2cb"), 0.0015)))
	for end: Vector3 in [bone[0], bone[-1]]:
		var red := Toon.ball(0.017, Toon.mat(MEAT, 0.0))
		red.position = end
		out.add_child(red)
	return out
