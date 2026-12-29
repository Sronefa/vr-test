class_name SkinNear
extends RefCounted
## The skin of one of her lower legs and feet right around a place, exactly as it is drawn, with
## every bone that pulls at it. Posing all of it takes far too long, so this finds the few
## triangles that can be there first. Getting ready takes a moment and happens on the side. Everything in the space of her rig.

const CELL := 0.07
const SURE := 0.19  # metres around a place in which all of her skin is found

var _rig: Rig
var _side := ""
var _points := PackedVector3Array()
var _on := PackedInt32Array()  # four for each point: which bind, over all meshes
var _by := PackedFloat32Array()
var _corners := PackedInt32Array()
var _cells := {}  # Vector3i -> the triangles in it, at rest
var _bones := PackedInt32Array()  # of each bind
var _binds: Array[Transform3D] = []
var _todo: Array = []
var _task := -1


func _init(rig: Rig, side: String) -> void:
	_rig = rig
	_side = side
	var under := {}
	for b in rig.skeleton.get_bone_count():
		under[b] = rig._is_under(b, rig.bones[side + "LowerLeg"])
	for m: MeshInstance3D in rig._model.find_children("*", "MeshInstance3D", true, false):
		if m.visible and m.skin != null and m.mesh != null:
			_take(m, under)
	_task = WorkerThreadPool.add_task(_sort)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)


func done() -> bool:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_todo.clear()
	return _task < 0


func _take(m: MeshInstance3D, under: Dictionary) -> void:
	var first := _bones.size()
	var turn: Array[Transform3D] = []
	var hers := {}
	for i in m.skin.get_bind_count():
		var b := _rig._bound(m.skin, i)
		_bones.append(b)
		hers[i] = under.get(b, false)
		_binds.append(m.skin.get_bind_pose(i))
		turn.append(_rig._to_rig * _rig.skeleton.get_bone_global_rest(b) * m.skin.get_bind_pose(i) if b >= 0 else Transform3D.IDENTITY)
	for s in m.mesh.get_surface_count():
		var a := m.mesh.surface_get_arrays(s)
		if a[Mesh.ARRAY_BONES] == null or a[Mesh.ARRAY_INDEX] == null:
			continue
		_todo.append([a, turn, hers, first])


## The long part, on the side.
func _sort() -> void:
	for job: Array in _todo:
		var a: Array = job[0]
		var turn: Array[Transform3D] = job[1]
		var hers: Dictionary = job[2]
		var first: int = job[3]
		var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var on: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var order: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var each := on.size() / points.size()
		var here := {}  # its number there -> its number here
		var rest := {}
		for t in range(0, order.size(), 3):
			var mine := true
			for n in 3:
				var v := order[t + n]
				if not rest.has(v):
					var share := 0.0
					var at := Vector3.ZERO
					for k in range(v * each, (v + 1) * each):
						if weights[k] > 0.0:
							share += weights[k] if hers[on[k]] else 0.0
							at += turn[on[k]] * points[v] * weights[k]
					rest[v] = at if share >= 0.5 else Vector3.INF
				mine = mine and rest[v] != Vector3.INF
			if not mine:
				continue
			var low := Vector3.INF
			var high := -Vector3.INF
			for n in 3:
				var v := order[t + n]
				if not here.has(v):
					here[v] = _points.size()
					_points.append(points[v])
					var most: Array = range(v * each, (v + 1) * each)
					most.sort_custom(func(p: int, q: int) -> bool: return weights[p] > weights[q])
					for k in 4:
						_on.append(first + on[most[k]] if k < each else first)
						_by.append(weights[most[k]] if k < each else 0.0)
				_corners.append(here[v])
				low = low.min(rest[v])
				high = high.max(rest[v])
			var id := _corners.size() / 3 - 1
			var from := Vector3i((low / CELL).floor())
			var to := Vector3i((high / CELL).floor())
			for x in range(from.x, to.x + 1):
				for y in range(from.y, to.y + 1):
					for z in range(from.z, to.z + 1):
						var cell := Vector3i(x, y, z)
						if not _cells.has(cell):
							_cells[cell] = PackedInt32Array()
						_cells[cell].append(id)


## Her triangles there, three points for each, as they are drawn right now. Her skin goes with
## her foot, with her shin, or with something in between.
func around(at: Vector3) -> PackedVector3Array:
	var foot := _rig.moved(_side + "Foot")
	var shin := _rig.moved(_side + "LowerLeg")
	var cells := {}
	for share: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var there := foot.interpolate_with(shin, share).affine_inverse() * at
		var c := Vector3i((there / CELL).floor())
		for x in range(-1, 2):
			for y in range(-1, 2):
				for z in range(-1, 2):
					cells[c + Vector3i(x, y, z)] = true
	var ids := {}
	for cell: Vector3i in cells:
		if _cells.has(cell):
			for id: int in _cells[cell]:
				ids[id] = true
	var out := PackedVector3Array()
	var turns := {}
	var posed := {}
	for id: int in ids:
		for n in 3:
			var v := _corners[id * 3 + n]
			if not posed.has(v):
				var p := Vector3.ZERO
				var sum := 0.0
				for k in range(v * 4, v * 4 + 4):
					if _by[k] <= 0.0:
						continue
					var bind := _on[k]
					if not turns.has(bind):
						turns[bind] = _rig._to_rig * _rig.skeleton.get_bone_global_pose(_bones[bind]) * _binds[bind]
					p += turns[bind] * _points[v] * _by[k]
					sum += _by[k]
				posed[v] = p / maxf(sum, 0.001)
			out.append(posed[v])
	return out


## How far `p` is from those triangles, and which way out of her that is: x, y, z and the metres,
## below 0 inside of her, INF if there is none near. All in metres.
static func out_of(p: Vector3, skin: PackedVector3Array) -> Vector4:
	var best := SURE  # further away there may be nearer skin that is not among these
	var most := 0.0  # at an edge, the triangle that faces you more is the one that knows the side
	var out := Vector4(0, 0, 0, INF)
	for t in range(0, skin.size(), 3):
		var a := skin[t]
		var n := (skin[t + 2] - a).cross(skin[t + 1] - a)
		if n.length_squared() < 1e-14:
			continue
		n = n.normalized()
		if absf(n.dot(p - a)) > best + 0.0005:
			continue
		var off := p - SolePress._closest(p, a, skin[t + 1], skin[t + 2])
		var far := off.length()
		var face := absf(n.dot(off)) / maxf(far, 0.00001)
		if far > best + 0.0005 or far > best - 0.0005 and face <= most:
			continue
		best = minf(best, far)
		most = face
		var outside := n.dot(off) >= 0.0
		var way := off / far * (1.0 if outside else -1.0) if far > 0.002 else n
		out = Vector4(way.x, way.y, way.z, far if outside else -far)
	return out
