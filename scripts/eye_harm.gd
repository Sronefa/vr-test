class_name EyeHarm
extends MeshInstance3D
## What has been done to your eyes, one or both of them, and the piece of her sock over your
## nose. A scene sets what it does right now, and Senses says what is left of it afterwards.

const STAYS := 0.55  # of the hurt, for the rest of the run

var flood := 0.0  # blood running over the hurt eye
var fresh := 0.0  # 1 with the needle just out
var side := -1  # while she does it. Afterwards it is in Senses
var dry := 0.0  # taped open
var press := 0.0  # her toe on both of them
var _you: Player
var _mat := ShaderMaterial.new()
var _sock: MeshInstance3D


func _init(you: Player) -> void:
	_you = you
	var ball := SphereMesh.new()
	ball.radius = 0.39
	ball.height = 0.78
	ball.radial_segments = 24
	ball.rings = 16
	mesh = ball
	_mat.shader = preload("res://shaders/eye_harm.gdshader")
	_mat.set_shader_parameter("speckle", Maw.speckle())
	_mat.render_priority = 99
	material_override = _mat
	layers = FaceGoo.HIDDEN
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 100.0
	visible = false


## Nothing that is going on right now, only what stays.
func rest() -> void:
	flood = 0.0
	fresh = 0.0
	side = -1
	dry = 0.0
	press = 0.0


func _process(dt: float) -> void:
	var s := _you.senses
	flood = maxf(0.0, flood - dt * 0.12)
	fresh = maxf(0.0, fresh - dt * 0.02)
	var which := side if side >= 0 else s.eye
	var hurt := maxf(STAYS if s.eye >= 0 else 0.0, fresh)
	var shown := clampf(s.print_ / Senses.PRINT, 0.0, 1.0)
	visible = which >= 0 and maxf(hurt, flood) > 0.0 or shown > 0.0 or dry > 0.005 or press > 0.005
	if visible:
		_mat.set_shader_parameter("mono", float(_you.flat))
		_mat.set_shader_parameter("side", which)
		_mat.set_shader_parameter("hurt", hurt)
		_mat.set_shader_parameter("flood", flood)
		_mat.set_shader_parameter("print_", sqrt(shown))
		_mat.set_shader_parameter("dry", clampf(dry, 0.0, 1.0))
		_mat.set_shader_parameter("press", clampf(press, 0.0, 1.0))
	var on := s.mask > 0.0
	if on and _sock == null:
		_sock = _tie_sock()
		get_parent().add_child(_sock)
	if _sock != null:
		_sock.visible = on


## The upper edge of it, pulled tight over the bridge of your nose, as you see it over your cheeks.
static func _tie_sock() -> MeshInstance3D:
	const AROUND := 20
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in 5:
		var t := r / 4.0
		for i in AROUND + 1:
			var a := lerpf(-1.75, 1.75, float(i) / AROUND)
			# Higher over your nose than at your cheeks, and further out there.
			var nose := exp(-a * a * 9.0)
			var out := 0.1 + 0.035 * nose + 0.012 * sin(t * PI) + 0.003 * sin(a * 23.0)
			var y := lerpf(-0.062 + 0.016 * nose - 0.012 * a * a, -0.2, t)
			st.set_uv(Vector2(a * 1.5, t))
			st.add_vertex(Vector3(sin(a) * out, y, -cos(a) * out))
	for r in 4:
		for i in AROUND:
			var a := r * (AROUND + 1) + i
			for n: int in [a, a + AROUND + 1, a + 1, a + 1, a + AROUND + 1, a + AROUND + 2]:
				st.add_index(n)
	st.generate_normals()
	var out_ := MeshInstance3D.new()
	out_.mesh = st.commit()
	out_.material_override = Toon.room(Toon.Kind.CLOTH, Color("b9ad9c"), Color("7f7262"), 1.2)
	out_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out_.layers = FaceGoo.HIDDEN
	return out_
