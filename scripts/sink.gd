class_name Sink
extends Node3D
## The kitchen sink. There is always water in it, but its sides are steep and slippery: out
## of it lead only the chain of the plug and the dirty plates. When she does the dishes, the
## tap opens on whoever is below it. In layout units, from the middle of its opening.

const AT := Vector3(-20, 18, -23.6)
const HOLE := Vector2(6.6, 3.3)  # half of the opening in the worktop
const FLOOR := -4.0
const DRAIN := Vector3(1.6, FLOOR, 0.4)
const JET := Vector3(0, 0, -1.0)
const JET_WIDE := 0.34
const PLATES := Vector3(-4.3, FLOOR, 0.5)
const PLATE := 1.75  # radius
const PILE := 4.1
const CHAIN := Vector3(3.6, 0, -2.95)
const LOW := 0.13  # how deep the water always is
const FULL := 1.2  # metres: up to your chest
const WARNING := 2.5  # seconds from the squeak of the tap to the water
const RUNS := 6.0
const EMPTIES := 22.0
const SLIDE := 6.0  # metres a second, down its side

var running := -1.0  # seconds since she reached for the tap, or -1
var level := LOW
var _hit := 0.0
var _told := {}
var _clock := 0.0
var _water: MeshInstance3D
var _jet: MeshInstance3D
var _foam := Node3D.new()


func settle() -> void:
	running = -1.0
	level = LOW
	_told.clear()


func wash() -> void:
	if running < 0.0:
		running = 0.0


## In the basin, also while still sliding down.
static func holds(p: Vector3) -> bool:
	var at := p / Kitchen.K - AT
	return absf(at.x) < HOLE.x and absf(at.z) < HOLE.y and at.y > FLOOR - 0.3 and at.y < 0.05


static func water_spots() -> Array:
	return [(AT + Vector3(-1.6, FLOOR + LOW + 0.1, 1.2)) * Kitchen.K, (AT + Vector3(4.2, FLOOR + LOW + 0.1, 1.4)) * Kitchen.K]


func surface() -> float:
	return (AT.y + FLOOR + level) * Kitchen.K


func wet(p: Vector3) -> bool:
	return holds(p) and p.y < surface() + 0.05


func slick_at(p: Vector3) -> float:
	return 0.6 if holds(p) and p.y < (AT.y + FLOOR + 0.5) * Kitchen.K else 0.0


## Water that runs out pulls you along to the drain.
func wind(p: Vector3) -> Vector3:
	if not wet(p) or level <= LOW + 0.03 or pours():
		return Vector3.ZERO
	var way := (AT + DRAIN) * Kitchen.K - p
	way.y = 0.0
	return way.limit_length(1.3)


func pours() -> bool:
	return running >= WARNING and running < WARNING + RUNS


func tap() -> Vector3:
	return (AT + Vector3(0, 7.2, -4.2)) * Kitchen.K


func tick(dt: float, player: Player, sfx: Sfx) -> void:
	_clock += dt
	_hit -= dt
	var before := running
	if running >= 0.0:
		running += dt
		if before < 0.1 and running >= 0.1:
			sfx.play("creak", tap(), 2.0, 1.7)
		if running > WARNING + RUNS:
			running = -1.0
	var on := pours()
	var full := maxf(FULL / Kitchen.K, LOW + 0.1)
	level = move_toward(level, full if on else LOW, dt * (full - LOW) / (RUNS * 0.8 if on else EMPTIES))
	_show(on)
	var p := player.global_position
	if on and fmod(running, 0.22) < dt:
		sfx.play("squelch", (AT + JET + Vector3(0, FLOOR, 0)) * Kitchen.K, 3.0, randf_range(0.5, 0.7))
	if player.held or not holds(p):
		return
	if player.velocity.y < -SLIDE:
		player.velocity.y = -SLIDE  # you slide more than you fall
	if player.is_on_floor():
		if running >= 0.0 and not on:
			_tell(player, "tap", "The tap squeaks. Get out from under it!")
		else:
			_tell(player, "in", "Steep, wet steel. Only the chain and the plates lead out.")
	var off := p / Kitchen.K - AT - JET
	if on and _hit <= 0.0 and Vector2(off.x, off.z).length() < JET_WIDE + 0.1:
		_hit = 0.9
		for h in player.hands:
			h.let_go()
			h.buzz(1.0, 0.4)
		player.health.damage(BodyHealth.Part.THORAX, 16.0, "the dishes")
		player.health.damage(BodyHealth.Part.HEAD, 7.0, "the dishes")
		if not player.health.dead:
			player.knock_down()
			var way := Vector3(off.x, 0, off.z).normalized() if Vector2(off.x, off.z).length() > 0.02 else Vector3.BACK
			player.velocity = way * 5.0


