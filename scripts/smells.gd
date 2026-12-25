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
const SEGMENTS := 18
const THICK := 0.12  # layout units, of leather

## The sock as it lies there, from its mouth to its toes: how far along in layout units, then
## in metres for a 3 cm player its height, half its width, how deep its folds are, and how
## far it bends to the side.
const SOCK := [[-7.4, 1.75, 2.3, 0.03, 0.75], [-7.0, 1.7, 2.35, 0.06, 0.7], [-6.4, 1.05, 2.45, 0.2, 0.55], [-5.6, 0.62, 2.35, 0.3, 0.25],
	[-4.4, 0.55, 2.1, 0.3, -0.1], [-3.2, 0.72, 3.0, 0.24, 0.1], [-2.2, 0.55, 2.7, 0.17, 0.05], [-0.8, 0.46, 2.3, 0.13, -0.1],
	[0.4, 0.44, 2.4, 0.1, -0.15], [1.2, 0.4, 2.3, 0.08, -0.1], [1.75, 0.3, 1.75, 0.04, 0.0], [2.05, 0.2, 1.05, 0.0, 0.0], [2.2, 0.08, 0.3, 0.0, 0.0]]
const YARN := 0.06  # how thick it is, in metres
const RINGS := 88
const AROUND := 56  # points, of which 40 are on the upper side

## True while you are in the sock. It then makes as much room as its cloth can stretch.
var sock_open := false
var _sock_walls: Array[CollisionShape3D] = []  # as it lies there, and stretched as far as it goes
var _sock_z: Array[Vector2] = []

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
	# Pulled off and dropped. What you can crawl through is as wide as the cloth stretches.
	var sock := [Vector3(-7.4, 0, 25.2), Vector3(-6.6, 0, 25.3), Vector3(-5.4, 0, 25.5), Vector3(-4.0, 0, 25.6), Vector3(-2.6, 0, 25.6),
		Vector3(-1.2, 0, 25.6), Vector3(0.0, 0, 25.6), Vector3(1.0, 0, 25.6), Vector3(1.7, 0, 25.6), Vector3(2.1, 0, 25.6)]
	for p: Vector3 in sock:
		_sock_z.append(Vector2(p.x, p.z))
	_hideout("sock", sock, [0.62, 0.7, 0.55, 0.62, 0.72, 0.6, 0.55, 0.5, 0.36, 0.14],
		[1.3, 1.35, 1.2, 1.3, 1.35, 1.3, 1.3, 1.25, 0.95, 0.4], null, null, 0.9, kitchen)
	_lay_sock(kitchen.cloth)
	kitchen._cover(Rect2(-7.4 * Kitchen.K, 24.2 * Kitchen.K, 9.5 * Kitchen.K, 2.8 * Kitchen.K), 1.5 * Kitchen.K, Vector3(-1, 0, 0))
	kitchen._keep_off(-7.4, 24.2, 9.5, 2.8)
	kitchen._shades.append([Rect2(-7.4, 24.2, 9.5, 2.8), 0.0])


## The worst smell at `pos`: how strong, the spot that pulls you in, and what you are inside of.
func at(pos: Vector3) -> Dictionary:
	var best := {strength = 0.0, from = Vector3.INF, inside = ""}
	for p in places:
		var line: PackedVector3Array = p.line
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


## From the opening to the deepest point.
func line(place: String) -> PackedVector3Array:
	for p in places:
		if p.name == place:
			return p.line
	return PackedVector3Array()


## Where sweat still beads in the sock.
func sweat_spots() -> Array:
	return [Vector3(-2.4, 0, 25.9) * Kitchen.K + Vector3(0, 0.4, 0), Vector3(0.6, 0, 25.2) * Kitchen.K + Vector3(0, 0.4, 0)]


## Whether `p` is somewhere the sock can stretch to.
func in_sock(p: Vector3) -> bool:
	for place in places:
		if place.name == "sock":
			return _nearest(place, p).beyond <= 0.0
	return false


## Called with where you are. From outside you run into the sock as it lies there. Once you
## have crawled in, only the end of the stretch stops you.
func open_sock(p: Vector3) -> void:
	var open := in_sock(p)
	if open and not sock_open:
		var form := _sock_form(p.x / Kitchen.K)
		var k := Kitchen.K / 2.85
		open = absf(p.z - form.z) < form.half - 0.15 and p.y < maxf(0.3, form.high * k * 0.8)
	sock_open = open
	if _sock_walls[0].disabled != open or _sock_walls[1].disabled == open:
		_sock_walls[0].disabled = open
		_sock_walls[1].disabled = not open
		_yarn.set_shader_parameter("inside", open)


