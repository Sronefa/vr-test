class_name Keys
extends Node3D
## A keyboard: the printed one on the desk, which you type on with your fingertips, and the
## one on the smartphone. It lies on its back, with the letters facing +Y.

signal typed(text: String)  # "\b" and "\n" for backspace and enter
signal laid_out  # you chose the other layout

const COLUMNS := 11
const ROWS := 5
const CELLS := 12.0  # props/keys.png is so many wide and high, see tools/draw_keys.py
const ACCENTS := "éèêàâçùûîô"
const ICONS := {"\b": 104, "\n": 105, "shift": 106, "azerty": 107, "qwerty": 108, " ": 109}
const LETTERS := [["qwertyuiop", "asdfghjkl;", "zxcvbnm"], ["azertyuiop", "qsdfghjklm", "wxcvbn;"]]
const SHIFTED := {"1": "!", "2": "@", "3": "#", "4": "$", "5": "%", "6": "^", "7": "&", "8": "*", "9": "(", "0": ")",
	"'": "\"", ";": "=", ",": "<", ".": ">", "?": "&", "@": "#", "/": "\\", ":": "=", "-": "+", "_": "~"}
const DEEP := 0.012  # metres a finger can be in before it counts as being below the board
const HOLD := Vector2(0.5, 0.07)  # seconds until backspace repeats, and between two then

static var azerty := false  # kept in the settings

var pitch := 0.045  # from one key to the next
var thick := 0.012
var shift := false
var accents := false
var _keys: Array[Array] = []  # what it writes, and its place in metres
var _caps := MeshInstance3D.new()
var _mark := MeshInstance3D.new()
var _marked := 0.0
var _down := {}  # finger: key
var _held := 0.0


static func create(size_of_key: float, height := 0.012) -> Keys:
	var k := Keys.new()
	k.pitch = size_of_key
	k.thick = height
	k._build()
	return k


func size() -> Vector2:
	return Vector2(COLUMNS, ROWS) * pitch


func _build() -> void:
	_caps.material_override = ink()
	_caps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_caps)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(1.0, 0.45, 0.7, 0.6)
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	_mark.mesh = quad
	_mark.material_override = glow
	_mark.visible = false
	add_child(_mark)
	write()


static var _ink: StandardMaterial3D

## The letters shine a little, so that you can type at night.
static func ink() -> StandardMaterial3D:
	if _ink == null:
		_ink = StandardMaterial3D.new()
		_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ink.cull_mode = BaseMaterial3D.CULL_DISABLED
		_ink.albedo_texture = preload("res://props/keys.png")
		_ink.albedo_color = Color(0.85, 0.85, 0.85)
	return _ink


## What is on the keys right now.
func write() -> void:
	_keys.clear()
	var rows: Array = LETTERS[int(azerty)]
	_row(0, (ACCENTS if accents else "1234567890").split("") + PackedStringArray(["\b"]))
	_row(1, String(rows[0]).split("") + PackedStringArray(["'"]))
	_row(2, String(rows[1]).split("") + PackedStringArray(["\n"]))
	_row(3, PackedStringArray(["shift"]) + String(rows[2]).split("") + PackedStringArray([",", ".", "?"]))
	_row(4, PackedStringArray(["layout", "accents", "@", "/", " ", ":", "-", "_"]))
	_caps.mesh = _mesh()


func _row(row: int, keys: PackedStringArray) -> void:
	var x := 0
	for key in keys:
		var wide := 4 if key == " " else 1
		_keys.append([key, Rect2((x - COLUMNS / 2.0) * pitch, (row - ROWS / 2.0) * pitch, wide * pitch, pitch)])
		x += wide


## What pressing it writes.
func meaning(key: String) -> String:
	if not shift or key.length() > 1:
		return key
	return SHIFTED.get(key, key.to_upper())


func _cell(key: String) -> int:
	if key == "layout":
		return ICONS.qwerty if azerty else ICONS.azerty
	if key == "accents":
		return 94
	if ICONS.has(key):
		return ICONS[key]
	if key in ACCENTS:
		return 94 + ACCENTS.find(key)
	return meaning(key).unicode_at(0) - 33


## All keys in one piece: the top shows its letter, the sides an empty bit of the picture.
func _mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var empty := (Vector2(ICONS[" "] % 12, ICONS[" "] / 12) + Vector2(0.5, 0.5)) / CELLS
	for key in _keys:
		var r: Rect2 = key[1].grow(-pitch * 0.06)
		var top := r.grow(-pitch * 0.07)
		var cell := _cell(key[0])
		var from := Vector2(cell % 12, cell / 12) + Vector2(0.04, 0.04)
		var square: bool = key[0] != " "
		var low := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		var high := [top.position, Vector2(top.end.x, top.position.y), top.end, Vector2(top.position.x, top.end.y)]
		var uv := [Vector2.ZERO, Vector2(0.92, 0), Vector2(0.92, 0.92), Vector2(0, 0.92)]
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.set_uv((from + uv[i]) / CELLS if square else empty)
			st.add_vertex(Vector3(high[i].x, thick, high[i].y))
		if thick < 0.004:
			continue
		for i in 4:
			var n := (i + 1) % 4
			for p: Vector3 in [Vector3(low[i].x, 0, low[i].y), Vector3(high[i].x, thick, high[i].y), Vector3(high[n].x, thick, high[n].y),
					Vector3(low[i].x, 0, low[i].y), Vector3(high[n].x, thick, high[n].y), Vector3(low[n].x, 0, low[n].y)]:
				st.set_uv(empty)
				st.add_vertex(p)
	return st.commit()


## The key at this place, or -1.
func at(p: Vector2) -> int:
	for i in _keys.size():
		if (_keys[i][1] as Rect2).has_point(p):
			return i
	return -1


## Where a key is, for tests and hints.
func where(key: String) -> Vector3:
	for k in _keys:
		if k[0] == key:
			var c := (k[1] as Rect2).get_center()
			return Vector3(c.x, thick, c.y)
	return Vector3.INF


func strike(i: int) -> void:
	var key: String = _keys[i][0]
	var r: Rect2 = _keys[i][1]
	_mark.position = Vector3(r.get_center().x, thick + maxf(0.0006, thick * 0.05), r.get_center().y)
	_mark.scale = Vector3(r.size.x * 0.88, 1, r.size.y * 0.88)
	_mark.visible = true
	_marked = 0.15
	match key:
		"shift": shift = not shift
		"accents": accents = not accents
		"layout":
			azerty = not azerty
			laid_out.emit()
		_:
			typed.emit(meaning(key))
			if not shift:
				return
			shift = false
	write()


## `finger` is at `tip`, in the world. True when it has just pressed a key.
func poke(finger: int, tip: Vector3, dt: float) -> bool:
	var p := to_local(tip)
	var key := at(Vector2(p.x, p.z))
	var above := p.y - thick
	if _down.has(finger):
		# Up again, or off the board. Sliding along it types nothing.
		if above > 0.008 or key < 0 or above < -0.09:
			_down.erase(finger)
			return false
		_held += dt
		if _keys[key][0] == "\b" and key == _down[finger] and _held > HOLD.x:
			_held -= HOLD.y
			strike(key)
			return true
		return false
	if key < 0 or above > 0.0 or above < -DEEP - 0.03:
		return false
	_down[finger] = key
	_held = 0.0
	strike(key)
	return true


func _process(dt: float) -> void:
	if _marked > 0.0:
		_marked -= dt
		_mark.visible = _marked > 0.0