func _tell(player: Player, what: String, text: String) -> void:
	if not _told.has(what):
		_told[what] = true
		player.hinted.emit(text)


func _show(on: bool) -> void:
	if not is_visible_in_tree():
		return
	_water.position.y = (FLOOR + level) * Kitchen.K
	_foam.position.y = _water.position.y
	_foam.rotation.y = 0.04 * sin(_clock * 0.5)
	_jet.visible = on
	if on:
		var wide := 1.0 + 0.06 * sin(_clock * 31.0)
		_jet.scale = Vector3(wide, 1.0, wide) * Kitchen.K


## The worktop and the cupboard have a hole for it.
func build(k: Kitchen, top: Material, front: Material) -> void:
	position = AT * Kitchen.K
	k._halves[Kitchen.KITCHEN].add_child(self)
	var a := AT.x - HOLE.x
	var b := AT.x + HOLE.x
	var back := AT.z - HOLE.y
	var near := AT.z + HOLE.y
	# From x, from z, to x, to z, underside, height.
	for part: Array in [[-40, near, 0, -18, 2.2, 14.8, front], [-40, -30, a, near, 2.2, 14.8, front], [b, -30, 0, near, 2.2, 14.8, front],
			[a, -30, b, back, 2.2, 14.8, front], [a, back, b, near, 2.2, AT.y + FLOOR - 2.7, front],
			[-40, near, 20, -18, 17, 1, top], [-40, -30, 20, back, 17, 1, top], [-40, back, a, near, 17, 1, top], [b, back, 20, near, 17, 1, top]]:
		var size := Vector3(part[2] - part[0], part[5], part[3] - part[1])
		var base := Vector3((part[0] + part[2]) / 2.0, part[4], (part[1] + part[3]) / 2.0)
		k.big(base, size, null)
		k.deco(Toon.box(size, part[6]), base + Vector3(0, size.y / 2.0, 0))
	var steel := Toon.room(Toon.Kind.METAL, Color("b9c6d8"))
	var bright := Toon.room(Toon.Kind.METAL, Color("e4ecf6"))
	var dark := Toon.room(Toon.Kind.METAL, Color("2f3547"))
	var rings: Array[PackedVector3Array] = []
	for r: Array in [[0.55, 0.0, 0.9], [0.5, 0.14, 0.9], [0.1, 0.17, 0.7], [-0.02, 0.08, 0.6], [-0.35, FLOOR + 0.9, 0.7], [-0.55, FLOOR + 0.3, 0.8], [-1.0, FLOOR + 0.02, 0.9]]:
		rings.append(Toon.slab(HOLE + Vector2.ONE * r[0], r[2], Vector3(0, r[1], 0), 6))
	var bottom := PackedVector3Array()
	for p in rings[-1]:
		bottom.append(Vector3(p.x * 0.02, FLOOR, p.z * 0.02))
	rings.append(bottom)
	var basin := Toon.loft(rings, steel)
	k.deco(basin, AT)
	k.shell(basin)
	# Scratches in the steel, and the line where the water always ends.
	var luck := RandomNumberGenerator.new()
	luck.seed = 4
	for i in 14:
		var scratch := Toon.box(Vector3(luck.randf_range(0.3, 1.4), 0.012, 0.025), bright)
		scratch.rotation.y = luck.randf() * TAU
		k.deco(scratch, AT + Vector3(luck.randf_range(-4.4, 4.6), FLOOR + 0.028, luck.randf_range(-1.6, 1.6)))
	_strainer(k, steel, dark)
	_plug(k, bright, dark)
	_plates(k)
	_things_beside(k)
	_tap(k, steel, bright)
	_wet_parts()


