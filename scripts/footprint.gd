class_name Footprint
extends RefCounted
## Geometry of a giant sole against a tiny body, on the floor plane. The outline and
## the arch are measured from the model she uses, so only what visibly comes down on
## you counts.

const DIVE := 1.6  # how far a standing player gets thrown by the foot
const CLEAR := 0.85  # but no further than this past its edge, which leaves the legs under it
const GAP := 0.12  # between sample points along a limb
## Half the thickness of each body part, in BodyHealth.Part order.
const THICK := [0.1, 0.12, 0.12, 0.05, 0.05, 0.07, 0.07]

## Rough half width and half length in metres, for planning where to put a foot.
static var HALF: Vector2:
	get: return Vector2(1.0, 2.5) * Kitchen.K
## Left and right. Null for the simple body, whose soles are plain boxes.
static var soles: Array[Sole] = [null, null]


## The underside of one foot as a grid of heights, in the friend's own units.
class Sole:
	const CELL := 0.08
	const MOST_TILT := 0.66  # radians

	var origin := Vector2.ZERO
	var width := 0
	var length := 0
	var low := PackedFloat32Array()
	var lows := PackedVector3Array()  # the lowest point of the foot with the toes further and further up
	var crease := Vector2.ZERO  # the deepest fold between the toes and the ball, with room for a head
	var heart := Vector2.ZERO  # where most skin meets the floor: the ball of the foot, or the heel

	## `corners` holds three points for every triangle of the foot, seen from its middle on the
	## floor. `shares` is how much each of them goes with the foot and not with the shin, when it
	## turns at `ankle`.
	static func from(corners: PackedVector3Array, shares := PackedFloat32Array(), ankle := Vector3.ZERO) -> Sole:
		var out := Sole.new()
		if corners.is_empty():
			return null
		var box := AABB(corners[0], Vector3.ZERO)
		for p in corners:
			box = box.expand(p)
		out.origin = Vector2(box.position.x, box.position.z)
		out.width = int(box.size.x / CELL) + 1
		out.length = int(box.size.z / CELL) + 1
		out.low.resize(out.width * out.length)
		out.low.fill(INF)
		for t in range(0, corners.size(), 3):
			var a := corners[t]
			var u := corners[t + 1] - a
			var v := corners[t + 2] - a
			var steps := maxi(1, ceili(maxf(maxf(u.length(), v.length()), (u - v).length()) / (CELL * 0.8)))
			for i in steps + 1:
				for j in steps + 1 - i:
					var p := a + u * (float(i) / steps) + v * (float(j) / steps)
					var cell := int((p.x - out.origin.x) / CELL) + int((p.z - out.origin.y) / CELL) * out.width
					out.low[cell] = minf(out.low[cell], p.y)
		out._find_heart()
		out._find_crease()
		out._find_lows(corners, shares, ankle)
		return out

	func _find_lows(corners: PackedVector3Array, shares: PackedFloat32Array, ankle: Vector3) -> void:
		const STEPS := 12
		var edge := {}  # how much each point goes with the foot; every one of them only once
		for i in corners.size():
			if corners[i].y < 1.2 and corners[i].z > 0.0:
				edge[corners[i]] = shares[i] if not shares.is_empty() else 1.0
		for n in STEPS + 1:
			var turn := Basis(Vector3.RIGHT, MOST_TILT * n / STEPS)
			var least := Vector3.ZERO
			var still := turn * ankle - ankle
			for p: Vector3 in edge:
				var at := (p + still).lerp(turn * p, edge[p])
				if at.y < least.y or n == 0 and at.y < 0.03 and at.z > least.z:
					least = at
			lows.append(least)

	## Where the foot touches the floor with its toes `tilt` radians up, from its middle.
	func lowest(tilt: float) -> Vector3:
		var n := clampf(tilt / MOST_TILT, 0.0, 1.0) * (lows.size() - 1)
		return lows[int(n)].lerp(lows[mini(int(n) + 1, lows.size() - 1)], n - int(n))

	## Under the toes, with skin all around that comes down to the floor before and behind it.
	func _find_crease() -> void:
		const ROOM := 1  # cells to every side
		const PAD := 7
		crease = heart
		var most := 0.0
		for j in range(PAD, int(length * 0.35)):
			for i in range(ROOM, width - ROOM):
				var high := INF
				for y in range(j - ROOM, j + ROOM + 1):
					for x in range(i - ROOM, i + ROOM + 1):
						var here := low[x + y * width]
						high = minf(high, here if here < INF else -1.0)
				var toes := INF
				var ball := INF
				for n in range(ROOM + 1, PAD + 1):
					toes = minf(toes, low[i + (j - n) * width])
					ball = minf(ball, low[i + (j + n) * width])
				if high - maxf(toes, ball) > most:
					most = high - maxf(toes, ball)
					crease = origin + Vector2(i + 0.5, j + 0.5) * CELL

	func _find_heart() -> void:
		const REACH := 5  # cells
		var most := 0
		var sum := Vector2.ZERO
		var ties := 0
		var first := Vector2.ZERO
		for j in length:
			for i in width:
				var near := 0
				for y in range(maxi(0, j - REACH), mini(length, j + REACH + 1)):
					for x in range(maxi(0, i - REACH), mini(width, i + REACH + 1)):
						near += int(low[x + y * width] < 0.06)
				if near > most:
					most = near
					first = Vector2(i, j)
					sum = Vector2.ZERO
					ties = 0
				# A heel that is just as solid would pull the middle into the arch.
				if near == most and first.distance_to(Vector2(i, j)) <= REACH * 2:
					sum += Vector2(i + 0.5, j + 0.5)
					ties += 1
		heart = origin + sum / maxi(1, ties) * CELL

	## How high the middle of a ball of radius `r` can go there before it touches skin.
	func room(x: float, z: float, r: float) -> float:
		var high := 0.14  # up between two toes, but not out of the other side
		var cells := ceili(r / CELL) + 1
		for j in range(-cells, cells + 1):
			for i in range(-cells, cells + 1):
				# The skin may be anywhere in its cell.
				var away := maxf(0.0, Vector2(i, j).length() - 0.75) * CELL
				if away < r:
					var skin := under(x + i * CELL, z + j * CELL)
					if skin < INF:
						high = minf(high, skin - sqrt(r * r - away * away))
		return high

	## From one edge of the sole to the other, `z` along it.
	func across(z: float) -> Vector2:
		var out := Vector2(INF, -INF)
		for i in width:
			var x := origin.x + (i + 0.5) * CELL
			if under(x, z) < 0.25:
				out = Vector2(minf(out.x, x), maxf(out.y, x))
		return out if out.x < INF else Vector2.ZERO

	## The four deepest places for a ball of radius `r` under and between her toes, side by side.
	func gaps(r: float) -> Array[Vector2]:
		var out: Array[Vector2] = []
		for n in 4:
			var best := heart
			var most := -INF
			for j in range(4, 15):
				var z := origin.y + (j + 0.5) * CELL
				var row := across(z)
				for step in 5:
					var x := lerpf(row.x, row.y, 0.14 + 0.18 * n + 0.036 * step)
					var high := room(x, z, r) if under(x, z) < INF else -INF
					if high > most:
						most = high
						best = Vector2(x, z)
			out.append(best)
		return out

	## Height of the underside there, or INF beside the foot.
	func under(x: float, z: float) -> float:
		var i := floori((x - origin.x) / CELL)
		var j := floori((z - origin.y) / CELL)
		return low[i + j * width] if i >= 0 and j >= 0 and i < width and j < length else INF


