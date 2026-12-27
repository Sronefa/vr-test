class_name Carry
extends Node3D
## What you can take along without holding it: two slots on the thread belt, and
## a bag on your back once you have made one. Put things in and take them out by hand.

const BELT := 2
const BAG := 4
const REACH := 0.3  # how close to a slot you have to let go
const CRAFT_TIME := 1.2


class Slot extends Node3D:
	var item: Item

	func lose_item() -> void:
		item = null


var slots: Array[Slot] = []  # belt first, then bag
var has_bag := false
var _belt := Node3D.new()
var _loops: Array[MeshInstance3D] = []  # one hangs at each hip
var _bag := Node3D.new()
var _straps: Array[MeshInstance3D] = []
var _strap_key := Vector3.INF  # rebuilt only when your height changes
var _craft := 0.0


func _init() -> void:
	top_level = true
	for i in BELT + BAG:
		var s := Slot.new()
		add_child(s)
		slots.append(s)
	add_child(_belt)
	_build_belt()
	add_child(_bag)
	_build_bag()
	_bag.visible = false


## Follows the hips, or the back when lying down. `waist` is where a visible body
## has its waist, with the girth of the belt as its scale.
func follow(head: Vector3, facing: Vector3, floor_y: float, prone: bool, waist := Transform3D.IDENTITY) -> void:
	var tall := maxf(0.6, head.y - floor_y)
	var hips := Vector3(head.x, floor_y + tall * 0.56, head.z) - facing * 0.1
	var back := Vector3(head.x, head.y - 0.32, head.z) - facing * 0.4
	if prone:
		hips = Vector3(head.x, floor_y + 0.2, head.z) - facing * 0.8
		back = Vector3(head.x, floor_y + 0.4, head.z) - facing * 0.45
	var fitted := waist != Transform3D.IDENTITY and not prone
	if fitted:
		hips = waist.origin
	global_transform = Transform3D(Basis.looking_at(facing), hips)
	_belt.basis = global_basis.inverse() * waist.basis if fitted else Basis.IDENTITY
	for i in BELT:
		slots[i].position = Vector3(-0.29 if i == 0 else 0.29, 0, -0.04)
		if fitted:
			slots[i].position = Vector3(-0.22 if i == 0 else 0.22, -0.13, -0.02)
	var pack := global_transform.affine_inverse() * back
	for i in BAG:
		slots[BELT + i].position = pack + Vector3(-0.09 + 0.18 * (i % 2), -0.08 + 0.16 * (i / 2), 0.0)
		var held := _content(slots[BELT + i])
		if held != null and held.kind == "match":
			slots[BELT + i].position.y = pack.y + 0.17  # its head sticks out at the top
	if fitted:
		_belt.basis = _belt.basis.scaled_local(Vector3(1.12, 1.0, 1.3))  # over the clothes
	_belt.position.y = 0.07 if fitted else 0.0
	_belt.visible = not prone
	for i in BELT:
		_loops[i].position = slots[i].position + Vector3(0, 0.06, 0)
		_loops[i].visible = not prone
	_bag.position = pack
	_bag.rotation.x = PI / 2.6 if prone else 0.0
	# A full bag bulges.
	var load_ := 0
	for i in BAG:
		load_ += int(_content(slots[BELT + i]) != null)
	_bag.scale = Vector3.ONE * lerpf(0.86, 1.05, load_ / float(BAG))
	_wear_straps(pack, head.y - hips.y, prone)


## Puts the item in the nearest free slot. False if there is none, or it is too big.
func stow(item: Item, at: Vector3) -> bool:
	if item.is_heavy():
		return false
	var best: Slot = null
	for i in slots.size():
		var s := slots[i]
		if (i >= BELT and not has_bag) or (i < BELT and not item.is_small()) or _content(s) != null:
			continue
		if s.global_position.distance_to(at) < REACH and (best == null
				or s.global_position.distance_to(at) < best.global_position.distance_to(at)):
			best = s
	if best == null:
		return false
	put(item, best)
	return true