func _strainer(k: Kitchen, steel: Material, dark: Material) -> void:
	k.deco(Toon.lathe(PackedVector2Array([Vector2(1.0, 0.0), Vector2(0.95, 0.06), Vector2(0.78, 0.06), Vector2(0.7, 0.02)]), steel, 28), AT + DRAIN)
	k.deco(Toon.cylinder(0.72, 0.02, dark), AT + DRAIN + Vector3(0, 0.02, 0))
	for i in 5:
		var bar := Toon.bevel(Vector3(1.44 * sqrt(1.0 - pow((i - 2) * 0.36, 2)), 0.05, 0.12), steel, 0.02)
		k.deco(bar, AT + DRAIN + Vector3(0, 0.04, (i - 2) * 0.26))
	# What didn't go down: noodles, a hair and a bit of lettuce.
	for n: Array in [[0.05, "f4dfa0", 0.0], [0.045, "f4dfa0", 2.2], [0.012, "c79a4c", 4.0]]:
		var way := PackedVector3Array()
		for i in 12:
			var t := i / 11.0
			way.append(Vector3(-0.7 + 1.5 * t, 0.1 + 0.03 * sin(t * 9.0), 0.25 * sin(t * 5.0 + n[2])).rotated(Vector3.UP, n[2]))
		k.deco(Toon.cord(way, n[0], Toon.room(Toon.Kind.PAINT, Color(n[1])), 5), AT + DRAIN + Vector3(0.1, 0, 0))


## The plug lies next to its hole. The chain goes up the back, over the edge, to the tap.
func _plug(k: Kitchen, bright: Material, dark: Material) -> void:
	var rubber := Toon.room(Toon.Kind.PAINT, Color("40384c"))
	k.deco(Toon.lathe(PackedVector2Array([Vector2(0.01, 0.0), Vector2(0.6, 0.0), Vector2(0.74, 0.3), Vector2(0.74, 0.42), Vector2(0.62, 0.46), Vector2(0.01, 0.46)]), rubber, 22), AT + Vector3(3.6, FLOOR + 0.02, -1.0))
	var ring := Toon.mesh(Item._ring(0.17, 0.04), dark)
	ring.rotation.x = PI / 2.0
	k.deco(ring, AT + Vector3(3.6, FLOOR + 0.62, -1.0))
	var way := PackedVector3Array([Vector3(3.6, FLOOR + 0.75, -1.0), Vector3(3.55, FLOOR + 0.5, -1.7), Vector3(3.6, FLOOR + 0.7, -2.45), Vector3(CHAIN.x, FLOOR + 1.6, -2.8),
		Vector3(CHAIN.x, -0.1, -3.05), Vector3(CHAIN.x, 0.3, -3.3), Vector3(CHAIN.x - 0.4, 0.14, -4.0), Vector3(CHAIN.x - 1.0, 0.6, -4.2)])
	k.deco(_beads(way, 0.1, bright), AT)
	k.climb((AT + Vector3(CHAIN.x, FLOOR + 0.3, CHAIN.z + 0.05)) * Kitchen.K, Vector3(0.36, -FLOOR - 0.1, 0.36) * Kitchen.K, null, Kitchen.COUNTER_TOP, Vector3(0, 0, -1.2))


