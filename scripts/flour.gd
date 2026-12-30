class_name Flour
extends Node3D
## A patch of flour on her floor. You leave prints in it, and she reads them: that is how she
## tests a guess about where you live. It never reaches quite into the corner, so whoever keeps
## to the skirting board or takes a long way round leaves nothing. `friend.flour`

const RADIUS := 4.2  # layout units
const WAITS := 300.0  # seconds before she comes to look, unless a night has gone by
const APART := 0.55  # metres between two prints
const MOST := 90
const ENOUGH := 3  # prints that can't be a mouse

var on := false
var home := Vector3.INF  # the place she thinks you live in
var middle := Vector3.ZERO
var age := 0.0
var prints := 0
var cover := 0.0:  # how much of it has come down
	set(value):
		cover = value
		_patch.scale = Vector3.ONE * lerpf(0.25, 1.0, sqrt(value))
var _patch := Node3D.new()
var _marks := MultiMeshInstance3D.new()
var _last := Vector3.INF
var _foot := 1.0


func _init() -> void:
	visible = false
	add_child(_patch)
	var luck := RandomNumberGenerator.new()
	luck.seed = 11
	# Many thin heaps on top of each other, thicker in the middle and frayed at the edge.
	for i in 46:
		var out := RADIUS * sqrt(luck.randf()) * 0.86
		var wide := lerpf(1.5, 0.35, out / RADIUS) * luck.randf_range(0.7, 1.2)
		var heap := Toon.cylinder(wide * Kitchen.K, 0.012 + 0.0008 * i, Toon.mat(Color("f6f1e6").darkened(luck.randf() * 0.05), 0.0))
		heap.position = Vector3(out, 0.006, 0).rotated(Vector3.UP, luck.randf() * TAU) * Vector3(Kitchen.K, 1, Kitchen.K)
		_patch.add_child(heap)
	Toon.fuse(_patch)
	var shape := SphereMesh.new()
	shape.radius = 0.5
	shape.height = 1.0
	shape.radial_segments = 8
	shape.rings = 4
	shape.material = Toon.mat(Color("8d8474"), 0.0)
	_marks.multimesh = MultiMesh.new()
	_marks.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_marks.multimesh.mesh = shape
	_marks.multimesh.instance_count = MOST
	_marks.multimesh.visible_instance_count = 0
	_marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_marks)


## In front of the way out at `door` of a place where you could live.
func lay(lives: Vector3, door: Vector3, _kitchen: Kitchen) -> void:
	on = true
	visible = true
	home = lives
	middle = door * Vector3(1, 0, 1)
	position = middle
	age = 0.0
	prints = 0
	cover = 1.0
	_last = Vector3.INF
	_marks.multimesh.visible_instance_count = 0


func sweep_up() -> void:
	on = false
	visible = false
	home = Vector3.INF
	_marks.multimesh.visible_instance_count = 0


func trodden() -> bool:
	return prints >= ENOUGH


func tick(dt: float, you: Player) -> void:
	if not on:
		return
	age += dt
	var at := (you.global_position - middle) * Vector3(1, 0, 1)
	if at.length() > RADIUS * Kitchen.K * sqrt(cover) * 0.93 or you.global_position.y > 0.4 or not you.is_on_floor() or you.held:
		_last = Vector3.INF
		return
	if _last != Vector3.INF and at.distance_to(_last) < APART:
		return
	var way := (at - _last).normalized() if _last != Vector3.INF else you.facing()
	_last = at
	_foot = -_foot
	var across := way.cross(Vector3.UP) * (0.0 if you.prone else 0.11 * _foot)
	var turn := Basis(Vector3.UP, atan2(-way.x, -way.z))
	var size := Vector3(0.42, 0.012, 0.6) if you.prone else Vector3(0.11, 0.012, 0.27)
	_marks.multimesh.set_instance_transform(prints % MOST, Transform3D(turn * Basis.from_scale(size), at + across + Vector3(0, 0.055, 0)))
	prints += 1
	_marks.multimesh.visible_instance_count = mini(prints, MOST)
	if prints == 1:
		you.hinted.emit("Flour. You leave prints in it.")


func to_dict() -> Dictionary:
	return {on = on, home = home, middle = middle, age = age, prints = prints} if on else {}


func from_dict(d: Dictionary) -> void:
	sweep_up()
	if d.get("on", false):
		lay(d.home, d.middle, null)
		age = d.age
		prints = d.prints