## Why what you hold over your belt or bag at `at` doesn't go in there, or nothing.
func refusal(item: Item, at: Vector3) -> String:
	var belt := false
	var bag := false
	for i in slots.size():
		if (i < BELT or has_bag) and slots[i].global_position.distance_to(at) < REACH * 0.7:
			belt = belt or i < BELT
			bag = bag or i >= BELT
	if not belt and not bag:
		return ""
	if item.is_heavy():
		return ""  # nobody would try
	if belt and not bag and not item.is_small():
		return "Too big for your belt"
	return "Your bag is full" if bag else "There is something on your belt already"


func put(item: Item, slot: Slot) -> void:
	item.grab(slot)
	item.stowed = true
	item.visible = slots.find(slot) < BELT or item.kind == "match"  # the bag hides the rest
	slot.item = item


## Tissue in one hand and thread in the other, held together, become a bag.
func craft(a: Item, b: Item, together: bool, dt: float) -> bool:
	var ready := together and not has_bag and a != null and b != null \
		and [a.kind, b.kind] in [["tissue", "thread"], ["thread", "tissue"]]
	_craft = _craft + dt if ready else 0.0
	if _craft < CRAFT_TIME:
		return false
	_craft = 0.0
	give_bag()
	return true


func crafting() -> bool:
	return _craft > 0.0


func give_bag() -> void:
	has_bag = true
	_bag.visible = true


## Everything falls to the floor, bag included.
func clear() -> void:
	for s in slots:
		var item := _content(s)
		s.item = null
		if item != null:
			item.release(Vector3.ZERO)
	has_bag = false
	_bag.visible = false


func to_dict() -> Dictionary:
	return {"bag": has_bag, "kinds": slots.map(func(s: Slot) -> String:
		var item := _content(s)
		return item.kind if item != null else ""),
		"looks": slots.map(func(s: Slot) -> int:
		var item := _content(s)
		return item.look if item != null else -1),
		"uses": slots.map(func(s: Slot) -> int:
		var item := _content(s)
		return item.uses if item != null else 0)}


func _content(s: Slot) -> Item:
	return s.item if is_instance_valid(s.item) and not s.item.is_queued_for_deletion() else null


# --- Looks ----------------------------------------------------------------

## Sewing thread, braided three times over, with a knot and two frayed ends.
func _build_belt() -> void:
	var tones := [Color("e0405a"), Color("c02c4a"), Color("f0647a")]
	for strand in 3:
		var path := PackedVector3Array()
		const STEPS := 96
		for i in STEPS + 1:
			var a := TAU * i / STEPS
			var twist := a * 14.0 + strand * TAU / 3.0
			var out := 0.172 + 0.008 * cos(twist)
			path.append(Vector3(cos(a) * out, 0.013 * sin(twist), sin(a) * out))
		_belt.add_child(Toon.mesh(tube(path, 0.0085), Toon.mat(tones[strand], 0.0025)))
	var red := Toon.mat(tones[0], 0.0025)
	var at := Vector3(0.05, 0, -0.176)
	for i in 3:
		var knot := Toon.ball(0.016, red)
		knot.position = at + Vector3(0.011 * (i - 1), 0.007 * (i % 2), -0.004)
		_belt.add_child(knot)
	for side: float in [-1.0, 1.0]:
		_belt.add_child(Toon.mesh(tube(PackedVector3Array([at, at + Vector3(0.015 * side, -0.03, -0.012),
			at + Vector3(0.022 * side, -0.07, -0.006), at + Vector3(0.03 * side, -0.11 - 0.015 * side, -0.004)]), 0.006), red))
	for i in BELT:
		# Down from the belt to a loop around whatever hangs there.
		var ring := PackedVector3Array()
		ring.append(Vector3(0.07 if i == 0 else -0.07, 0.14, 0))
		for n in 17:
			var a := TAU * n / 16.0
			ring.append(Vector3(0, cos(a) * 0.062, sin(a) * 0.05))
		var loop := Toon.mesh(tube(ring, 0.007), red)
		add_child(loop)
		_loops.append(loop)


