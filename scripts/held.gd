class_name Held
extends RefCounted
## The sculpted small things you carry, and popcorn, from props/held.glb, made by
## tools/held.py. In metres of the game, standing on their origin. They all share one
## material, so however many lie together they cost a single draw.

const FILE := "res://props/held.glb"

static var _meshes := {}
static var _counts := {}
static var _mat: ShaderMaterial
static var _drops := {}


static func versions(name: String) -> int:
	_load()
	return _counts.get(name, 0)


static func get_mesh(name: String, version := 0) -> Mesh:
	_load()
	return _meshes["%s_%d" % [name, version % _counts[name]]]


static func paint() -> ShaderMaterial:
	_load()
	return _mat


static func create(name: String, version := 0) -> MeshInstance3D:
	return Toon.mesh(get_mesh(name, version), _mat)


## One you hold: around its own middle instead of standing on it.
static func centred(name: String, version := 0) -> MeshInstance3D:
	var base := MeshInstance3D.new()
	var look := create(name, version)
	look.position.y = -look.mesh.get_aabb().size.y / 2.0
	base.add_child(look)
	return base


static func _load() -> void:
	if not _meshes.is_empty():
		return
	var file := (load(FILE) as PackedScene).instantiate()
	for m: MeshInstance3D in file.find_children("*", "MeshInstance3D", true, false):
		_meshes[String(m.name)] = m.mesh
		var kind := String(m.name).rsplit("_", true, 1)[0]
		_counts[kind] = _counts.get(kind, 0) + 1
	file.free()
	_mat = ShaderMaterial.new()
	_mat.shader = Scraps.SHADER
	_mat.next_pass = ShaderMaterial.new()
	_mat.next_pass.shader = Scraps.OUTLINE
	for m: ShaderMaterial in [_mat, _mat.next_pass]:
		m.set_shader_parameter("colors", load("res://props/held_colors.png"))
		m.set_shader_parameter("normals", load("res://props/held_normals.png"))
	_mat.next_pass.set_shader_parameter("tiny_from", 2.0)


## A bead you can see through, with a clear rim and a bright spot.
static func drop(radius: float, tint: Color, cloud: float) -> MeshInstance3D:
	var key := [tint, cloud]
	if not _drops.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/drop.gdshader")
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("cloud", cloud)
		_drops[key] = m
	return Toon.ball(radius, _drops[key])