## The sock at `x` in layout units: the middle in metres, height, half width and folds.
func _sock_form(x: float) -> Dictionary:
	var i := 0
	while i < SOCK.size() - 2 and SOCK[i + 1][0] < x:
		i += 1
	var a: Array = SOCK[i]
	var b: Array = SOCK[i + 1]
	var before: Array = SOCK[maxi(i - 1, 0)]
	var after: Array = SOCK[mini(i + 2, SOCK.size() - 1)]
	var t := clampf((x - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	var out := {}
	for n: Array in [["high", 1], ["half", 2], ["folds", 3], ["bend", 4]]:
		out[n[0]] = cubic_interpolate(a[n[1]], b[n[1]], before[n[1]], after[n[1]], t)
	var j := 0
	while j < _sock_z.size() - 2 and _sock_z[j + 1].x < x:
		j += 1
	out.z = lerpf(_sock_z[j].y, _sock_z[j + 1].y, clampf((x - _sock_z[j].x) / (_sock_z[j + 1].x - _sock_z[j].x), 0.0, 1.0)) * Kitchen.K + out.bend * Kitchen.K / 2.85
	out.half *= Kitchen.K / 2.85
	return out


var _yarn := Cloth.paint(Cloth.Mode.TUBE)


## Knitted cloth that keeps a little of the shape of her foot: slouching folds at the leg,
## a bulge for the heel, and flat where her toes were.
func _lay_sock(cloth: Cloth) -> void:
	var k := Kitchen.K / 2.85
	var st := Cloth.begin()
	var solid := Cloth.begin()
	var from: float = SOCK[0][0]
	var to: float = SOCK[SOCK.size() - 1][0]
	var layers := []
	for layer in 3:  # the outside, the lining, and what you bump into
		var points := []
		for i in RINGS + 1:
			var x := lerpf(from, to, float(i) / RINGS)
			var m := (x - from) * Kitchen.K  # metres from the mouth
			var form := _sock_form(x)
			var thin := YARN * float(layer == 1)
			var row := []
			for j in AROUND + 1:
				var above := j <= 40
				# From one edge over the top to the other, and back along the floor.
				var a := PI * j / 40.0 if above else PI * (1.0 + (j - 40) / 16.0)
				var half: float = form.half - thin * k
				var z := cos(a) * half
				var y := 0.004 + 0.026 * float(layer == 1)
				var crease := 1.0
				if above:
					var fold := 0.6 * sin(m * 1.7 + 0.8 * sin(z * 0.9 + m * 0.3)) + 0.4 * sin(m * 3.1 - z * 1.1 + 1.0)
					fold += 0.5 * sin(z * 2.3 + sin(m * 0.8) * 1.5)
					# Folds are sharp on top and wide in between.
					fold = 1.5 * pow(clampf(fold * 0.4 + 0.5, 0.0, 1.0), 1.6) - 0.5
					crease = lerpf(1.0, 0.8 + 0.2 * smoothstep(-0.5, 0.6, fold), minf(1.0, form.folds * 8.0))
					# The opening has slumped to one side.
					var slump := smoothstep(4.0, 0.0, m) * (0.22 * sin(a * 2.0) - 0.12 * sin(a * 3.0 + 0.6))
					var high: float = form.high * (1.0 + slump) + form.folds * fold
					y += maxf(0.02, high * pow(sin(a), 0.55) - thin) * k * float(j > 0 and j < 40)
				if i == RINGS:
					z *= 0.02
					y = 0.03
				if layer == 2:
					row.append(Cloth.knot(Vector3(x * Kitchen.K, y * 0.9, form.z + z * 0.94), Vector2.ZERO, Vector2.ZERO, Color.WHITE))
					continue
				var middle := minf(0.25, form.high * 0.4) * k
				row.append(Cloth.knot(Vector3(x * Kitchen.K, y, form.z + z), Vector2(m, a * form.half), Vector2(form.z, middle),
					Color(_dye(x, z / maxf(0.1, form.half), above, layer == 1) * crease, float(layer))))
			points.append(row)
		if layer == 2:
			Cloth.weave(solid, points)
		else:
			layers.append(points)
			Cloth.weave(st, points, layer == 1)
	# The edge of the opening.
	Cloth.weave(st, [layers[1][0], layers[0][0]])
	var node := Cloth.finish(st, _yarn)
	_yarn.set_shader_parameter("thick", YARN)
	_yarn.set_shader_parameter("bands", Vector4(0.7, 1.5, 2.1, 2.9) * k)
	_yarn.set_shader_parameter("band_color", KNIT_STRIPE)
	add_child(node)
	cloth.add(_yarn, node.mesh.get_aabb())
	var walls := ConcavePolygonShape3D.new()
	walls.backface_collision = true
	walls.set_faces(solid.commit().get_faces())
	_sock_walls[0] = _wall(walls, Vector3.ZERO)
	_sock_walls[1].disabled = true


## Pink at the heel and the toes, and grey where she walked on it.
func _dye(x: float, across: float, above: bool, lining: bool) -> Color:
	var heel := smoothstep(1.0, 0.8, Vector2((x + 3.2) / 1.25, (across - 1.0) / 0.95).length())
	var toes := smoothstep(0.62, 0.72, x)
	var c := KNIT.lerp(KNIT_STRIPE, maxf(heel, toes))
	var worn := smoothstep(-3.8, -2.6, x) * (0.22 if above else 0.6) * (0.6 + 0.4 * sin(x * 5.0 + across * 4.0))
	if lining:
		worn = 0.25 + 0.35 * smoothstep(-2.0, 1.5, x)
	return c.lerp(GRIME, worn)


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
	var stretched := _wall(walls, Vector3.ZERO)
	if outside == null:
		_sock_walls = [null, stretched]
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
