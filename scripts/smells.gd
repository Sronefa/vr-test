class_name Smells
extends Node3D
## What she took off at the front door: one boot standing, one on its side, and a worn
## sock. The last two can be crawled into. They are the best cover in the room, and the
## worst place to stay.

const LEATHER := Color("4a3140")
const LINING := Color("c79a86")
const KNIT := Color("f1e6dc")
const KNIT_STRIPE := Color("e58aa6")
const GRIME := Color("a08c7c")
## Where her socks lie, in layout units, and which way they point.
const SOCKS := [[Vector3(-2.6, 0, 25.6), 0.0], [Vector3(-1.0, 0, 88.2), PI], [Vector3(49.0, 0, 36.0), 0.0]]
const SEGMENTS := 18
const THICK := 0.12  # layout units, of leather

## True while you are in one of her socks. It then makes as much room as its cloth can stretch.
var sock_open := false
## The one you are in, or were in last. The first of them lies in the kitchen.
var sock: Sock
var socks: Array[Sock] = []

## Each has a line from its mouth to its deepest point, in metres.
var places: Array[Dictionary] = []


## In layout units, along the wall by the door, where she never needs to walk.
func build(kitchen: Kitchen) -> void:
	kitchen.add_child(self)
	var leather := Toon.room(Toon.Kind.PAINT, LEATHER)
	var lining := Toon.room(Toon.Kind.CLOTH, LINING, LINING.lightened(0.15), 0.5)
	# On its side: in through the shaft, then round the heel to the toes.
	var fallen := [Vector3(7.2, 0, 26.2), Vector3(8.6, 0, 26.2), Vector3(10.0, 0, 26.2), Vector3(11.1, 0, 26.0),
		Vector3(11.8, 0, 25.3), Vector3(12.0, 0, 24.3), Vector3(12.0, 0, 23.3), Vector3(12.0, 0, 22.5), Vector3(12.0, 0, 22.0)]
	_hideout("boot", fallen, [1.05, 1.0, 0.95, 1.0, 1.0, 0.95, 0.8, 0.6, 0.3],
		[1.55, 1.45, 1.35, 1.35, 1.3, 1.15, 1.1, 0.9, 0.45], leather, lining, 1.0, kitchen)
	_part(Toon.bevel(Vector3(0.45, 2.1, 5.6), leather), Vector3(13.2, 1.05, 24.6))  # sole
	_part(Toon.bevel(Vector3(1.0, 1.6, 1.7), leather), Vector3(13.8, 0.9, 26.5))  # heel
	kitchen._cover(Rect2(7.2 * Kitchen.K, 21.8 * Kitchen.K, 6.3 * Kitchen.K, 6.0 * Kitchen.K), 2.2 * Kitchen.K, Vector3(-1, 0, 0))
	kitchen._keep_off(7.2, 21.8, 7.2, 6.0)
	kitchen._shades.append([Rect2(7.2, 22.0, 7.2, 5.8), 0.0])
	# The other one still stands where she stepped out of it.
	var standing := [Vector3(14.6, 0.95, 26.0), Vector3(15.0, 1.1, 26.0), Vector3(16.0, 1.3, 26.0), Vector3(17.2, 1.5, 26.0),
		Vector3(18.2, 2.1, 26.0), Vector3(18.6, 3.2, 26.0), Vector3(18.6, 4.6, 26.0), Vector3(18.7, 6.0, 26.0)]
	_tube(standing, [0.35, 0.8, 1.05, 1.1, 1.1, 1.0, 1.0, 1.05], [0.3, 0.6, 0.9, 1.1, 1.3, 1.25, 1.3, 1.4],
		Vector3.BACK, leather, lining)
	_part(Toon.bevel(Vector3(5.4, 0.4, 2.1), leather), Vector3(17.1, 0.3, 26.0))
	_part(Toon.bevel(Vector3(1.6, 1.0, 1.8), leather), Vector3(19.0, 0.5, 26.0))
	var solid := BoxShape3D.new()
	solid.size = Vector3(5.6, 6.0, 2.2) * Kitchen.K
	_wall(solid, Vector3(17.2, 3.0, 26.0) * Kitchen.K)
	kitchen._keep_off(14.4, 24.9, 5.6, 2.2)
	kitchen._shades.append([Rect2(14.4, 24.9, 5.6, 2.2), 0.0])
	var top := Vector3(18.7, 6.0, 26.0) * Kitchen.K
	places.append({name = "standing boot", line = PackedVector3Array([top, top]), wide = PackedFloat32Array([0.0, 0.0]), strength = 0.8})
	# Pulled off and dropped: one here, one between her bed and the wardrobe, and one where
	# she watches television.
	for lies: Array in SOCKS:
		_drop(kitchen, lies[0], lies[1])
	sock = socks[0]