## A chain of balls.
static func _beads(way: PackedVector3Array, radius: float, material: Material) -> MeshInstance3D:
	var curve := Curve3D.new()
	for p in way:
		curve.add_point(p)
	var count := int(curve.get_baked_length() / (radius * 2.3))
	var rings: Array[PackedVector3Array] = []
	for i in count:
		var from := curve.sample_baked(curve.get_baked_length() * i / count)
		var to := curve.sample_baked(curve.get_baked_length() * (i + 1) / count)
		var ahead := (to - from).normalized()
		var side := ahead.cross(Vector3.RIGHT if absf(ahead.x) < 0.8 else Vector3.UP).normalized()
		var up := side.cross(ahead)
		for step: Array in [[0.0, 0.28], [0.25, 0.9], [0.65, 0.9], [0.9, 0.28]]:
			var ring := PackedVector3Array()
			for s in 6:
				var a := -TAU * s / 6.0
				ring.append(from.lerp(to, step[0]) + (side * cos(a) + up * sin(a)) * radius * step[1])
			rings.append(ring)
	return Toon.loft(rings, material)


func _plates(k: Kitchen) -> void:
	var glaze := [Toon.room(Toon.Kind.PAINT, Color("fbf6ea")), Toon.room(Toon.Kind.PAINT, Color("8fc7d8")), Toon.room(Toon.Kind.PAINT, Color("f6b4a6"))]
	var line := Toon.room(Toon.Kind.PAINT, Color("e0607a"))
	var y := FLOOR
	for i in 9:
		var bowl := i in [3, 6]
		var tall := 0.85 if bowl else 0.4
		var wide := PLATE * (0.72 if bowl else (1.0 if i < 6 else 0.94))
		var at := AT + PLATES + Vector3(0.09 * sin(i * 2.3), y - FLOOR, 0.09 * cos(i * 1.7))
		var profile := PackedVector2Array([Vector2(0.01, 0.03), Vector2(0.5, 0.03), Vector2(0.55, 0.0), Vector2(0.6, 0.05), Vector2(wide * 0.8, tall * 0.55), Vector2(wide, tall), Vector2(wide - 0.04, tall + 0.06),
			Vector2(wide * 0.76, tall * 0.62), Vector2(0.55, 0.14), Vector2(0.01, 0.13)])
		k.deco(Toon.lathe(profile, glaze[i % 3], 24), at)
		k.deco(Toon.lathe(PackedVector2Array([Vector2(wide - 0.005, tall - 0.05), Vector2(wide + 0.012, tall), Vector2(wide - 0.03, tall + 0.075), Vector2(wide - 0.12, tall + 0.03)]), line, 24), at)
		y += (0.72 if bowl else 0.36) if i < 8 else 0.0
	# Sauce that dried on the topmost, and a fork across it.
	var top := AT + PLATES + Vector3(0, y - FLOOR, 0)
	for i in 5:
		var sauce := Toon.ball(0.3 + 0.12 * (i % 3), Toon.room(Toon.Kind.PAINT, Color("b8402f") if i % 2 else Color("d9683a")))
		sauce.scale.y = 0.12
		k.deco(sauce, top + Vector3(0.45 * cos(i * 2.0), 0.15, 0.45 * sin(i * 2.0)))
	# It ran over the edge, too.
	for i in 5:
		var way := Vector3.RIGHT.rotated(Vector3.UP, 1.1 - 0.45 * i)
		var long := 0.3 + 0.16 * (i % 3)
		var from := way * PLATE * 0.955 + Vector3(0, PILE - 0.02, 0)
		k.deco(Toon.cord(PackedVector3Array([from - way * 0.3 - Vector3(0, 0.1, 0), from, from + way * 0.03 - Vector3(0, long * 0.6, 0), from - Vector3(0, long, 0)]), 0.05 + 0.015 * (i % 2),
			Toon.room(Toon.Kind.PAINT, Color("b8402f")), 6), AT + PLATES)
	var pile := StaticBody3D.new()
	pile.collision_mask = 0
	var shape := CollisionShape3D.new()
	var round_ := CylinderShape3D.new()
	round_.radius = PLATE * 0.97 * Kitchen.K
	round_.height = PILE * Kitchen.K
	shape.shape = round_
	pile.add_child(shape)
	pile.position = (AT + PLATES + Vector3(0, PILE / 2.0, 0)) * Kitchen.K
	k.add_child(pile)
	# The rims are as good as a ladder.
	k.climb((AT + PLATES + Vector3(PLATE, 0.1, 0)) * Kitchen.K, Vector3(0.4, PILE - 0.2, 1.7) * Kitchen.K, null, (AT.y + FLOOR + PILE) * Kitchen.K, Vector3(-1.2, 0, 0))


