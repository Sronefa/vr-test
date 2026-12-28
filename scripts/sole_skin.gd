class_name SoleSkin
extends RefCounted
## The skin of one foot, triangle by triangle, in a grid over her sole, so that it is quick to
## find out where a line meets it. All in layout units, from the middle of her sole on the
## floor: x across, y up into her foot, -z to her toes.

const CELL := 0.12

var _skin: PackedVector3Array
var _cells := {}  # Vector2i -> the first corner of every triangle over it


func _init(skin: PackedVector3Array) -> void:
	_skin = skin
	for t in range(0, skin.size(), 3):
		var a := skin[t]
		var b := skin[t + 1]
		var c := skin[t + 2]
		var from := _cell(minf(a.x, minf(b.x, c.x)), minf(a.z, minf(b.z, c.z)))
		var to := _cell(maxf(a.x, maxf(b.x, c.x)), maxf(a.z, maxf(b.z, c.z)))
		for x in range(from.x, to.x + 1):
			for z in range(from.y, to.y + 1):
				var at := Vector2i(x, z)
				if not _cells.has(at):
					_cells[at] = PackedInt32Array()
				_cells[at].append(t)


static func _cell(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELL), floori(z / CELL))


## How far along `way` from `at` the first skin is, beginning `back` behind it. INF if there is
## none within `ahead`.
func meets(at: Vector3, way: Vector3, back: float, ahead: float) -> float:
	var from := at - way * back
	var long := back + ahead
	var steps := ceili(long * Vector2(way.x, way.z).length() / (CELL * 0.5))
	var best := INF
	var last := Vector2i(1 << 20, 0)
	for n in steps + 1:
		var p := from + way * (long * n / maxi(steps, 1))
		var cell := _cell(p.x, p.z)
		if cell == last or not _cells.has(cell):
			continue
		last = cell
		for t: int in _cells[cell]:
			var hit: Variant = Geometry3D.ray_intersects_triangle(from, way, _skin[t], _skin[t + 1], _skin[t + 2])
			if hit != null:
				best = minf(best, way.dot((hit as Vector3) - from))
	return best - back if best <= long else INF


## Where a line across the foot goes in and out of it, from left to right, at that height.
func _crossings(z: float, y: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var seen := {}
	var row := floori(z / CELL)
	for cell: Vector2i in _cells:
		if cell.y != row:
			continue
		for t: int in _cells[cell]:
			if seen.has(t):
				continue
			seen[t] = true
			var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(-9.0, y, z), Vector3.RIGHT, _skin[t], _skin[t + 1], _skin[t + 2])
			if hit != null:
				out.append((hit as Vector3).x)
	out.sort()
	return out


var _clefts := {}


## Between her big toe and the next one at that place along her foot: where there is least of
## her, at about the width of a big toe from the edge. `big` is the side it is on, -1 or 1.
func cleft(z: float, big: float) -> float:
	const STEP := 0.02
	const FROM := 0.17  # of the width of her foot
	const TO := 0.36
	if _clefts.has(z):
		return _clefts[z]
	var left := INF
	var right := -INF
	for p in _skin:
		if p.z < 0.0 and p.y < 0.5:
			left = minf(left, p.x)
			right = maxf(right, p.x)
	var wide := right - left
	var lines: Array[PackedFloat32Array] = []
	var edge := INF
	for n in 10:
		var line := _crossings(z + 0.0013, 0.0217 + 0.05 * n)
		lines.append(line)
		if not line.is_empty():
			edge = minf(edge, line[0] if big < 0.0 else -line[-1])
	var least := 99
	var sum := 0.0
	var many := 0
	var x := FROM * wide
	while x < TO * wide:
		var at := (edge + x) * -signf(big)
		var inside := 0
		for line in lines:
			var before := 0
			for c in line:
				before += int(c < at)
			inside += before % 2
		if inside < least:
			least = inside
			sum = 0.0
			many = 0
		if inside == least and sum + at != INF:
			sum += at
			many += 1
		x += STEP
	_clefts[z] = sum / maxi(many, 1) if edge < INF else 0.0
	return _clefts[z]