func _drop(kitchen: Kitchen, at: Vector3, turn: float) -> void:
	var one := Sock.new(self)
	one.home = Transform3D(Basis(Vector3.UP, turn), at * Kitchen.K)
	one.room = Kitchen.room_of(one.home.origin)
	kitchen.add_child(one)
	one.rest()
	kitchen.cloth.add_sock(one)
	socks.append(one)
	places.append({name = "sock", line = one.line(), wide = one.wide(), strength = 0.9, sock = one})
	var area := one.area()
	kitchen._cover(area, 1.5 * Kitchen.K, -one.way())
	kitchen._keep_off(area.position.x / Kitchen.K, area.position.y / Kitchen.K, area.size.x / Kitchen.K, area.size.y / Kitchen.K)
	kitchen._shades.append([Rect2(area.position / Kitchen.K, area.size / Kitchen.K), 0.0])


## The worst smell at `pos`: how strong, the spot that pulls you in, and what you are inside of.
func at(pos: Vector3) -> Dictionary:
	var best := {strength = 0.0, from = Vector3.INF, inside = ""}
	for p in places:
		var line: PackedVector3Array = p.line
		if p.has("sock") and p.sock.carried:
			# In the air, or on her foot. Then only whoever is in it still smells it.
			if p.sock.rider:
				return {strength = p.strength, from = p.sock.mouth(), inside = p.name}
			continue
		var hit := _nearest(p, pos)
		var here: float = Mind.fade(p.strength * 0.6, pos.distance_to(line[0]), 6.0 * Kitchen.K)
		var from := line[0]
		var inside := ""
		if hit.beyond <= 0.0:
			here = p.strength * lerpf(0.65, 1.0, hit.along)
			from = line[line.size() - 1]
			inside = p.name
		if here > best.strength:
			best = {strength = here, from = from, inside = inside}
	return best


## From the opening to the deepest point. There are several socks: this is the one you are in.
func line(place: String) -> PackedVector3Array:
	if place == "sock":
		return sock.line()
	for p in places:
		if p.name == place:
			return p.line
	return PackedVector3Array()


## Where sweat still beads in her socks.
func sweat_spots() -> Array:
	var out := []
	for one in socks:
		for at: Vector3 in [Vector3(0.2, 0, 0.3), Vector3(3.2, 0, -0.4)]:
			out.append(one.home * (at * Kitchen.K) + Vector3(0, 0.4, 0))
	return out


## The sock that can stretch to `p`, or null.
func sock_at(p: Vector3) -> Sock:
	for place in places:
		if place.has("sock") and not place.sock.carried and _nearest(place, p).beyond <= 0.0:
			return place.sock
	return null


## Called with where you are. From outside you run into a sock as it lies there. Once you
## have crawled in, only the end of the stretch stops you.
func open_sock(p: Vector3) -> void:
	var at := sock_at(p)
	sock_open = false
	for one in socks:
		one.feel(p, one == at)
		if one.open:
			sock_open = true
			sock = one


func _nearest(p: Dictionary, pos: Vector3) -> Dictionary:
	var line: PackedVector3Array = p.line
	var best := {beyond = INF, along = 0.0}
	for i in line.size() - 1:
		var on := Geometry3D.get_closest_point_to_segment(pos, line[i], line[i + 1])
		var part := line[i].distance_to(line[i + 1])
		var t := on.distance_to(line[i]) / part if part > 0.0 else 0.0
		var gap := Vector2(pos.x - on.x, pos.z - on.z).length() - lerpf(p.wide[i], p.wide[i + 1], t)
		if pos.y > on.y * 2.4:
			gap = maxf(gap, 0.1)
		# In front of the mouth is not inside.
		if i == 0 and t <= 0.0:
			gap = maxf(gap, 0.1)
		if gap < best.beyond:
			best = {beyond = gap, along = (i + t) / (line.size() - 1)}
	return best


