class_name Footprint
extends RefCounted
## Geometry of a giant sole against a tiny body, on the floor plane.

## Half width and half length, in metres.
static var HALF: Vector2:
	get: return Vector2(1.0, 2.5) * Kitchen.K
const DIVE := 1.6  # how far a standing player gets thrown clear of the foot


## Position relative to a foot at `centre` facing `yaw`. x is across, y is along.
static func to_local(p: Vector3, centre: Vector3, yaw: float) -> Vector2:
	var d := (p - centre).rotated(Vector3.UP, -yaw)
	return Vector2(d.x, d.z)


static func contains(p: Vector3, centre: Vector3, yaw: float) -> bool:
	var l := to_local(p, centre, yaw)
	return absf(l.x) <= HALF.x and absf(l.y) <= HALF.y


## Share of each body part that is under the sole. `parts` holds sample points.
static func coverage(parts: Array, centre: Vector3, yaw: float) -> Array[float]:
	var out: Array[float] = []
	for points: PackedVector3Array in parts:
		var hit := 0
		for p in points:
			if contains(p, centre, yaw) and absf(p.y - centre.y) < 3.0:
				hit += 1
		out.append(float(hit) / points.size())
	return out


## Shortest way out from under the foot, as a flat unit vector.
static func way_out(p: Vector3, centre: Vector3, yaw: float) -> Vector3:
	var l := to_local(p, centre, yaw)
	var dx := HALF.x - absf(l.x)
	var dz := HALF.y - absf(l.y)
	var dir := Vector3(signf(l.x) if l.x != 0.0 else 1.0, 0, 0)
	if dz < dx:
		dir = Vector3(0, 0, signf(l.y) if l.y != 0.0 else 1.0)
	return dir.rotated(Vector3.UP, yaw)
