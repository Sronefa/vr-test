class_name DenAlbum
extends Node2D
## Your pictures on the television, one after the other, each drifting a little. In 640 by
## 360 points like DenShows.

const EACH := 7.0  # seconds
const FADE := 0.8

var _ids: Array[int] = []
var _now := 0
var _t := 0.0


func open() -> void:
	_ids = Photos.all()
	_ids.reverse()
	_now = 0
	_t = 0.0


func step(dt: float) -> void:
	_t += dt
	if _ids.is_empty() or _t > EACH:
		var next := _now + 1
		if next >= _ids.size():
			open()
		else:
			_now = next
			_t = 0.0
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("0c0a14"))
	if _ids.is_empty():
		return
	if _t < FADE and _ids.size() > 1:
		_show(posmod(_now - 1, _ids.size()), EACH + _t, 1.0)
	_show(_now, _t, clampf(_t / FADE, 0.0, 1.0) if _ids.size() > 1 else 1.0)


func _show(which: int, t: float, share: float) -> void:
	if not Photos.has(_ids[which]):
		return
	var picture := Photos.texture(_ids[which])
	var size := picture.get_size()
	size *= minf(600.0 / size.x, 336.0 / size.y) * (0.94 + 0.012 * t)
	var at := Vector2(320, 180) + Vector2(6, -4) * sin(which * 2.4) * (t / EACH - 0.5) * 3.0
	draw_rect(Rect2(at - size / 2.0, size).grow(6.0), Color(0.98, 0.96, 0.92, share))
	draw_texture_rect(picture, Rect2(at - size / 2.0, size), false, Color(1, 1, 1, share))
