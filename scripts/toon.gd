class_name Toon
extends RefCounted
## Shared cel-shaded materials.

const SHADER := preload("res://shaders/toon.gdshader")
const SHADER_DOLL := preload("res://shaders/toon_doll.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")

const ROOM := preload("res://shaders/room.gdshader")
const ROOM_STILL := [preload("res://shaders/room_0.gdshader"), preload("res://shaders/room_1.gdshader"),
	preload("res://shaders/room_2.gdshader"), preload("res://shaders/room_3.gdshader"), preload("res://shaders/room_4.gdshader")]
const ROOM_OLD := preload("res://shaders/room_old.gdshader")
enum Kind { PAINT, WOOD, TILES, METAL, CLOTH, PAPER, PICTURE }
const PROPS := "res://props/props.glb"
const PROPS_COLORS := preload("res://props/props_colors.png")
const THINGS := "res://props/things.glb"
const THINGS_COLORS := preload("res://props/things_colors.png")

static var _cache := {}
static var _noise: ImageTexture
static var _props := {}
static var _things := {}
static var _things_look: ShaderMaterial
static var _still := {}  # for each material made by room(): its versions for what never moves


static func mat(color: Color, outline := 0.0, stripe := Color.WHITE, stripe_size := 0.0) -> ShaderMaterial:
	var key := [color, outline, stripe, stripe_size]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("stripe", stripe)
	m.set_shader_parameter("stripe_size", stripe_size)
	if outline > 0.0:
		var o := ShaderMaterial.new()
		o.shader = OUTLINE
		o.set_shader_parameter("width", outline)
		m.next_pass = o
	_cache[key] = m
	return m


## Gives everything below `root` that was made with mat() the light of the dollhouse, which
## has walls too big to light them by their corners.
static func in_doll(root: Node) -> void:
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var from := m.material_override as ShaderMaterial
		if from == null or from.shader != SHADER:
			continue
		var key := ["doll", from]
		if not _cache.has(key):
			var out := from.duplicate() as ShaderMaterial
			out.shader = SHADER_DOLL
			_cache[key] = out
		m.material_override = _cache[key]


## A surface of the house. `size` is that of a tile or stripe, in layout units.
static func room(kind: Kind, color: Color, second := Color.WHITE, size := 0.0) -> ShaderMaterial:
	var key := ["room", Kitchen.K, kind, color, second, size]
	if _cache.has(key):
		return _cache[key]
	if _noise == null:
		var source := FastNoiseLite.new()
		source.seed = 3
		source.frequency = 0.03
		source.fractal_octaves = 4
		var image := source.get_seamless_image(256, 256)
		image.generate_mipmaps()
		_noise = ImageTexture.create_from_image(image)
	var m := ShaderMaterial.new()
	m.shader = ROOM
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("second", second)
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("unit", Kitchen.K)
	m.set_shader_parameter("noise", _noise)
	_cache[key] = m
	return m


static func is_room(m: Material) -> bool:
	return m is ShaderMaterial and m.shader == ROOM


## The version of a room() material for what never moves and is lit by `room`: one of
## HouseLight.ROOMS, or -1 for the mouse hole. Far less work for the headset.
static func still(m: ShaderMaterial, room: int) -> ShaderMaterial:
	var versions: Dictionary = _still.get_or_add(m, {})
	if not versions.has(room):
		var out := m.duplicate() as ShaderMaterial
		out.shader = ROOM_OLD if room < 0 else ROOM_STILL[room]
		versions[room] = out
	return versions[room]


## Changes a room() material and all of its versions.
static func tell(m: ShaderMaterial, what: String, value: Variant) -> void:
	m.set_shader_parameter(what, value)
	for version: ShaderMaterial in _still.get(m, {}).values():
		version.set_shader_parameter(what, value)


