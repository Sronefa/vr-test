class_name MindFeet
extends Node3D
## When very little of your mind is left, closing your eyes is no way out. Her bare feet come
## out of the dark in there, filthy, right in front of your head, and slowly turn with you.
## Move your head away and they fall apart. Stay, and they settle on your face: your peace is
## gone, and some of your mind with it. The lower the bar, the sooner the next ones come.
## They only exist in your head: nothing here touches the real house.

const LOW := 0.3  # share of your mind; above this they stay away
const REST := Vector2(2.5, 11.0)  # seconds between two of them, with nothing left and at LOW
const LONG := 0.95  # metres from heel to toe
const FAR := 1.5  # metres in front of your eyes where they take shape
const NEAR := 0.36
const PRESSED := 0.24
const FORMS := 1.6  # seconds
const COMES := 5.0
const STAYS := 2.6  # that long right in front of you, and they have you
const FADES := 0.7
const TURNS := 0.45  # radians a second: slower than your head
const ASIDE := 0.72  # radians your head has to turn away
const LEANS := 0.3  # metres to the side will do as well
const LETS_GO := 0.8  # seconds you have to stay out of their way
const HURTS := 14.0  # points of mind
const ON_TOP := 115  # over the dark edges, and over the ring
const APART := 0.2

enum Now { AWAY, FORM, COME, STAY, PRESS, FADE }

var now := Now.AWAY
var form := 0.0  # how much of them is there
var dir := Vector3.FORWARD  # from your eyes to them
var _p: Player
var _time := 0.0
var _next := 4.0
var _free := 0.0
var _seat := Vector3.ZERO  # your eyes, as the feet remember them
var _off := NEAR
var _seed := 0.0
var _feet: Array[MeshInstance3D] = []
var _paint: ShaderMaterial
var _twist := 0.0
static var at_once := false  # for the testing menu
var dared := false  # called from that menu, where they stay even if you don't breathe along
static var _baked := {}  # by character


func _init(player: Player) -> void:
	_p = player
	top_level = true
	visible = false


## Her feet, taken from her own model. False if it has none to show.
func prepare(rig: Rig) -> bool:
	if not _feet.is_empty():
		return true
	if rig == null:
		return false
	if not _baked.has(Character.chosen):
		_baked[Character.chosen] = _bake(rig)
	var baked: Array = _baked[Character.chosen]
	if baked.is_empty():
		return false
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://shaders/mind_foot.gdshader")
	_paint.render_priority = ON_TOP
	var skin: ShaderMaterial = baked[1]
	for name_of: String in ["albedo", "detail", "dirt", "dirt_area", "ridges", "creases", "printed"]:
		var value: Variant = skin.get_shader_parameter(name_of)
		if value != null:
			_paint.set_shader_parameter(name_of, value)
	for i in 2:
		var m := MeshInstance3D.new()
		m.mesh = baked[0]
		m.material_override = _paint
		m.layers = FaceGoo.HIDDEN
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 2.0
		add_child(m)
		_feet.append(m)
	return true


## How long until the next ones, for this much of your mind.
static func rest_for(share: float) -> float:
	return lerpf(REST.x, REST.y, clampf(share / LOW, 0.0, 1.0))


func there() -> bool:
	return now in [Now.FORM, Now.COME, Now.STAY, Now.PRESS]