## Position relative to a foot at `centre` facing `yaw`. x is across, y is along.
static func to_local(p: Vector3, centre: Vector3, yaw: float) -> Vector2:
	var d := (p - centre).rotated(Vector3.UP, -yaw)
	return Vector2(d.x, d.z)


## How high the skin above `p` is once the foot stands flat, or INF beside the foot.
static func under(p: Vector3, centre: Vector3, yaw: float, side := 1) -> float:
	var l := to_local(p, centre, yaw)
	if soles[side] != null:
		return soles[side].under(l.x / Kitchen.K, l.y / Kitchen.K) * Kitchen.K
	return 0.0 if absf(l.x) <= HALF.x and absf(l.y) <= HALF.y else INF


## Where the foot has to come down for the ball of it to land on `p`.
static func landing(p: Vector3, yaw: float, side := 1) -> Vector3:
	if soles[side] == null:
		return p
	var to: Vector2 = soles[side].heart * Kitchen.K
	return p - Vector3(to.x, 0, to.y).rotated(Vector3.UP, yaw)


## Where the foot has to come down for the crease under its toes to be over `p`.
static func over_crease(p: Vector3, yaw: float, side := 1) -> Vector3:
	var to: Vector2 = soles[side].crease * Kitchen.K
	return p - Vector3(to.x, 0, to.y).rotated(Vector3.UP, yaw)