func _things_beside(k: Kitchen) -> void:
	var sponge := Toon.room(Toon.Kind.CLOTH, Color("ffd84f"))
	var rough := Toon.room(Toon.Kind.CLOTH, Color("3f9a62"))
	for part: Array in [[Vector3(2.4, 0.75, 1.5), sponge, 0.38], [Vector3(2.4, 0.25, 1.5), rough, 0.88]]:
		var bit := Toon.bevel(part[0], part[1], 0.1)
		bit.rotation.y = 0.3
		k.deco(bit, Vector3(-28.8, 18 + part[2], -26.4))
	var luck := RandomNumberGenerator.new()
	luck.seed = 9
	var pore := Toon.room(Toon.Kind.CLOTH, Color("d9a527"))
	for i in 16:
		var hole := Toon.ball(luck.randf_range(0.05, 0.13), pore)
		hole.scale.z = 0.3
		hole.rotation.y = 0.3
		k.deco(hole, Vector3(-28.8, 18 + luck.randf_range(0.12, 0.66), -26.4) + Vector3(luck.randf_range(-1.05, 1.05), 0, 0.745).rotated(Vector3.UP, 0.3))
	k.block(Vector3(-28.8, 18, -26.4) * Kitchen.K, Vector3(2.5, 1.0, 1.9) * Kitchen.K, null)
	# Soap, half used up.
	var bottle := Vector3(-31.6, 18, -27.4)
	k.deco(Toon.lathe(PackedVector2Array([Vector2(0.01, 0.0), Vector2(1.0, 0.0), Vector2(1.15, 0.15), Vector2(1.15, 3.2), Vector2(1.0, 3.8), Vector2(0.45, 4.2), Vector2(0.42, 4.5)]), Toon.room(Toon.Kind.PAINT, Color("7fd6a0")), 24), bottle)
	k.deco(Toon.lathe(PackedVector2Array([Vector2(1.16, 0.9), Vector2(1.175, 0.95), Vector2(1.175, 2.75), Vector2(1.16, 2.8)]), Toon.room(Toon.Kind.PAPER, Color("fff8ea")), 24), bottle)
	for i in 3:
		var lemon := Toon.ball(0.36, Toon.room(Toon.Kind.PAINT, Color("ffd23f")))
		lemon.scale = Vector3(1.25, 0.9, 0.25)
		lemon.rotation.y = -0.5 + 0.5 * i
		k.deco(lemon, bottle + Vector3(sin(-0.5 + 0.5 * i) * 1.14, 1.5 + 0.35 * (i % 2), cos(-0.5 + 0.5 * i) * 1.14))
	var white := Toon.room(Toon.Kind.PAINT, Color("fff8ea"))
	k.deco(Toon.cylinder(0.55, 0.5, white), bottle + Vector3(0, 4.7, 0))
	k.deco(Toon.cylinder(0.16, 0.8, white), bottle + Vector3(0, 5.3, 0))
	k.deco(Toon.cord(PackedVector3Array([Vector3(0, 5.75, -0.3), Vector3(0, 5.8, 0.5), Vector3(0, 5.75, 1.2), Vector3(0, 5.5, 1.45)]), 0.22, white, 8), bottle)
	k.block(bottle * Kitchen.K, Vector3(2.0, 5.6, 2.0) * Kitchen.K, null)


