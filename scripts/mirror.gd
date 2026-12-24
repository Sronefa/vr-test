class_name Mirror
extends MeshInstance3D
## A shiny surface you can see yourself in: a flat patch that looks along its own +Z.
## Drawing the room a second time is expensive on a headset, so a single Glass is
## shared, and only the nearest mirror within reach shows anything.

const REACH := 5.0
const WINDOW := 3.2  # the widest part of a mirror that is ever drawn

var size := Vector2.ONE
var strength := 0.6
var zoom := 1.0  # a bent surface brings what is right in front of it closer
var _mat := ShaderMaterial.new()


static func create(wide: Vector2, how_clear: float, tint: Color) -> Mirror:
	var m := Mirror.new()
	m.size = wide
	m.strength = how_clear
	var quad := QuadMesh.new()
	quad.size = wide
	m.mesh = quad
	m._mat.shader = preload("res://shaders/mirror.gdshader")
	m._mat.set_shader_parameter("tint", tint)
	m.material_override = m._mat
	m.cast_shadow = SHADOW_CASTING_SETTING_OFF
	m.visible = false
	m.add_to_group("mirrors")
	return m


func water() -> Mirror:
	_mat.set_shader_parameter("ripple", 1.0)
	_mat.set_shader_parameter("oval", true)
	return self


func spoon() -> Mirror:
	_mat.set_shader_parameter("bulge", 0.5)
	zoom = 1.8
	_mat.set_shader_parameter("oval", true)
	return self


## The middle of the window for someone looking from `eye`, in the mirror's own space.
func window(eye: Vector3) -> Rect2:
	var at := to_local(eye)
	var wide := Vector2(minf(size.x, WINDOW), minf(size.y, WINDOW))
	var room := (size - wide) / 2.0
	return Rect2(Vector2(clampf(at.x, -room.x, room.x), clampf(at.y, -room.y, room.y)) - wide / 2.0, wide)


## How far the eye is from the patch, or INF from behind.
func distance(eye: Vector3) -> float:
	var at := to_local(eye)
	if at.z < 0.05:
		return INF
	var near := Vector3(clampf(at.x, -size.x / 2.0, size.x / 2.0), clampf(at.y, -size.y / 2.0, size.y / 2.0), 0.0)
	return at.distance_to(near)


## The eye that looks out from behind the mirror, and what draws its picture.
class Glass:
	extends Node
	const PIXELS := 512

	var showing: Mirror  # null when there is nothing to see
	var watched := 0.0  # seconds you have been looking at yourself
	var _view := SubViewport.new()
	var _eye := Camera3D.new()
	var _even := false

	func _init() -> void:
		_view.size = Vector2i(PIXELS, PIXELS)
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_view.use_xr = false
		_view.msaa_3d = Viewport.MSAA_2X
		_view.positional_shadow_atlas_size = 0
		add_child(_view)
		_eye.cull_mask = 0xFFFFF & ~Layers.SEEN_BY_YOU
		_view.add_child(_eye)
		_eye.current = true

	func look(from: Camera3D, dt: float) -> void:
		var eye := from.global_position
		var ahead := -from.global_transform.basis.z
		var best: Mirror = null
		var nearest := REACH
		for m: Mirror in get_tree().get_nodes_in_group("mirrors"):
			var d := m.distance(eye)
			if d < nearest and ahead.dot(m.global_position - eye) > -0.3 * m.size.length() \
					and ahead.dot(m.global_transform.basis.z) < 0.35:
				nearest = d
				best = m
		if showing != null and showing != best:
			showing.visible = false
		showing = best
		if best == null:
			watched = 0.0
			return
		watched = watched + dt if ahead.dot(-best.global_transform.basis.z) > 0.6 else 0.0
		# Every other frame is enough for a dim reflection.
		_even = not _even
		if best.visible and _even:
			return
		best.visible = true
		var at := best.to_local(eye)
		var part := best.window(eye)
		var mid := part.get_center()
		var frame := best.global_transform.orthonormalized()
		# From behind the glass, looking out into the room.
		_eye.global_transform = Transform3D(frame.basis * Basis(Vector3.UP, PI), best.to_global(Vector3(at.x, at.y, -at.z)))
		var near := maxf(at.z, 0.05)
		var seen := (mid - Vector2(at.x, at.y)) / best.zoom
		_eye.set_frustum(part.size.y / best.zoom, Vector2(-seen.x, seen.y), near, near + 90.0)
		_view.size = Vector2i(int(PIXELS * clampf(part.size.x / part.size.y, 0.4, 1.0)), PIXELS)
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		var mat := best._mat
		mat.set_shader_parameter("picture", _view.get_texture())
		mat.set_shader_parameter("window_at", best.to_global(Vector3(mid.x, mid.y, 0.0)))
		mat.set_shader_parameter("window_right", frame.basis.x / part.size.x)
		mat.set_shader_parameter("window_up", frame.basis.y / part.size.y)
		mat.set_shader_parameter("strength", best.strength * smoothstep(REACH, REACH * 0.7, nearest))