## A modelled object from props/props.glb, in layout units, standing on its origin. They
## share one picture and one material, so all of them together cost a single draw.
static func prop(name: String) -> MeshInstance3D:
	if _props.is_empty():
		_props = _meshes_of(PROPS)
	var m := room(Kind.PICTURE, Color.WHITE)
	m.set_shader_parameter("picture", PROPS_COLORS)
	return mesh(_props[name], m)


## The same from props/things.glb, which tools/things.py makes: her shoes, the controller,
## the lucky cat, the headphones and the figures.
static func thing(name: String) -> MeshInstance3D:
	if _things.is_empty():
		_things = _meshes_of(THINGS)
		_things_look = room(Kind.PICTURE, Color.WHITE).duplicate()
		_things_look.set_shader_parameter("picture", THINGS_COLORS)
	return mesh(_things[name], _things_look)


static func _meshes_of(path: String) -> Dictionary:
	var out := {}
	var file := (load(path) as PackedScene).instantiate()
	for m: MeshInstance3D in file.find_children("*", "MeshInstance3D", true, false):
		out[String(m.name)] = m.mesh
	file.free()
	return out


## A box with narrow slanted edges, which catch the light.
static func bevel(size: Vector3, material: Material, cut := 0.12) -> MeshInstance3D:
	cut = minf(cut, minf(size.x, minf(size.y, size.z)) * 0.2)
	var h := size / 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in 3:
		var b := (a + 1) % 3
		var c := (a + 2) % 3
		for s: float in [-1.0, 1.0]:
			var face := PackedVector3Array()
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := Vector3.ZERO
				p[a] = s * h[a]
				p[b] = corner.x * (h[b] - cut)
				p[c] = corner.y * (h[c] - cut)
				face.append(p)
			_facet(st, face, 0.0)
			for t: float in [-1.0, 1.0]:
				var strip := PackedVector3Array()
				for step: Vector2 in [Vector2(0, -1), Vector2(0, 1), Vector2(1, 1), Vector2(1, -1)]:
					var p := Vector3.ZERO
					p[a] = s * (h[a] - cut * step.x)
					p[b] = t * (h[b] - cut * (1.0 - step.x))
					p[c] = step.y * (h[c] - cut)
					strip.append(p)
				_facet(st, strip, 1.0)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var tip := PackedVector3Array()
				for a in 3:
					var p := h - Vector3.ONE * cut
					p[a] = h[a]
					tip.append(p * Vector3(x, y, z))
				_facet(st, tip, 1.0)
	st.index()  # merged with other shapes, triangles without an index would get lost
	return mesh(st.commit(), material)


## A surface through several rings of points, which all have the same number of them. Each
## ring goes round once, unless it is `open`. Seen along the way from the first ring to the
## last, a ring that turns to the right shows its outside. Edges sharper than a crease stay sharp.
static func loft(rings: Array[PackedVector3Array], material: Material, open := false) -> MeshInstance3D:
	const CREASE := 0.72
	var count := rings[0].size()
	var last := count - 1 if open else count
	var bands := []  # the normal in the middle of each strip and each side of it
	for i in rings.size() - 1:
		var band := PackedVector3Array()
		for s in last:
			var n := (s + 1) % count
			var across := (rings[i][n] + rings[i + 1][n]) - (rings[i][s] + rings[i + 1][s])
			var along := (rings[i + 1][s] + rings[i + 1][n]) - (rings[i][s] + rings[i][n])
			band.append(across.cross(along).normalized())
		bands.append(band)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in bands.size():
		for s in last:
			var own: Vector3 = bands[i][s]
			var corners := []
			for c: Array in [[i, s], [i, s + 1], [i + 1, s + 1], [i + 1, s]]:
				var out := Vector3.ZERO
				for a: int in [c[0] - 1, c[0]]:
					for b: int in [c[1] - 1, c[1]]:
						if a < 0 or a >= bands.size() or open and (b < 0 or b >= last):
							continue
						var beside: Vector3 = bands[a][posmod(b, last)]
						if beside.dot(own) > CREASE:
							out += beside
				corners.append([rings[c[0]][c[1] % count], out.normalized() if out != Vector3.ZERO else own])
			for v: int in [0, 2, 1, 0, 3, 2]:
				st.set_normal(corners[v][1])
				st.set_uv(Vector2.ZERO)
				st.set_uv2(Vector2.ZERO)
				st.add_vertex(corners[v][0])
	st.index()
	return mesh(st.commit(), material)