func _tap(k: Kitchen, steel: Material, bright: Material) -> void:
	k.deco(Toon.lathe(PackedVector2Array([Vector2(0.95, 0.0), Vector2(0.95, 0.2), Vector2(0.6, 0.45), Vector2(0.5, 1.4), Vector2(0.4, 1.6)]), steel, 20), Vector3(-20, 18, -28))
	var neck := PackedVector3Array([Vector3(0, 1.4, 0), Vector3(0, 4.2, 0)])
	for i in 7:
		var a := PI * i / 6.0
		neck.append(Vector3(0, 5.6 + 1.7 * sin(a), 1.7 - 1.7 * cos(a)))
	neck.append(Vector3(0, 4.9, 3.4))
	k.deco(Toon.cord(neck, 0.36, steel, 12), Vector3(-20, 18, -28))
	k.deco(Toon.lathe(PackedVector2Array([Vector2(0.3, 0.0), Vector2(0.44, 0.0), Vector2(0.46, 0.5), Vector2(0.36, 0.55)]), bright, 18), Vector3(-20, 22.4, -24.6))
	for side: float in [-1.0, 1.0]:
		var at := Vector3(-20 + side * 2.6, 18, -28)
		k.deco(Toon.lathe(PackedVector2Array([Vector2(0.7, 0.0), Vector2(0.7, 0.15), Vector2(0.36, 0.35), Vector2(0.32, 1.1)]), steel, 16), at)
		for n in 2:
			var arm := Toon.bevel(Vector3(1.7, 0.26, 0.34), bright, 0.1)
			arm.rotation.y = n * PI / 2.0 + 0.3
			k.deco(arm, at + Vector3(0, 1.2, 0))
		k.deco(Toon.ball(0.24, Toon.room(Toon.Kind.PAINT, Color("e0405a") if side < 0.0 else Color("4d8dff"))), at + Vector3(0, 1.32, 0))
		k.block(at * Kitchen.K, Vector3(1.1, 1.3, 1.1) * Kitchen.K, null)
	k.block(Vector3(-20, 18, -28) * Kitchen.K, Vector3(1.2, 6, 1.2) * Kitchen.K, null)


## What moves: the water, its foam and the jet.
func _wet_parts() -> void:
	var wet_ := StandardMaterial3D.new()
	wet_.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wet_.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet_.albedo_color = Color(0.36, 0.56, 0.66, 0.62)
	var plane := PlaneMesh.new()
	plane.size = Vector2(HOLE.x - 0.55, HOLE.y - 0.55) * 2.0
	_water = Toon.mesh(plane, wet_)
	_water.scale = Vector3.ONE * Kitchen.K
	add_child(_water)
	_foam.scale = Vector3.ONE * Kitchen.K
	add_child(_foam)
	var froth := Held.drop(0.1, Color("f4fbff"), 0.75).material_override
	var luck := RandomNumberGenerator.new()
	luck.seed = 3
	for i in 26:
		var bubble := SphereMesh.new()
		bubble.radius = luck.randf_range(0.05, 0.17)
		bubble.height = bubble.radius * 2.0
		bubble.radial_segments = 10
		bubble.rings = 5
		var m := Toon.mesh(bubble, froth)
		var heap := i % 3
		m.position = Vector3([-0.9, 4.6, 0.4][heap], 0.0, [-1.6, 0.9, 1.9][heap]) + Vector3(luck.randf_range(-0.7, 0.7), 0.0, luck.randf_range(-0.3, 0.3))
		_foam.add_child(m)
	Toon.fuse(_foam)
	var stream := wet_.duplicate() as StandardMaterial3D
	stream.albedo_color = Color(0.8, 0.93, 1.0, 0.78)
	_jet = Toon.cylinder(JET_WIDE, 4.4 - FLOOR, stream, 0.3)
	_jet.position = (JET + Vector3(0, (4.4 + FLOOR) / 2.0, 0)) * Kitchen.K
	_jet.visible = false
	add_child(_jet)
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		m.set_meta("apart", true)
