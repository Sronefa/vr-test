class_name VisionFx
extends MeshInstance3D
## Vision effects around the head. Each system sets its own named layer, so
## new causes (such as smells or panic later) never fight over one value.

var _narrow := {}
var _tint := {}
var blackout := 0.0
var gloom := 0.0  # the lights are out. Nothing else sets this back
var slit := 0.0  # 0 open, 1 as if through almost closed eyes
var _mat := ShaderMaterial.new()


func _init() -> void:
	var s := SphereMesh.new()
	s.radius = 0.4
	s.height = 0.8
	s.radial_segments = 32
	s.rings = 24
	mesh = s
	_mat.shader = preload("res://shaders/vision.gdshader")
	_mat.render_priority = 100
	material_override = _mat
	layers = FaceGoo.HIDDEN
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 100.0


## narrow: 0 is clear, 1 is almost blind.
func set_layer(key: String, narrow: float, tint := Color.BLACK) -> void:
	if narrow <= 0.001:
		_narrow.erase(key)
		_tint.erase(key)
	else:
		_narrow[key] = narrow
		_tint[key] = tint


func narrow_of(key: String) -> float:
	return _narrow.get(key, 0.0)


func clear() -> void:
	_narrow.clear()
	_tint.clear()
	blackout = 0.0
	gloom = 0.0
	slit = 0.0


func narrowness() -> float:
	var open := 1.0
	for n: float in _narrow.values():
		open *= 1.0 - clampf(n, 0.0, 1.0)
	return 1.0 - open


func _process(_dt: float) -> void:
	var n := narrowness()
	visible = n > 0.01 or maxf(blackout, gloom) > 0.01 or slit > 0.01
	if not visible:
		return
	var c := Vector3.ZERO
	var total := 0.0
	for k: String in _narrow:
		var t: Color = _tint[k]
		c += Vector3(t.r, t.g, t.b) * _narrow[k]
		total += _narrow[k]
	_mat.set_shader_parameter("tint", c / maxf(total, 0.001))
	_mat.set_shader_parameter("narrow", n)
	_mat.set_shader_parameter("slit", clampf(slit, 0.0, 1.0))
	_mat.set_shader_parameter("blackout", clampf(maxf(blackout, gloom), 0.0, 1.0))