## `deep` is how far you are gone. Returns true at the moment they have you.
func tick(dt: float, deep: float, share: float) -> bool:
	var eyes := _p.camera.global_position
	var look := -_p.camera.global_basis.z
	_time += dt
	match now:
		Now.AWAY:
			if at_once:
				_next = 0.0
			if share < LOW and (deep > 0.3 or at_once) and not _feet.is_empty():
				_next = minf(_next, rest_for(share) * 1.25) - dt
				if _next <= 0.0:
					_appear(eyes, look)
			return false
		Now.FADE:
			form = maxf(0.0, form - dt / FADES)
			if form <= 0.0:
				now = Now.AWAY
				visible = false
				_next = rest_for(share) * randf_range(0.75, 1.25)
		_:
			_follow(dt, eyes, look)
			if deep <= 0.05 and now in [Now.COME, Now.STAY] and _time > 1.0:
				fade()
	var had := false
	match now:
		Now.FORM:
			form = minf(1.0, form + dt / FORMS)
			_off = FAR
			if form >= 1.0:
				_to(Now.COME)
		Now.COME:
			_off = lerpf(FAR, NEAR, smoothstep(0.0, 1.0, _time / COMES))
			if _time > COMES:
				_to(Now.STAY)
		Now.STAY:
			_off = NEAR
			if _time > STAYS:
				_to(Now.PRESS)
				had = true
		Now.PRESS:
			_off = lerpf(NEAR, PRESSED, smoothstep(0.0, 0.25, _time))
			if _time > 0.9:
				fade()
	_place(eyes)
	return had


func _to(next: Now) -> void:
	now = next
	_time = 0.0


func fade() -> void:
	if there():
		_to(Now.FADE)


func _appear(eyes: Vector3, look: Vector3) -> void:
	_to(Now.FORM)
	dared = at_once
	at_once = false
	form = 0.0
	_free = 0.0
	_seat = eyes
	_seed = randf() * 50.0
	_twist = randf_range(-0.25, 0.25)
	# A little beside where you look, so that you see them slide in.
	dir = look.rotated(Vector3.UP, 0.3 * signf(_twist))
	_paint.set_shader_parameter("seed", _seed)
	_off = FAR
	_place(eyes)
	visible = true
	_p.sfx.play("creep", eyes + dir * FAR, -8.0, 0.6)


func _follow(dt: float, eyes: Vector3, look: Vector3) -> void:
	var gap := dir.angle_to(look)
	if gap > 0.001:
		dir = dir.slerp(look, minf(1.0, TURNS * dt / gap)).normalized()
	var aside := eyes - _seat
	aside -= dir * aside.dot(dir)
	_seat = _seat.lerp(eyes, minf(1.0, dt * 0.25))
	if now == Now.PRESS:
		return
	_free = _free + dt if gap > ASIDE or aside.length() > LEANS else maxf(0.0, _free - dt * 2.0)
	if _free > LETS_GO:
		_p.sfx.play("exhale", eyes + dir * _off, -10.0, 0.6)
		fade()


## Never closer than `_off`, however you move your head.
func _place(eyes: Vector3) -> void:
	var at := _seat + dir * _off
	at += dir * maxf(0.0, _off - (at - eyes).dot(dir))
	var up := (Vector3.UP - dir * dir.y).normalized() if absf(dir.y) < 0.95 else _p.camera.global_basis.y
	up = up.rotated(dir, _twist + 0.06 * sin(_time * 0.7 + _seed))
	# Their soles face you, the toes up.
	var side := up.cross(dir).normalized()
	global_transform = Transform3D(Basis(side, dir, -up).orthonormalized(), at)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var bend := 0.07 * sin(_time * (0.9 + 0.2 * i) + i * 2.0)
		# Turned about the sole itself, and only away from you.
		var turn := Basis(Vector3.RIGHT, bend) * Basis(Vector3.UP, -s * 0.14)
		var back := 0.5 * LONG * absf(sin(bend))
		_feet[i].transform = Transform3D(turn * Basis.from_scale(Vector3(s * LONG, LONG, LONG)), Vector3(s * APART * LONG, back, 0))
	_paint.set_shader_parameter("form", form)
	_paint.set_shader_parameter("eyes", eyes)
	_paint.set_shader_parameter("clock", _time + _seed)


## Every point of her left foot, for the tests: where it is now.
func points() -> PackedVector3Array:
	var out := PackedVector3Array()
	for m in _feet:
		for p: Vector3 in m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			out.append(m.global_transform * p)
	return out


