class_name DenDirt
extends Node3D
## Everything in the mouse hole that you can clean away: dust and rubbish to sweep, stains to
## wipe, cobwebs to pull down and old newspaper to tear off the wall. All of it is one mesh,
## whose pieces shrink while you work on them. What is gone stays gone.

enum { SWEEP, WIPE, WEB, TEAR }
const WORK := {SWEEP: 0.9, WIPE: 1.6, WEB: 0.8, TEAR: 0.5}  # metres of movement for each piece
const STAINS := ["5a4632", "4a5236", "6b4a3a", "3f3a52"]

var pieces := []  # what, at, wide, from, to and left of each: 1 for all of it, 0 for gone
var _points: PackedVector3Array
var _first: PackedVector3Array  # as they were
var _ways: PackedVector3Array
var _tints: PackedColorArray
var _order: PackedInt32Array
var _mesh := MeshInstance3D.new()
var _stale := false
var _share := -1.0


func _init() -> void:
	_mesh.material_override = Toon.painted(0.0)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.visibility_range_end = 45.0
	add_child(_mesh)
	_build()


## 0 as it was, 1 when nothing is left.
func clean() -> float:
	if _share < 0.0:
		var left := 0.0
		for p: Dictionary in pieces:
			left += p.left
		_share = 1.0 - left / pieces.size()
	return _share


func reset() -> void:
	for p: Dictionary in pieces:
		p.left = 1.0
	_refresh()


func to_list() -> Array:
	return pieces.map(func(p: Dictionary) -> int: return roundi(p.left * 9.0))


func from_list(left: Array) -> void:
	for i in mini(left.size(), pieces.size()):
		pieces[i].left = left[i] / 9.0
	_refresh()


func _refresh() -> void:
	for p: Dictionary in pieces:
		_shape(p)
	_stale = true
	_share = -1.0


## Works on whatever of this kind is within `reach` of `at`, in metres of the mouse hole.
## Returns the pieces that this finished.
func work(what: int, at: Vector3, reach: float, metres: float) -> Array:
	var done := []
	for p: Dictionary in pieces:
		if p.what != what or p.left <= 0.0 or at.distance_to(p.at) > reach + p.wide:
			continue
		p.left = maxf(0.0, p.left - metres / WORK[what])
		_shape(p)
		_stale = true
		_share = -1.0
		if p.left <= 0.0:
			done.append(p)
	return done


## The nearest piece of a kind that is still there, or an empty one.
func nearest(what: int, at: Vector3, reach: float) -> Dictionary:
	var best := {}
	for p: Dictionary in pieces:
		if p.what == what and p.left > 0.0 and at.distance_to(p.at) < reach + p.wide and (best.is_empty() or at.distance_to(p.at) < at.distance_to(best.at)):
			best = p
	return best


func _shape(p: Dictionary) -> void:
	var by := 0.0 if p.left <= 0.0 else lerpf(0.3, 1.0, p.left)
	for i in range(p.from, p.to):
		_points[i] = p.at + (_first[i] - p.at) * by


func _process(_dt: float) -> void:
	if _stale:
		_stale = false
		_mesh.mesh = Toon.coloured([_points, _ways, _tints, _order])


# --- Building -------------------------------------------------------------

