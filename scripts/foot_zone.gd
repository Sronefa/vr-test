class_name FootZone
extends RefCounted
## One of her feet, or a shin, as something solid, for a head to run into. Made from every triangle of its
## skin: for each height and each place along the foot, where it begins and where it ends. That
## keeps the hollow of her arch and the shape of her toes, and it costs next to nothing to ask.
## In layout units, from the middle of her sole on the floor: x across, y up, -z to her toes.

const CELL := 0.025
const HEAD := 0.012  # around your eyes. SkinNear does the rest

var ready := false
var _low := Vector3.ZERO
var _tall := 0
var _long := 0
var _from := PackedFloat32Array()
var _to := PackedFloat32Array()
var _task := -1


## Takes a moment, so it happens on the side.
func _init(skin: PackedVector3Array) -> void:
	_task = WorkerThreadPool.add_task(_build.bind(skin))


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)


func done() -> bool:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		ready = _tall > 0
	return ready


func _build(skin: PackedVector3Array) -> void:
	if skin.is_empty():
		return
	var box := AABB(skin[0], Vector3.ZERO)
	for p in skin:
		box = box.expand(p)
	_low = box.position
	var tall := int(box.size.y / CELL) + 1
	_long = int(box.size.z / CELL) + 1
	_from.resize(tall * _long)
	_from.fill(INF)
	_to.resize(tall * _long)
	_to.fill(-INF)
	for t in range(0, skin.size(), 3):
		var a := skin[t]
		var b := skin[t + 1] - a
		var c := skin[t + 2] - a
		var n := ceili(maxf(b.length(), maxf(c.length(), (c - b).length())) / (CELL * 0.8))
		for i in n + 1:
			for j in n + 1 - i:
				var p := a + b * (float(i) / maxi(n, 1)) + c * (float(j) / maxi(n, 1))
				var at := int((p.y - _low.y) / CELL) * _long + int((p.z - _low.z) / CELL)
				_from[at] = minf(_from[at], p.x)
				_to[at] = maxf(_to[at], p.x)
	_tall = tall


## Whether a head of that size there is in the way of this foot, or `under` below it.
func hits(p: Vector3, under := 0.0, head := HEAD) -> bool:
	if p.y - head > _low.y + _tall * CELL or p.y + maxf(under, head) < _low.y:
		return false
	var top := _tall - 1
	var first := clampi(int((p.y - head - _low.y) / CELL), 0, top)
	var last := clampi(int((p.y + maxf(under, head) - _low.y) / CELL), 0, top)
	var z := (p.z - _low.z) / CELL
	var near := head / CELL
	for row in range(maxi(0, floori(z - near)), mini(_long - 1, floori(z + near)) + 1):
		var off := maxf(0.0, maxf(row - z, z - row - 1.0)) * CELL
		var wide := sqrt(maxf(0.0, head * head - off * off))
		for y in range(first, last + 1, 2 if last - first > 3 else 1):
			var at := y * _long + row
			if p.x > _from[at] - wide and p.x < _to[at] + wide:
				return true
	return false


## How far it reaches to the right around there, from the floor up to `high`.
func edge(z: float, reach: float, high: float) -> float:
	var out := -INF
	for row in range(maxi(0, floori((z - reach - _low.z) / CELL)), mini(_long - 1, floori((z + reach - _low.z) / CELL)) + 1):
		for y in range(0, mini(_tall, ceili((high - _low.y) / CELL)), 2):
			out = maxf(out, _to[y * _long + row])
	return out


## The nearest place on that height where a head has room beside both of her feet, and with
## `side` only one that lies that way.
static func beside(at: Vector3, zones: Array, feet: Array, under := 0.0, head := HEAD, side := Vector3.ZERO) -> Vector3:
	if free_at(at, zones, feet, under, head):
		return at
	const WAYS := 20
	const MORE := 1.35
	var r := 0.02 * Kitchen.K
	while r < 2.4 * Kitchen.K:
		for n in WAYS:
			var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * n / WAYS)
			if way.dot(side) < 0.0:
				continue
			if free_at(at + way * r, zones, feet, under, head):
				var no := r / MORE
				var yes := r
				for i in 5:
					var mid := (no + yes) * 0.5
					if free_at(at + way * mid, zones, feet, under, head):
						yes = mid
					else:
						no = mid
				return at + way * yes
		r *= MORE
	return at


static func free_at(at: Vector3, zones: Array, feet: Array, under: float, head: float) -> bool:
	for i in zones.size():
		if (zones[i] as FootZone).hits(((feet[i] as Transform3D).affine_inverse() * at) / Kitchen.K, under, head):
			return false
	return true