## [mesh, her skin]: her left foot by itself, sole at y = 0, toes towards -z, as long as 1.
static func _bake(rig: Rig) -> Array:
	var best: Array = []
	var meshes: Array[MeshInstance3D] = rig._bare_meshes
	if meshes.is_empty():
		for m: MeshInstance3D in rig._model.find_children("*", "MeshInstance3D", true, false):
			meshes.append(m)
	for m in meshes:
		if m.skin == null:
			continue
		var under := PackedByteArray()
		var turn: Array[Transform3D] = []
		for i in m.skin.get_bind_count():
			var b := m.skin.get_bind_bone(i)
			if b < 0:
				b = rig.skeleton.find_bone(m.skin.get_bind_name(i))
			under.append(int(b >= 0 and rig._is_under(b, rig.bones.leftFoot)))
			turn.append(rig._to_rig * rig.skeleton.get_bone_global_rest(b) * m.skin.get_bind_pose(i) if b >= 0 else Transform3D.IDENTITY)
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s) as ShaderMaterial
			if mat == null or mat.get_shader_parameter("detail") == null:
				continue  # only her skin has soles
			var arrays := _cut(m.mesh.surface_get_arrays(s), under, turn)
			if not arrays.is_empty() and (best.is_empty() or arrays[Mesh.ARRAY_VERTEX].size() > best[0][Mesh.ARRAY_VERTEX].size()):
				best = [arrays, mat]
	if best.is_empty():
		return []
	var points: PackedVector3Array = best[0][Mesh.ARRAY_VERTEX]
	var box := AABB(points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(p)
	var middle := Vector3(box.get_center().x, box.position.y, box.get_center().z)
	for i in points.size():
		points[i] = (points[i] - middle) / box.size.z
	best[0][Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, best[0], [], {},
			Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if best[0][Mesh.ARRAY_CUSTOM0] != null else 0)
	return [mesh, best[1]]


static func _cut(a: Array, under: PackedByteArray, turn: Array[Transform3D]) -> Array:
	if a[Mesh.ARRAY_BONES] == null or a[Mesh.ARRAY_INDEX] == null:
		return []
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var on: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var order: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var each := on.size() / points.size()
	var place := PackedInt32Array()  # of every point in the new mesh, -1 for the rest of her
	place.resize(points.size())
	place.fill(-1)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var from := PackedInt32Array()
	for i in points.size():
		var share := 0.0
		var at := Vector3.ZERO
		var way := Vector3.ZERO
		for k in each:
			var w := weights[i * each + k]
			if w > 0.0:
				var t := turn[on[i * each + k]]
				at += t * points[i] * w
				way += t.basis * normals[i] * w
				share += w * under[on[i * each + k]]
		if share > 0.5:
			place[i] = v.size()
			v.append(at)
			n.append(way.normalized())
			from.append(i)
	if v.is_empty():
		return []
	var index := PackedInt32Array()
	for i in range(0, order.size(), 3):
		var x := place[order[i]]
		var y := place[order[i + 1]]
		var z := place[order[i + 2]]
		if x >= 0 and y >= 0 and z >= 0:
			index.append_array([x, y, z])
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = n
	out[Mesh.ARRAY_INDEX] = index
	if a[Mesh.ARRAY_CUSTOM0] is PackedFloat32Array and a[Mesh.ARRAY_CUSTOM0].size() == points.size() * 3:
		var prints := PackedFloat32Array()
		for i in from:
			prints.append_array(a[Mesh.ARRAY_CUSTOM0].slice(i * 3, i * 3 + 3))
		out[Mesh.ARRAY_CUSTOM0] = prints
	for which: int in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
		if a[which] != null:
			var values: Variant = a[which].duplicate()
			values.resize(v.size())
			for i in from.size():
				values[i] = a[which][from[i]]
			out[which] = values
	return out
