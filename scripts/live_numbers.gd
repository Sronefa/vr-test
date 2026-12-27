class_name LiveNumbers
extends Node3D
## The numbers of CheatList while you play: yours at the left edge of your view, hers at the
## right. An option on the CHEATS page. It only reads them, so the run still counts.

const EVERY := 0.2  # seconds
const AT := Vector3(0.44, 0.25, -0.8)

var _game: Node3D
var _sides: Array[Label3D] = []
var _rows := []
var _wait := 0.0


func _init(game: Node3D) -> void:
	_game = game
	visible = false
	process_priority = 100  # after the camera has moved
	for i in 2:
		var l := Label3D.new()
		l.font_size = 40
		l.pixel_size = 0.0005
		l.outline_size = 12
		l.outline_modulate = Color("2a1530")
		l.modulate = Color("d8fff0") if i == 0 else Color("ffd6ee")
		l.no_depth_test = true
		l.render_priority = 120
		l.outline_render_priority = 119
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		l.position = Vector3(-AT.x if i == 0 else AT.x - 0.1, AT.y, AT.z)
		add_child(l)
		_sides.append(l)


func _process(dt: float) -> void:
	if not visible:
		return
	var playing: bool = _game.phase in [_game.Phase.PLAYING, _game.Phase.KEPT]
	for l in _sides:
		l.visible = playing
	var eye := get_viewport().get_camera_3d()
	if eye != null:
		global_transform = eye.global_transform
	_wait -= dt
	if not playing or _wait > 0.0:
		return
	_wait = EVERY
	if _rows.is_empty():
		for s: Dictionary in CheatList.all(_game):
			_rows.append_array(s.rows.filter(func(r: Dictionary) -> bool: return r.short != ""))
	var said := ["YOU", "HER"]
	for r: Dictionary in _rows:
		said[int(r.get("hers", false))] += "\n%s  %s" % [r.short, CheatList.said(r)]
	for i in 2:
		_sides[i].text = said[i]
