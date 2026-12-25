class_name FrameCounter
extends Label3D
## Frames per second and the slowest frame of the last second, low in your view. An option,
## to find out which settings the headset can keep up with.

var _count := 0
var _time := 0.0
var _slowest := 0.0
var _last := 0


func _init() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100  # after the camera has moved
	font_size = 40
	pixel_size = 0.0008
	outline_size = 12
	outline_modulate = Color("2a1530")
	no_depth_test = true
	render_priority = 120
	outline_render_priority = 119
	text = "..."


func _process(_dt: float) -> void:
	# The clock on the wall: the time the engine passes on is smoothed.
	var now := Time.get_ticks_usec()
	var took := (now - _last) / 1000000.0
	_last = now
	if not visible or took > 5.0:
		return
	_count += 1
	_time += took
	_slowest = maxf(_slowest, took)
	if _time >= 1.0:
		text = "%d fps   slowest %d ms   shadows %s" % [roundi(_count / _time), roundi(_slowest * 1000.0), HouseLight.LEVELS[HouseLight.shadows].name]
		_count = 0
		_time = 0.0
		_slowest = 0.0
	var eye := get_viewport().get_camera_3d()
	if eye != null:
		global_transform = eye.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, -0.24, -0.8))
