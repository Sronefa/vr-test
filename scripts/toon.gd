class_name Toon
extends RefCounted
## Shared cel-shaded materials.

const SHADER := preload("res://shaders/toon.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")

static var _cache := {}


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
