class_name Scraps
extends RefCounted
## The sculpted food scraps of props/scraps.glb, made by tools/scraps.py. In metres of the
## game, standing on their origin. One material for all of them.

const FILE := "res://props/scraps.glb"
const SHADER := preload("res://shaders/scrap.gdshader")
const SLIME := preload("res://shaders/scrap_slime.gdshader")
const OUTLINE := preload("res://shaders/scrap_outline.gdshader")

static var _meshes := {}
static var _counts := {}
static var _slime: ShaderMaterial
static var _mat: ShaderMaterial
static var _shade: StandardMaterial3D


## How many versions of `name` there are.
static func versions(name: String) -> int:
	_load()
	return _counts.get(name, 0)


static func get_mesh(name: String, version := 0) -> Mesh:
	_load()
	return _meshes["%s_%d" % [name, version % _counts[name]]]


## One scrap. The chewed one comes with its spit, which you can see through.
static func create(name: String, version := 0) -> MeshInstance3D:
	var node := Toon.mesh(get_mesh(name, version), _mat)
	if name == "chewed":
		node.add_child(Toon.mesh(get_mesh("spit", version), _slime))
	return node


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
	_mat.shader = SHADER
	_mat.next_pass = ShaderMaterial.new()
	_mat.next_pass.shader = OUTLINE
	_slime = ShaderMaterial.new()
	_slime.shader = SLIME
	_slime.render_priority = 1
	for m: ShaderMaterial in [_mat, _mat.next_pass, _slime]:
		m.set_shader_parameter("colors", load("res://props/scraps_colors.png"))
		m.set_shader_parameter("normals", load("res://props/scraps_normals.png"))


## The soft dark spot below something that lies on the floor.
static func shade(size: Vector2) -> MeshInstance3D:
	if _shade == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		g.colors = PackedColorArray([Color(0.24, 0.1, 0.22, 0.85), Color(0.24, 0.1, 0.22, 0.65), Color(0.2, 0.08, 0.2, 0.0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		_shade = StandardMaterial3D.new()
		_shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shade.albedo_texture = t
	var quad := PlaneMesh.new()
	quad.size = size * 1.12
	return Toon.mesh(quad, _shade)