## Something turned on a wheel. Each point of `profile` is a radius and a height. Going up
## you see it from outside, going down from inside.
static func lathe(profile: PackedVector2Array, material: Material, sides := 24) -> MeshInstance3D:
	var rings: Array[PackedVector3Array] = []
	for p in profile:
		rings.append(circle(p.x, p.y, sides))
	return loft(rings, material)


static func circle(radius: float, height: float, sides := 24) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for s in sides:
		var a := -TAU * s / sides
		ring.append(Vector3(cos(a) * radius, height, sin(a) * radius))
	return ring


## A rectangle with round corners, lying flat, with its middle at `at`.
static func slab(half: Vector2, corner: float, at: Vector3, steps := 5) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for c in 4:
		var way := Vector2([1.0, -1.0, -1.0, 1.0][c], [-1.0, -1.0, 1.0, 1.0][c])
		for i in steps:
			var a := -PI / 2.0 * (c + float(i) / (steps - 1))
			ring.append(at + Vector3(way.x * (half.x - corner) + cos(a) * corner, 0, way.y * (half.y - corner) + sin(a) * corner))
	return ring


## A round cord along some points, closed at both ends.
static func cord(points: PackedVector3Array, radius: float, material: Material, sides := 6) -> MeshInstance3D:
	var rings: Array[PackedVector3Array] = []
	var side := Vector3.ZERO
	for i in points.size():
		var ahead := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = ahead.cross(Vector3.UP if absf(ahead.y) < 0.9 else Vector3.RIGHT)
		side = (side - ahead * side.dot(ahead)).normalized()
		var up := side.cross(ahead)
		for r: float in ([0.0, 1.0] if i == 0 else ([1.0, 0.0] if i == points.size() - 1 else [1.0])):
			var ring := PackedVector3Array()
			for s in sides:
				var a := -TAU * s / sides
				ring.append(points[i] + (side * cos(a) + up * sin(a)) * maxf(radius * r, 0.0001))
			rings.append(ring)
	return loft(rings, material)


