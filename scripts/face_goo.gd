class_name FaceGoo
extends MeshInstance3D
## What hits you in the face and stays there: her snot, thick and green, or the spit of her
## mouth. You see through it badly until you wipe it off with your own hands. Snot leaves a
## film that only water takes away.
##
## The view is a grid of WIDE by HIGH cells around your head that hold how thick it is.

const WIDE := 40
const HIGH := 34
const SPAN := Vector2(1.12, 0.98)  # radians from the middle to the edge
const REACH := 0.3  # metres between your hand and your eyes
const WIPE_SPEED := 0.25
const FILM := 0.17  # what wiping leaves of the snot
const DRIES := 100.0  # seconds until spit on your face is gone by itself
const RUNS := 0.35  # cells a second, down

static var _speckle: ImageTexture

var player: Player
var sfx: Sfx
var wiped := 0.0  # how much you have wiped off since the last splat
var _snot := PackedFloat32Array()
var _spit := PackedFloat32Array()
var _image: Image
var _texture: ImageTexture
var _mat := ShaderMaterial.new()
var _changed := false
var _age := 0.0
var _run := 0.0
var _sound := 0.0


func _init() -> void:
	_snot.resize(WIDE * HIGH)
	_spit.resize(WIDE * HIGH)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0
	plane.subdivide_width = 20
	plane.subdivide_depth = 16
	mesh = plane
	_image = Image.create(WIDE, HIGH, false, Image.FORMAT_RG8)
	_texture = ImageTexture.create_from_image(_image)
	_mat.shader = preload("res://shaders/face_goo.gdshader")
	_mat.render_priority = 99
	_mat.set_shader_parameter("thick", _texture)
	_mat.set_shader_parameter("span", SPAN)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 100.0
	visible = false


## 0 is a clean face, 1 is covered all over.
func covered() -> float:
	var sum := 0.0
	for i in _snot.size():
		sum += minf(1.0, (_snot[i] if _snot[i] > FILM + 0.02 else 0.0) + _spit[i])
	return sum / _snot.size()


func clean() -> void:
	_snot.fill(0.0)
	_spit.fill(0.0)
	_changed = true


## Something wet lands on your face. `amount` 1 hits all of it but a few holes.
func splat(what: String, amount: float) -> void:
	var into := _snot if what == "snot" else _spit
	wiped = 0.0
	_age = 0.0
	for n in int(4 + 14 * amount):
		var at := Vector2(randf_range(0.05, 0.95) * WIDE, randf_range(0.1, 0.95) * HIGH)
		var size := randf_range(2.5, 4.5 + 3.5 * amount)
		_blob(into, at, size, randf_range(0.7, 1.0))
		if randf() < 0.5:
			# It runs down from there.
			for d in randi_range(3, 9):
				_blob(into, at + Vector2(sin(d * 0.7) * 0.4, size * 0.6 + d), size * lerpf(0.45, 0.22, d / 9.0), 0.8)
	_changed = true


## A film over everything, as when your head has been in her mouth.
func soak(amount: float) -> void:
	for i in _spit.size():
		_spit[i] = maxf(_spit[i], amount * (0.75 + 0.25 * sin(i * 1.7)))
	_age = 0.0
	_changed = true


## The light it is in.
func shade(color: Color) -> void:
	_mat.set_shader_parameter("around", color)


func rinse(amount: float) -> void:
	for i in _snot.size():
		_snot[i] = maxf(0.0, _snot[i] - amount)
		_spit[i] = maxf(0.0, _spit[i] - amount * 2.0)
	_changed = true


func _blob(into: PackedFloat32Array, at: Vector2, size: float, thick: float) -> void:
	for y in range(maxi(0, int(at.y - size)), mini(HIGH, int(at.y + size) + 2)):
		for x in range(maxi(0, int(at.x - size)), mini(WIDE, int(at.x + size) + 2)):
			var far := Vector2(x, y).distance_to(at) / size
			if far < 1.0:
				var i := y * WIDE + x
				into[i] = maxf(into[i], thick * smoothstep(1.0, 0.35, far))


func tick(dt: float) -> void:
	_sound -= dt
	if visible or _changed:
		_age += dt
		_wipe(dt)
		_drip(dt)
	if _changed:
		_changed = false
		_show()


