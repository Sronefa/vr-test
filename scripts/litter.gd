class_name Litter
extends RefCounted
## What lies on her floors: packets, boxes and paper, each of them a low tunnel to hide in.
## The prints come from props/litter.png, drawn by tools/litter_art.py.

const PRINTS := preload("res://props/litter.png")
const THICK := 0.12  # metres, of cardboard
const PAPER := 0.05
enum Form { BOX, TENT, ARCH, BAG }
## The shape, where its print is on the picture, and which plain colours go on its sides and inside.
const KINDS := {
	"cereal": [Form.BOX, Rect2(0, 0, 512, 280), 0, 3],
	"chocolate": [Form.BOX, Rect2(512, 0, 512, 280), 1, 3],
	"tea": [Form.BOX, Rect2(0, 280, 256, 352), 2, 3],
	"soap": [Form.BOX, Rect2(256, 536, 256, 352), 7, 6],
	"card": [Form.TENT, Rect2(640, 280, 384, 256), 6, 6],
	"magazine": [Form.TENT, Rect2(512, 536, 384, 256), 6, 5],
	"paperback": [Form.TENT, Rect2(512, 792, 384, 232), 6, 5],
	"receipt": [Form.ARCH, Rect2(896, 536, 128, 392), 5, 5],
	"label": [Form.ARCH, Rect2(256, 536, 256, 352), 7, 7],
	"crisps": [Form.BAG, Rect2(256, 280, 384, 256), 10, 4],
}


## Puts one on the floor at `c`, in metres, `size` along x and z. You go through it along x or z.
static func drop(k: Kitchen, c: Vector3, size: Vector2, color: Color, along_x: bool, kind: String) -> void:
	var tall := Kitchen.GAP
	if kind == "":
		_box_walls(k, c, size, along_x, 0.2, Toon.room(Toon.Kind.PAPER, color))
		return
	var paint := Toon.room(Toon.Kind.PICTURE, Color("fffffe"))  # apart from the modelled objects, which have another picture
	paint.set_shader_parameter("picture", PRINTS)
	var form: Form = KINDS[kind][0]
	var long := size.x if along_x else size.y
	var wide := size.y if along_x else size.x
	var piece := _Piece.new(KINDS[kind])
	match form:
		Form.BOX: piece.box(long, wide, tall + 0.2)
		Form.TENT: piece.tent(long, wide, tall + 0.2, kind == "card")
		_: piece.arch(long, wide, tall + 0.2, form == Form.BAG)
	var node := Toon.mesh(piece.done(), paint)
	# Built along z, with the front to the right.
	node.transform = Transform3D(Basis(Vector3.UP, PI / 2.0 if along_x else 0.0), c)
	k.add_child(node)
	if form == Form.BOX:
		_box_walls(k, c, size, along_x, THICK, null)
		return
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.transform = node.transform
	var shape := CollisionShape3D.new()
	var walls := ConcavePolygonShape3D.new()
	walls.backface_collision = true
	walls.set_faces(node.mesh.get_faces())
	shape.shape = walls
	body.add_child(shape)
	k.add_child(body)


static func _box_walls(k: Kitchen, c: Vector3, size: Vector2, along_x: bool, thick: float, mat: Material) -> void:
	var gap := Kitchen.GAP
	k.block(c + Vector3(0, gap + 0.2 - thick, 0), Vector3(size.x, thick, size.y), mat)
	for s: float in [-1.0, 1.0]:
		if along_x:
			k.block(c + Vector3(0, 0, s * (size.y - thick) / 2.0), Vector3(size.x, gap + 0.2 - thick, thick), mat)
		else:
			k.block(c + Vector3(s * (size.x - thick) / 2.0, 0, 0), Vector3(thick, gap + 0.2 - thick, size.y), mat)


