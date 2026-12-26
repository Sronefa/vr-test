class_name Snapper
extends Node
## A camera of your own, for the phone and the polaroid. It only looks when it is asked to.

const PREVIEW := 5.0  # pictures a second in the finder

var _view := SubViewport.new()
var _eye := Camera3D.new()
var _wait := 0.0
var _busy := false
var _who: OwnBody  # whose face can be in the picture


func _init() -> void:
	_view.positional_shadow_atlas_size = 0
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.msaa_3d = Viewport.MSAA_2X
	_eye.near = 0.05
	_view.add_child(_eye)
	add_child(_view)


func _ready() -> void:
	_eye.current = true
	_eye.far = 150.0 * Kitchen.K
	# Neither your own blurred view nor what only you can see.
	_eye.cull_mask = 0xFFFFF & ~FaceGoo.HIDDEN | Layers.PICTURE


func texture() -> Texture2D:
	return _view.get_texture()


## Before the first picture, and again with null when nobody looks through it any more.
func belongs_to(who: OwnBody) -> void:
	if who == null and is_instance_valid(_who):
		_who.show_face(false)
	_who = who


## What the finder shows, a few times a second.
func preview(from: Transform3D, fov: float, dots: Vector2i, dt: float) -> void:
	_wait -= dt
	if _busy or _wait > 0.0:
		return
	_wait = 1.0 / PREVIEW
	if is_instance_valid(_who):
		_who.show_face(true)
	_aim(from, fov, dots)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _aim(from: Transform3D, fov: float, dots: Vector2i) -> void:
	if _view.size != dots:
		_view.size = dots
	_eye.global_transform = from.orthonormalized()
	_eye.fov = fov


## Takes a picture, which is there a frame later. Null if nothing can be drawn at all.
func shoot(from: Transform3D, fov: float, dots: Vector2i) -> Image:
	if _busy:
		return null
	_busy = true
	if is_instance_valid(_who):
		_who.show_face(true)
	_aim(from, fov, dots)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	if DisplayServer.get_name() == "headless":
		_busy = false
		var none := Image.create(dots.x / 4, dots.y / 4, false, Image.FORMAT_RGB8)
		none.fill(Color("5a6a90"))
		return none
	await RenderingServer.frame_post_draw
	var out := _view.get_texture().get_image()
	_busy = false
	return out