func _build() -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = 5
	# Crumpled paper, splinters and dust, most of it along the walls.
	for i in 13:
		var ball := _crumpled(luck, luck.randf_range(0.13, 0.22), Color(["e8dfc8", "ffd36a", "9fd0e8"][i % 3]))
		_piece(SWEEP, ball, Vector3(luck.randf_range(-7.6, 2.8), 0.1, luck.randf_range(1.9, 2.4) * _side(i)), Vector3(luck.randf() * 3.0, luck.randf() * 3.0, 0))
	for i in 24:
		_piece(SWEEP, Toon.box(Vector3(luck.randf_range(0.2, 0.6), 0.025, 0.035), Toon.mat(Color("c99a66"))), Vector3(luck.randf_range(-7.7, 3.0), 0.015, luck.randf_range(0.7, 2.4) * _side(i)), Vector3(0, luck.randf() * PI, 0))
	for i in 24:
		var fluff := MeshInstance3D.new()
		# A dust bunny: nothing but a loose tangle of threads.
		for n in 9:
			var line := PackedVector3Array()
			var way := luck.randf() * TAU
			var off := Vector3(luck.randf_range(-0.09, 0.09), 0.0, luck.randf_range(-0.09, 0.09))
			var wide := luck.randf_range(0.05, 0.15)
			var tilt := Basis(Vector3(luck.randf_range(-1, 1), 0, luck.randf_range(-1, 1)).normalized(), luck.randf_range(0.0, 0.9))
			for step in 9:
				var t := step / 8.0
				var p := off + Vector3(0, 0.07, 0) + tilt * Vector3(cos(way + 7.5 * t), 0, sin(way + 7.5 * t)) * wide * (0.7 + 0.5 * t)
				p.y = maxf(p.y, 0.01)
				line.append(p)
			fluff.add_child(Toon.cord(line, luck.randf_range(0.007, 0.014), Toon.mat(Color(["8d8496", "a99fb0", "7b7284", "b8adb8"][n % 4])), 3))
		_piece(SWEEP, fluff, Vector3(-7.7 if i % 6 == 0 else luck.randf_range(-7.7, 3.0), 0.0, (luck.randf_range(-2.0, 2.0) if i % 3 == 0 else 2.3 * _side(i))))
	# Stains that never quite dried, on the floor and on the walls.
	for i in 16:
		var stain := MeshInstance3D.new()
		var tint := Color(STAINS[i % STAINS.size()])
		for n in 6:
			var blot := Toon.cylinder(luck.randf_range(0.08, 0.2) if n else 0.3, 0.004 + 0.001 * n, Toon.mat(tint.lightened(0.05 * (n % 3))))
			var off := Vector2.from_angle(luck.randf() * TAU) * luck.randf_range(0.18, 0.36) if n else Vector2.ZERO
			blot.position = Vector3(off.x, 0.002 * n, off.y)
			stain.add_child(blot)
		if i < 8:
			_piece(WIPE, stain, Vector3(-7.0 + 1.3 * i, 0.006, luck.randf_range(-1.7, 1.7)))
		else:
			_piece(WIPE, stain, Vector3(-6.6 + 1.1 * (i - 8), luck.randf_range(0.5, 1.9), (DenRoom.SIDE - 0.012) * _side(i)), Vector3(-PI / 2.0 * _side(i), 0, 0))
	# Newspaper against the draught, in a language of tiny black lines.
	for i in 5:
		var sheet := MeshInstance3D.new()
		var size := Vector3(0.012, luck.randf_range(0.7, 1.0), luck.randf_range(0.6, 0.9))
		sheet.add_child(Toon.box(size, Toon.mat(Color(["e8dfc8", "d9cdb0", "efe8d6"][i % 3]))))
		for n in 7:
			var line := Toon.box(Vector3(0.004, 0.018 if n else 0.06, luck.randf_range(0.25, 0.5) if n else 0.4), Toon.mat(Color("5a5260") if n else Color("3a3244")))
			line.position = Vector3(0.009, (0.28 - 0.09 * n if n else 0.29), 0)
			sheet.add_child(line)
		_piece(TEAR, sheet, Vector3(-7.985 + 0.004 * i, 0.7 + 0.5 * (i % 3), -1.4 + 0.8 * i), Vector3(luck.randf_range(-0.12, 0.12), 0, 0))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_web(Vector3(-7.95 if x < 0.0 else 3.45, 2.95, z * 2.55), -x, -z)
	_first = _points.duplicate()
	_stale = true


## Paper that somebody was angry with: flat creases and no round spot anywhere.
static func _crumpled(luck: RandomNumberGenerator, wide: float, tint: Color) -> MeshInstance3D:
	var round_ := SphereMesh.new()
	round_.radius = wide
	round_.height = wide * 1.7
	round_.radial_segments = 8
	round_.rings = 4
	var from := round_.get_mesh_arrays()
	var spots: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
	var moved := {}
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for v: int in from[Mesh.ARRAY_INDEX]:
		var key := spots[v].snapped(Vector3.ONE * 0.001)
		if not moved.has(key):
			moved[key] = spots[v] * luck.randf_range(0.68, 1.12)
		st.add_vertex(moved[key])
	st.generate_normals()
	return Toon.mesh(st.commit(), Toon.mat(tint))


static func _side(i: int) -> float:
	return 1.0 if i % 2 == 0 else -1.0


func _web(corner: Vector3, x: float, z: float) -> void:
	var silk := Toon.mat(Color("d9d3e6"))
	var web := MeshInstance3D.new()
	var thread := func(t: float, r: float) -> Vector3: return Vector3(1.1 * t * x, -0.1 - 0.25 * sin(t * PI), z * 1.1 * (1.0 - t)) * r
	for i in 5:
		var t := i / 4.0
		web.add_child(Toon.cord(PackedVector3Array([Vector3.ZERO, thread.call(t, 1.0)]), 0.005, silk, 3))
		if i < 4:
			for r: float in [0.4, 0.7, 0.95]:
				var a: Vector3 = thread.call(t, r)
				var b: Vector3 = thread.call((i + 1) / 4.0, r)
				web.add_child(Toon.cord(PackedVector3Array([a, (a + b) / 2.0 - Vector3(0, 0.05, 0), b]), 0.004, silk, 3))
	_piece(WEB, web, corner)


func _piece(what: int, part: MeshInstance3D, at: Vector3, turn := Vector3.ZERO) -> void:
	var root := Node3D.new()
	part.position = at
	part.rotation = turn
	root.add_child(part)
	var got: Array = Toon.collect(root).values()[0]
	root.free()
	var from := _points.size()
	var middle := Vector3.ZERO
	for p: Vector3 in got[0]:
		middle += p / got[0].size()
	if what == WEB:
		middle = at  # it shrinks into its corner
	var wide := 0.0
	for p: Vector3 in got[0]:
		wide = maxf(wide, p.distance_to(middle))
	_points.append_array(got[0])
	_ways.append_array(got[1])
	_tints.append_array(got[2])
	for i: int in got[3]:
		_order.append(i + from)
	pieces.append({what = what, at = middle, wide = minf(wide, 0.9), from = from, to = _points.size(), left = 1.0})
