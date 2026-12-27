class_name Drawing
extends Node3D
## A torn corner of squared paper that you draw on. It lies flat, its top away from you.

const SIZE := Vector2(0.46, 0.34)  # metres
const DOTS := Vector2i(460, 340)
const THICK := 5  # dots
const PAPER := Color("fffaf0")

var ink := 0.0  # metres drawn so far
var seen := false  # she has found it
var _image := Image.create(DOTS.x, DOTS.y, false, Image.FORMAT_RGB8)
var _texture: ImageTexture
var _paint := StandardMaterial3D.new()
var _changed := false
var _dots := {}  # color: a round stamp of it
var _round := Image.create(THICK, THICK, false, Image.FORMAT_LA8)


func _init() -> void:
	_image.fill(PAPER)
	for x in range(0, DOTS.x, 23):
		_image.fill_rect(Rect2i(x, 0, 1, DOTS.y), Color("cfe0f2"))
	for y in range(0, DOTS.y, 23):
		_image.fill_rect(Rect2i(0, y, DOTS.x, 1), Color("cfe0f2"))
	for x in THICK:
		for y in THICK:
			var off := Vector2(x, y) - Vector2.ONE * (THICK - 1) / 2.0
			_round.set_pixel(x, y, Color(1, 1, 1, 1.0 if off.length() < THICK / 2.0 else 0.0))
	_texture = ImageTexture.create_from_image(_image)
	_paint.albedo_texture = _texture
	_paint.roughness = 1.0
	_paint.metallic_specular = 0.0
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sheet := Toon.mesh(_torn(), _paint)
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)


## Two straight edges, and two where it was torn off.
static func _torn() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var rim := PackedVector2Array([Vector2(0, 0)])
	for i in 13:
		rim.append(Vector2(1.0 - rng.randf() * 0.025, i / 12.0))
	for i in range(1, 14):
		rim.append(Vector2(1.0 - i / 14.0, 1.0 - rng.randf() * 0.03))
	rim.append(Vector2(0, 0.985))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rim.size():
		for uv: Vector2 in [Vector2(0.5, 0.5), rim[i], rim[(i + 1) % rim.size()]]:
			st.set_normal(Vector3.UP)
			st.set_uv(uv)
			st.add_vertex(Vector3((uv.x - 0.5) * SIZE.x, 0.0, (uv.y - 0.5) * SIZE.y))
	return st.commit()


## In dots, from a place on the sheet as it lies.
static func dot_at(here: Vector3) -> Vector2:
	return (Vector2(here.x / SIZE.x, here.z / SIZE.y) + Vector2.ONE * 0.5) * Vector2(DOTS)


static func on_paper(here: Vector3) -> bool:
	return absf(here.x) < SIZE.x * 0.485 and absf(here.z) < SIZE.y * 0.48


## Both places seen from the sheet.
func line(from: Vector3, to: Vector3, color: Color) -> void:
	if not _dots.has(color):
		var stamp := Image.create(THICK, THICK, false, Image.FORMAT_RGB8)
		stamp.fill(color)
		_dots[color] = stamp
	var a := dot_at(from)
	var b := dot_at(to)
	var steps := maxi(1, ceili(a.distance_to(b) / 1.5))
	for i in steps + 1:
		var spot := Vector2i(a.lerp(b, float(i) / steps)) - Vector2i.ONE * (THICK / 2)
		_image.blit_rect_mask(_dots[color], _round, Rect2i(0, 0, THICK, THICK), spot)
	ink += from.distance_to(to)
	_changed = true


func dot(x: int, y: int) -> Color:
	return _image.get_pixel(x, y)


func _process(_dt: float) -> void:
	if _changed:
		_changed = false
		_texture.update(_image)


## No more lines. From far away it no longer flickers.
func finish() -> void:
	_image.generate_mipmaps()
	_paint.albedo_texture = ImageTexture.create_from_image(_image)
	_changed = false
	set_process(false)


## To save it with the run.
func to_png() -> PackedByteArray:
	return _image.save_png_to_buffer()


static func from_png(png: PackedByteArray) -> Drawing:
	var picture := Image.new()
	if png.is_empty() or picture.load_png_from_buffer(png) != OK or picture.get_size() != DOTS:
		return null
	picture.convert(Image.FORMAT_RGB8)
	var out := Drawing.new()
	out._image = picture
	out.finish()
	return out