func _hideout(place: String, line: Array, high: Array, wide: Array, outside: Material, inside: Material,
		strength: float, kitchen: Kitchen) -> void:
	var raised := []
	for i in line.size():
		raised.append(line[i] + Vector3(0, high[i] * 0.8, 0))
	var walls := ConcavePolygonShape3D.new()
	walls.set_faces(_tube(raised, high, wide, Vector3.UP, outside, inside))
	_wall(walls, Vector3.ZERO)
	var metres := PackedVector3Array()
	var half := PackedFloat32Array()
	for i in line.size():
		metres.append(raised[i] * Kitchen.K)
		half.append(wide[i] * Kitchen.K)
	places.append({name = place, line = metres, wide = half, strength = strength})


func _wall(form: Shape3D, pos: Vector3) -> CollisionShape3D:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.position = pos
	var shape := CollisionShape3D.new()
	shape.shape = form
	body.add_child(shape)
	add_child(body)
	return shape


func _part(node: MeshInstance3D, pos: Vector3) -> void:
	node.position = pos * Kitchen.K
	node.scale *= Kitchen.K
	add_child(node)


## A hollow shape along a line, closed at the end where it gets narrow. `axis` is the
## direction that stays the same all along it, and `along_axis` and `across` are half
## sizes. Nothing goes below the floor, so it lies flat. In layout units. Returns its
## triangles in metres. Without materials nothing is drawn.
func _tube(line: Array, along_axis: Array, across: Array, axis: Vector3, outside: Material,
		inside: Material) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for layer in 2:
		var thin := THICK if layer == 1 else 0.0
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings := []
		for i in line.size():
			var ahead: Vector3 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
			var side := ahead.cross(axis).normalized()
			var ring := []
			for s in SEGMENTS:
				var angle := TAU * s / SEGMENTS
				var out := axis * sin(angle) * maxf(0.05, along_axis[i] - thin) + side * cos(angle) * maxf(0.05, across[i] - thin)
				var p: Vector3 = line[i] + out
				p.y = maxf(p.y, thin * 0.1)
				ring.append(p)
			rings.append(ring)
		var ways := -1.0 if layer == 1 else 1.0
		for i in rings.size() - 1:
			for s in SEGMENTS:
				var n := (s + 1) % SEGMENTS
				_quad(st, [rings[i][s], rings[i][n], rings[i + 1][n], rings[i + 1][s]], (line[i] + line[i + 1]) / 2.0, ways)
		var last: int = rings.size() - 1
		# The wide end is open. Close whichever end is narrow.
		var shut: int = last if across[last] < across[0] else 0
		for s in SEGMENTS:
			_quad(st, [rings[shut][s], rings[shut][(s + 1) % SEGMENTS], line[shut], line[shut]],
				line[1] if shut == 0 else line[last - 1], ways)
		if layer == 0:
			_rim(st, line, along_axis, across, axis, last - shut)
		st.index()
		st.generate_normals()
		var mesh := st.commit()
		faces.append_array(mesh.get_faces())
		if outside != null:
			add_child(Toon.mesh(mesh, outside if layer == 0 else inside))
	return faces


## The edge between the outside and the inside of the opening.
func _rim(st: SurfaceTool, line: Array, along_axis: Array, across: Array, axis: Vector3, at_end: int) -> void:
	var other: int = 1 if at_end == 0 else at_end - 1
	var side: Vector3 = (line[other] - line[at_end]).normalized().cross(axis).normalized()
	for s in SEGMENTS:
		var corners := []
		for pair: Array in [[s, 0.0], [s + 1, 0.0], [s + 1, THICK], [s, THICK]]:
			var angle: float = TAU * pair[0] / SEGMENTS
			var p: Vector3 = line[at_end] + axis * sin(angle) * (along_axis[at_end] - pair[1]) + side * cos(angle) * (across[at_end] - pair[1])
			p.y = maxf(p.y, pair[1] * 0.1)
			corners.append(p)
		_quad(st, corners, line[other], 1.0)


## Two triangles that face away from `centre`, or toward it when `ways` is negative.
func _quad(st: SurfaceTool, c: Array, centre: Vector3, ways: float) -> void:
	for tri: Array in [[c[0], c[1], c[2]], [c[0], c[2], c[3]]]:
		var normal: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0])
		if normal.length() < 0.00001:
			continue
		if normal.dot((tri[0] + tri[1] + tri[2]) / 3.0 - centre) * ways < 0.0:
			tri = [tri[0], tri[2], tri[1]]
		for p: Vector3 in tri:
			st.set_smooth_group(0)
			st.add_vertex(p * Kitchen.K)