## A flat, convex piece of a shape around the origin, facing outward.
static func _facet(st: SurfaceTool, points: PackedVector3Array, corner: float) -> void:
	var normal := (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	if normal.dot(points[0]) > 0.0:
		points.reverse()  # the front of a triangle runs clockwise
	else:
		normal = -normal
	for i in range(1, points.size() - 1):
		for p: Vector3 in [points[0], points[i], points[i + 1]]:
			st.set_normal(normal)
			st.set_uv2(Vector2(corner, 0))
			st.add_vertex(p)


## One mesh for each material, from everything below `root` that moves as one with it.
## Nodes in `apart` keep their own meshes, because they move by themselves.
static func fuse(root: Node3D, apart: Array[Node] = []) -> void:
	var tools := {}
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if m.has_meta("fused") or m.mesh == null:
			continue  # and on its way out
		if apart.any(func(n: Node) -> bool: return n == m or n.is_ancestor_of(m)):
			continue
		var at := Transform3D.IDENTITY
		var n: Node = m
		while n != root:
			at = (n as Node3D).transform * at
			n = n.get_parent()
		if not tools.has(m.material_override):
			tools[m.material_override] = SurfaceTool.new()
		tools[m.material_override].append_from(m.mesh, 0, at)
		m.set_meta("fused", true)
	for material: Material in tools:
		root.add_child(mesh(tools[material].commit(), material))
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if m.has_meta("fused") and not m.is_queued_for_deletion():
			m.queue_free()


## Like fuse(), but all plain colours end up in one mesh that carries them in its points, so
## that a thing of many colours costs three draws: with an outline, that outline, and without.
static func paint(root: Node3D, apart: Array[Node] = []) -> void:
	var points := collect(root, apart)
	for width: float in points:
		root.add_child(mesh(coloured(points[width]), painted(width)))
	clear_fused(root)


## The points, normals, colours and corners of every plain colour below `root`, by the width
## of the outline. The meshes they come from are marked as fused.
static func collect(root: Node3D, apart: Array[Node] = []) -> Dictionary:
	var points := {}
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var look := m.material_override as ShaderMaterial
		if m.mesh == null or m.is_queued_for_deletion() or look == null or look.shader != SHADER or look.get_shader_parameter("painted") == true or look.get_shader_parameter("stripe_size") != 0.0:
			continue
		if apart.any(func(n: Node) -> bool: return n == m or n.is_ancestor_of(m)):
			continue
		var at := Transform3D.IDENTITY
		var n: Node = m
		while n != root:
			at = (n as Node3D).transform * at
			n = n.get_parent()
		var line := look.next_pass as ShaderMaterial
		var width := 0.0 if line == null else (0.006 if float(line.get_shader_parameter("width")) < 0.0075 else 0.01)
		if not points.has(width):
			points[width] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
		var into: Array = points[width]
		var from := m.mesh.surface_get_arrays(0)
		var first: int = into[0].size()
		var spots: PackedVector3Array = at * (from[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var ways: PackedVector3Array = Transform3D(at.basis.inverse().transposed(), Vector3.ZERO) * (from[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		for i in ways.size():
			ways[i] = ways[i].normalized()
		var tint := PackedColorArray()
		tint.resize(spots.size())
		tint.fill(look.get_shader_parameter("color"))
		var order: PackedInt32Array = PackedInt32Array(range(spots.size())) if from[Mesh.ARRAY_INDEX] == null else from[Mesh.ARRAY_INDEX]
		for i in order.size():
			order[i] += first
		into[0].append_array(spots)
		into[1].append_array(ways)
		into[2].append_array(tint)
		into[3].append_array(order)
		m.set_meta("fused", true)
	return points


## A mesh from one entry of collect().
static func coloured(points: Array) -> ArrayMesh:
	var out := ArrayMesh.new()
	if (points[0] as PackedVector3Array).is_empty():
		return out
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points[0]
	arrays[Mesh.ARRAY_NORMAL] = points[1]
	arrays[Mesh.ARRAY_COLOR] = points[2]
	arrays[Mesh.ARRAY_INDEX] = points[3]
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## What was fused goes at once, before anything else can take it for a part of `root`.
static func clear_fused(root: Node3D) -> void:
	var done := root.find_children("*", "MeshInstance3D", true, false)
	done.reverse()  # children before their parents
	for m: MeshInstance3D in done:
		if m.has_meta("fused"):
			if m.get_child_count() == 0:
				m.get_parent().remove_child(m)
			if not m.is_queued_for_deletion():
				m.queue_free()


## What coloured() is drawn with.
static func painted(width: float) -> ShaderMaterial:
	var key := ["painted", width]
	if not _cache.has(key):
		var out: ShaderMaterial = mat(Color.WHITE, width).duplicate()
		out.set_shader_parameter("painted", true)
		_cache[key] = out
	return _cache[key]


## Everything below `node` also gets the light of the lamp in the mouse hole.
static func by_lamp(node: Node) -> void:
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if m.layers != FaceGoo.HIDDEN:
			m.layers = Layers.BY_LAMP | m.layers & Layers.BLURRED


static func mesh(m: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = m
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func box(size: Vector3, material: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return mesh(b, material)


static func ball(radius: float, material: Material) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 24
	s.rings = 12
	return mesh(s, material)


static func cylinder(radius: float, height: float, material: Material, top := -1.0) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = radius
	c.top_radius = radius if top < 0.0 else top
	c.height = height
	c.radial_segments = 20
	c.rings = 1
	return mesh(c, material)