## A square of tissue gathered up around its contents and tied with thread.
func _build_bag() -> void:
	const AROUND := 40
	# Height and width from the bottom up to the ruffle.
	const OUTLINE := [Vector2(-0.2, 0.0), Vector2(-0.195, 0.07), Vector2(-0.16, 0.135), Vector2(-0.09, 0.175), Vector2(-0.01, 0.18),
		Vector2(0.06, 0.15), Vector2(0.11, 0.095), Vector2(0.14, 0.045), Vector2(0.155, 0.036), Vector2(0.175, 0.055), Vector2(0.215, 0.1), Vector2(0.235, 0.125)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var point := func(i: int, n: int) -> Vector3:
		var a := TAU * (n % AROUND) / AROUND
		var up := float(i) / (OUTLINE.size() - 1)
		# Folds run up to the knot, and the ruffle above it waves.
		var fold := 1.0 + (0.03 + 0.17 * up) * sin(a * 9.0 + 1.3 * sin(a * 2.0)) * smoothstep(0.1, 0.5, up)
		var wide: float = OUTLINE[i].y * fold
		return Vector3(cos(a) * wide, OUTLINE[i].x + (0.018 * sin(a * 7.0) if i == OUTLINE.size() - 1 else 0.0), sin(a) * wide * 0.78)
	for i in OUTLINE.size() - 1:
		for n in AROUND:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				st.add_vertex(point.call(i + c.x, n + c.y))
	st.index()
	st.generate_normals()
	var paper := StandardMaterial3D.new()
	paper.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	paper.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED  # the ruffle shows its inside
	paper.albedo_color = Color("f1f2fb")
	_bag.add_child(Toon.mesh(st.commit(), paper))
	var red := Toon.mat(Color("e0405a"), 0.0025)
	for turn in 3:
		var ring := PackedVector3Array()
		for n in 25:
			var a := TAU * n / 24.0
			ring.append(Vector3(cos(a) * 0.044, 0.139 + 0.009 * turn, sin(a) * 0.036))
		_bag.add_child(Toon.mesh(tube(ring, 0.006), red))


## Two threads from the knot over the shoulders, under the arms and back to the bag.
func _wear_straps(pack: Vector3, eyes: float, prone: bool) -> void:
	for strap in _straps:
		strap.visible = has_bag and not prone
	var key := (pack * 50.0).round() + Vector3(0, roundf(eyes * 50.0) * 1000.0, 0)
	if not has_bag or prone or key == _strap_key:
		return
	_strap_key = key
	while _straps.size() < 2:
		var strap := Toon.mesh(null, Toon.mat(Color("e0405a"), 0.0025))
		add_child(strap)
		_straps.append(strap)
	var shoulder := eyes - 0.27
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_straps[i].mesh = tube(_smooth(PackedVector3Array([
			pack + Vector3(0.03 * side, 0.14, -0.03),
			Vector3(0.1 * side, shoulder + 0.02, 0.1),
			Vector3(0.115 * side, shoulder + 0.035, 0.0),
			Vector3(0.115 * side, shoulder - 0.06, -0.09),
			Vector3(0.135 * side, shoulder - 0.2, -0.09),
			Vector3(0.165 * side, shoulder - 0.27, 0.0),
			Vector3(0.12 * side, shoulder - 0.27, 0.12),
			pack + Vector3(0.1 * side, -0.1, -0.08)])), 0.008)


## Rounds off the corners of a line.
static func _smooth(points: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	var last := points.size() - 1
	for i in last:
		for step in 5:
			out.append(points[i].cubic_interpolate(points[i + 1], points[maxi(0, i - 1)], points[mini(last, i + 2)], step / 5.0))
	out.append(points[last])
	return out


## A thread along `path`.
static func tube(path: PackedVector3Array, radius: float) -> ArrayMesh:
	const SIDES := 6
	var spots := PackedVector3Array()
	var normals := PackedVector3Array()
	var index := PackedInt32Array()
	var across := Vector3.UP
	for i in path.size():
		var along := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		across = across - along * across.dot(along)
		if across.length() < 0.05:
			across = along.cross(Vector3.RIGHT if absf(along.x) < 0.8 else Vector3.BACK)
		across = across.normalized()
		var third := along.cross(across)
		for n in SIDES:
			var a := TAU * n / SIDES
			var out := across * cos(a) + third * sin(a)
			spots.append(path[i] + out * radius)
			normals.append(out)
			if i > 0:
				var b := i * SIDES + n
				var c := i * SIDES + (n + 1) % SIDES
				index.append_array([b - SIDES, b, c, b - SIDES, c, c - SIDES])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var out_mesh := ArrayMesh.new()
	out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out_mesh