class _Piece:
	var _st := SurfaceTool.new()
	var _print: Rect2
	var _side: Vector2
	var _lining: Vector2

	func _init(kind: Array) -> void:
		_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_print = Rect2(kind[1].position / 1024.0, kind[1].size / 1024.0)
		_side = _plain(kind[2])
		_lining = _plain(kind[3])

	func _plain(i: int) -> Vector2:
		@warning_ignore("integer_division")
		return Vector2(i % 8 * 32 + 16, 976 + i / 8 * 32) / 1024.0

	func done() -> ArrayMesh:
		_st.index()
		return _st.commit()

	## A sleeve that was torn open at both ends, with the flaps still on it.
	func box(long: float, wide: float, tall: float) -> void:
		var x := wide / 2.0
		var z := long / 2.0
		var turned := _print.size.x > _print.size.y  # wide prints read from the side
		var top := [Vector3(-x, tall, -z), Vector3(x, tall, -z), Vector3(x, tall, z), Vector3(-x, tall, z)]
		if turned:
			top = [top[1], top[2], top[3], top[0]]
		_slab(top, THICK, _print)
		for s: float in [-1.0, 1.0]:
			_slab([Vector3(s * x, tall, -s * z), Vector3(s * x, tall, s * z), Vector3(s * x, 0, s * z), Vector3(s * x, 0, -s * z)], THICK)
			var flap := minf(1.5, wide * 0.24)
			var lift: float = flap * (0.42 if s > 0.0 else -0.35)
			var out := sqrt(flap * flap - lift * lift)
			_slab([Vector3(-s * (x - 0.1), tall, s * z), Vector3(-s * (x - 0.35), tall + lift, s * (z + out)),
				Vector3(s * (x - 0.35), tall + lift, s * (z + out)), Vector3(s * (x - 0.1), tall, s * z)], THICK * 0.7)
			for side: float in [-1.0, 1.0]:
				var a := Vector3(side * x, tall - 0.15, s * z)
				var b := a + Vector3(side * flap * (0.75 if s * side > 0.0 else 0.45), -0.25, s * flap * 0.7)
				var low := Vector3(1, 0, 1)
				if s * side > 0.0:
					_slab([a, b, b * low + Vector3(0, 0.1, 0), a * low], THICK * 0.7)
				else:
					_slab([b, a, a * low, b * low + Vector3(0, 0.1, 0)], THICK * 0.7)

	## Two sheets that lean on each other. A greeting card only has a print on the front.
	func tent(long: float, wide: float, tall: float, card: bool) -> void:
		var x := wide / 2.0
		var z := long / 2.0
		var back := Rect2(_print.position, _print.size * Vector2(0.5, 1))
		var front := Rect2(_print.position + Vector2(_print.size.x / 2.0, 0), _print.size * Vector2(0.5, 1))
		if card:
			_slab([Vector3(0, tall, z), Vector3(0, tall, -z), Vector3(x, 0, -z), Vector3(x, 0, z)], PAPER, _print)
			_slab([Vector3(0, tall, -z), Vector3(0, tall, z), Vector3(-x, 0, z), Vector3(-x, 0, -z)], PAPER)
		else:
			_slab([Vector3(0, tall, -z), Vector3(x, 0, -z), Vector3(x, 0, z), Vector3(0, tall, z)], PAPER * 1.6, front)
			_slab([Vector3(-x, 0, -z), Vector3(0, tall, -z), Vector3(0, tall, z), Vector3(-x, 0, z)], PAPER * 1.6, back)
			# Some of the pages have come away from the cover.
			for s: float in [-1.0, 1.0]:
				for i in 2:
					var inner := tall - 0.18 - 0.13 * i
					var foot := Vector3(s * x * (0.93 - 0.07 * i), 0.02, 0)
					var edge := z * (0.97 - 0.02 * i)
					_slab([Vector3(0, inner, -s * edge), Vector3(0, inner, s * edge), foot + Vector3(0, 0, s * edge), foot - Vector3(0, 0, s * edge)], 0.02, Rect2(), true)

	## A curled sheet, or a bag that still has some air in it.
	func arch(long: float, wide: float, tall: float, bag: bool) -> void:
		const ACROSS := 20
		var along := 22 if bag else 14
		for layer in 2:
			var points := []
			for i in along + 1:
				var t := float(i) / along
				var row := []
				for j in ACROSS + 1:
					row.append(_curl(t, float(j) / ACROSS, long, wide, tall, bag, layer * (0.06 if bag else 0.03)))
				points.append(row)
			for i in along:
				for j in ACROSS:
					var quad := [points[i][j], points[i][j + 1], points[i + 1][j + 1], points[i + 1][j]]
					var uvs := []
					for corner: Vector2 in [Vector2(i, j), Vector2(i, j + 1), Vector2(i + 1, j + 1), Vector2(i + 1, j)]:
						var u := corner.x / along
						var v := corner.y / ACROSS
						if layer == 1:
							uvs.append(_lining)
						elif bag:
							# The foil shows where the seams were.
							uvs.append(_print.position + _print.size * Vector2(1.0 - u, v))
						else:
							uvs.append(_print.position + _print.size * Vector2(v, u))
					var out: Vector3 = (quad[0] + quad[2]) / 2.0 - Vector3(0, tall * 0.2, (quad[0].z + quad[2].z) / 2.0)
					_face(quad, uvs, out * (1.0 if layer == 0 else -1.0))

	func _curl(t: float, v: float, long: float, wide: float, tall: float, bag: bool, thin: float) -> Vector3:
		var a := PI * (1.0 - v)
		var w := wide / 2.0
		var h := tall
		var z := (t - 0.5) * long
		if bag:
			# Pinched flatter at the ends, crumpled in between, with a saw-tooth edge.
			var ends := smoothstep(0.0, 0.16, t) * smoothstep(1.0, 0.84, t)
			h *= lerpf(0.78, 1.0, ends)
			var fold := sin(t * 31.0 + v * 9.0) * 0.5 + sin(t * 17.0 - v * 23.0 + 1.3) * 0.5
			h -= (0.13 * absf(fold) + 0.05) * tall * sin(a)
			w *= lerpf(1.0, 0.93, ends) + 0.012 * sin(t * 40.0)
			if t < 0.001 or t > 0.999:
				z += 0.12 * (1.0 if int(round(v * 20.0)) % 2 == 0 else -1.0)
		else:
			# One end of the paper rolls lower than the other.
			h *= 1.0 - 0.14 * t + 0.03 * sin(t * 11.0)
			w *= 0.94 + 0.06 * t
		return Vector3(cos(a) * (w - thin), pow(sin(a), 0.75) * (h - thin), z)

	## A flat sheet. `c` is its outer side: top left, top right, bottom right and bottom left of the print.
	func _slab(c: Array, thick: float, print := Rect2(), pages := false) -> void:
		var out: Vector3 = (c[1] - c[0]).cross(c[2] - c[0]).normalized()
		# Everything stands around the middle of the floor, so outside is away from there.
		var middle: Vector3 = (c[0] + c[1] + c[2] + c[3]) / 4.0
		if out.dot(middle - Vector3(0, 0.1, 0)) < 0.0:
			out = -out
		var plain := _lining if pages else _side
		var uvs := [plain, plain, plain, plain]
		if print.has_area():
			uvs = [print.position, print.position + print.size * Vector2(1, 0), print.end, print.position + print.size * Vector2(0, 1)]
		_face(c, uvs, out)
		var inner := c.map(func(p: Vector3) -> Vector3: return p - out * thick)
		var lining := [_lining, _lining, _lining, _lining]
		_face(inner, lining, -out)
		for i in 4:
			var n := (i + 1) % 4
			var mid: Vector3 = (c[i] + c[n]) / 2.0
			_face([c[i], c[n], inner[n], inner[i]], lining, mid - middle)

	func _face(c: Array, uvs: Array, out: Vector3) -> void:
		var normal: Vector3 = (c[2] - c[0]).cross(c[3] - c[1]).normalized()
		var order := [0, 1, 2, 0, 2, 3]
		if normal.dot(out) > 0.0:
			order = [0, 2, 1, 0, 3, 2]  # the front of a triangle runs clockwise
		else:
			normal = -normal
		for i: int in order:
			_st.set_normal(normal)
			_st.set_uv(uvs[i])
			_st.add_vertex(c[i])