## Slowly down, and spit dries.
func _drip(dt: float) -> void:
	_run += dt * RUNS
	if _run < 1.0:
		return
	_run -= 1.0
	for y in range(HIGH - 1, 0, -1):
		for x in WIDE:
			var i := y * WIDE + x
			if _snot[i - WIDE] > 0.55 and _snot[i] < _snot[i - WIDE]:
				_snot[i] = lerpf(_snot[i], _snot[i - WIDE], 0.35)
				_snot[i - WIDE] *= 0.97
	for i in _spit.size():
		_spit[i] = maxf(0.0, _spit[i] - 1.0 / RUNS / DRIES)
	_changed = true


## Your hands, close to your face and moving.
func _wipe(dt: float) -> void:
	if player == null:
		return
	if player.flat:
		if Input.is_key_pressed(KEY_X):
			var t := Time.get_ticks_msec() / 1000.0
			stroke(Vector2(sin(t * 5.0) * 0.9, sin(t * 1.3) * 0.7), Vector2(cos(t * 5.0), 0), 0.4, dt * 5.0)
		return
	var eye := player.camera.global_transform.affine_inverse()
	for h in player.hands:
		var at := eye * h.global_position
		var speed := h.velocity.length()
		if at.length() > REACH or speed < WIPE_SPEED or h.item != null:
			continue
		var way := eye.basis * h.velocity
		at.z = minf(at.z, -0.06)
		if stroke(Vector2(atan2(at.x, -at.z), atan2(at.y, Vector2(at.x, at.z).length())), Vector2(way.x, way.y), 0.42, speed * dt * 7.0):
			h.buzz(0.35, 0.04)


## One wipe across `at`, in radians from the middle of your view: right and up.
func stroke(at: Vector2, way: Vector2, size: float, strength: float) -> bool:
	var gone := 0.0
	var ahead := way.normalized() * size * 1.1
	var push := [_cell(at + ahead), 0.0]
	for y in HIGH:
		for x in WIDE:
			var here := Vector2((x + 0.5) / WIDE * 2.0 - 1.0, 1.0 - (y + 0.5) / HIGH * 2.0) * SPAN
			var far := here.distance_to(at) / size
			if far > 1.0:
				continue
			var i := y * WIDE + x
			var bite := minf(1.0, strength * smoothstep(1.0, 0.4, far))
			if _snot[i] > FILM:
				var off := (_snot[i] - FILM) * bite
				_snot[i] -= off
				gone += off
			_spit[i] *= 1.0 - bite
			gone += _spit[i] * bite
	if gone < 0.02:
		return false
	# Some of it is only pushed along.
	var to: Vector2i = push[0]
	if to.x >= 0 and to.x < WIDE and to.y >= 0 and to.y < HIGH and _snot[to.y * WIDE + to.x] > 0.02:
		_blob(_snot, Vector2(to), 2.5, minf(1.0, _snot[to.y * WIDE + to.x] + gone * 0.05))
	wiped += gone / _snot.size()
	_changed = true
	if _sound <= 0.0 and sfx != null:
		_sound = 0.4
		sfx.play("wipe", global_position, -4.0, randf_range(0.9, 1.15))
	return true


func _cell(at: Vector2) -> Vector2i:
	return Vector2i(int((at.x / SPAN.x + 1.0) / 2.0 * WIDE), int((1.0 - at.y / SPAN.y) / 2.0 * HIGH))


func _show() -> void:
	var most := 0.0
	var data := PackedByteArray()
	data.resize(_snot.size() * 2)
	for i in _snot.size():
		most = maxf(most, maxf(_snot[i], _spit[i]))
		data[i * 2] = int(clampf(_snot[i], 0.0, 1.0) * 255.0)
		data[i * 2 + 1] = int(clampf(_spit[i], 0.0, 1.0) * 255.0)
	visible = most > 0.02
	if not visible:
		return
	_image.set_data(WIDE, HIGH, false, Image.FORMAT_RG8, data)
	_texture.update(_image)
	if _speckle == null:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.03
		noise.fractal_octaves = 3
		var picture := noise.get_seamless_image(128, 128)
		picture.generate_mipmaps()
		_speckle = ImageTexture.create_from_image(picture)
	_mat.set_shader_parameter("speckle", _speckle)