static func contains(p: Vector3, centre: Vector3, yaw: float, side := 1) -> bool:
	return under(p, centre, yaw, side) != INF


## Share of each body part that the sole presses on. `parts` holds points along each
## part. Whatever fits under the arch or between the toes stays free.
static func coverage(parts: Array, centre: Vector3, yaw: float, side := 1) -> Array[float]:
	var out: Array[float] = []
	for part in parts.size():
		var points: PackedVector3Array = parts[part]
		var hit := 0.0
		var all := 0.0
		for i in maxi(1, points.size() - 1):
			var a := points[i]
			var b := points[mini(i + 1, points.size() - 1)]
			var steps := maxi(1, ceili(a.distance_to(b) / GAP))
			for n in steps + 1:
				var p := a.lerp(b, float(n) / steps)
				var top: float = p.y - centre.y + THICK[part]
				all += 1.0
				if absf(p.y - centre.y) < 3.0 and under(p, centre, yaw, side) < top:
					hit += 1.0
		out.append(hit / all)
	return out


## Shortest way out from under the foot: flat, and as long as it is far.
static func way_out(p: Vector3, centre: Vector3, yaw: float, side := 1) -> Vector3:
	var l := to_local(p, centre, yaw)
	if soles[side] == null:
		var dx := HALF.x - absf(l.x)
		var dz := HALF.y - absf(l.y)
		var dir := Vector3(signf(l.x) if l.x != 0.0 else 1.0, 0, 0) * dx
		if dz < dx:
			dir = Vector3(0, 0, signf(l.y) if l.y != 0.0 else 1.0) * dz
		return dir.rotated(Vector3.UP, yaw)
	var best := Vector3.RIGHT
	var nearest := INF
	for i in 24:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 24.0)
		# From far away inwards, or a gap between two toes would pass for the edge.
		var far := HALF.y * 2.5
		while far > 0.0 and not contains(p + dir * far, centre, yaw, side):
			far -= 0.2
		if far < nearest:
			nearest = far
			best = dir
	return best * maxf(nearest, 0.01)


## Your head may not get up into a foot that stands there: out from under it, fast but not at once.
static func keep_out(player: Player, foot: Transform3D, side: int, dt: float) -> void:
	var flat := Vector3(1, 0, 1)
	var yaw := foot.basis.get_euler().y
	if contains(player.head() * flat, foot.origin * flat, yaw, side):
		player.global_position += way_out(player.head() * flat, foot.origin * flat, yaw, side).normalized() * 22.0 * dt


## From her toes to her heel, for a foot facing `yaw`.
static func heel_way(yaw: float) -> Vector3:
	return Vector3.BACK.rotated(Vector3.UP, yaw)
