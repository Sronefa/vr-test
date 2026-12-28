class_name AnimeLook
extends RefCounted
## Dresses a loaded character in the anime shader. Material names say what each part
## is; anything unknown is treated as cloth, so other models still work.

const SHADER := preload("res://shaders/anime.gdshader")
const SOLE := preload("res://shaders/anime_sole.gdshader")  # skin with feet
const OUTLINE := preload("res://shaders/anime_outline.gdshader")
enum Kind { CLOTH, SKIN, FACE, HAIR, METAL, EYES }
const WORDS := {
	Kind.EYES: ["iris", "eye", "teeth", "tongue", "mouth"],
	Kind.FACE: ["face"],
	Kind.HAIR: ["hair"],
	Kind.SKIN: ["skin", "body", "nail"],
	Kind.METAL: ["metal", "gold", "silver", "jewel"],
}

var _of_hand: Array[ShaderMaterial] = []
var _head_materials: Array[ShaderMaterial] = []
var _parted := false
var _low := false
var _clear := false
var _outlines: Array[ShaderMaterial] = []
var _sole_materials: Array[ShaderMaterial] = []
var _gives := false
var _all: Array[ShaderMaterial] = []
var _wall := NAN
var _way := Vector3.ZERO
var _size := 0.0
var _own_words := {}
var _ridges := 0.0
var _prints: Array[Texture2D] = []
var _dirt_area := Vector4.ZERO  # a model with one carries its dirt map as the occlusion texture


## Takes what is particular to one character. Call it before `convert`.
func suit(who: Character) -> void:
	_own_words = who.materials
	_ridges = who.ridges
	_dirt_area = who.dirt_area
	_prints = who.prints


func _kind(material_name: String) -> Kind:
	for kind: Kind in _own_words:
		for word: String in _own_words[kind]:
			if word in material_name.to_lower():
				return kind
	return kind_of(material_name)


static func kind_of(material_name: String) -> Kind:
	var low := material_name.to_lower()
	for kind: Kind in WORDS:
		for word: String in WORDS[kind]:
			if word in low:
				return kind
	return Kind.CLOTH


## Her hand is in this material, so it may come through a hole. A coat may not.
func reaches_in(m: Material) -> void:
	if m is ShaderMaterial and m not in _of_hand:
		_of_hand.append(m)
		if m.next_pass != null:
			_of_hand.append(m.next_pass)


## The anime version of an imported material, or the same one if it is see-through.
func convert(from: BaseMaterial3D) -> Material:
	if from.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return from
	var kind := _kind(from.resource_name)
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.resource_name = from.resource_name
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("albedo", from.albedo_texture)
	m.set_shader_parameter("tint", from.albedo_color)
	match kind:
		Kind.SKIN, Kind.FACE:
			m.set_shader_parameter("half_shadow", Color("f2c4bd"))
			m.set_shader_parameter("deep_shadow", Color("d99c9f"))
			m.set_shader_parameter("edge_glow", Color(0.1, 0.0, 0.0))
			m.set_shader_parameter("rim", 0.2)
			if from.normal_texture != null and _ridges > 0.0:
				m.shader = SOLE
				m.set_shader_parameter("detail", from.normal_texture)
				m.set_shader_parameter("detail_strength", 1.0)
				m.set_shader_parameter("ridge_count", _ridges)
				if _prints.size() == 2:
					m.set_shader_parameter("ridges", _prints[0])
					m.set_shader_parameter("creases", _prints[1])
				if from.ao_texture != null and _dirt_area != Vector4.ZERO:
					m.set_shader_parameter("dirt", from.ao_texture)
					m.set_shader_parameter("dirt_area", _dirt_area)
					_sole_materials.append(m)
		Kind.HAIR:
			m.set_shader_parameter("half_shadow", Color("dcc3bd"))
			m.set_shader_parameter("deep_shadow", Color("b596a6"))
		Kind.METAL:
			m.set_shader_parameter("rim", 0.6)
	_all.append(m)
	if kind in [Kind.FACE, Kind.HAIR]:
		_head_materials.append(m)
	if kind != Kind.EYES:
		var o := ShaderMaterial.new()
		o.shader = OUTLINE
		o.set_shader_parameter("albedo", from.albedo_texture)
		if kind in [Kind.SKIN, Kind.FACE]:
			o.set_shader_parameter("ink", Color(0.5, 0.26, 0.24))
		m.next_pass = o
		_outlines.append(o)
	return m


## Takes over the materials of another version of the same character.
func absorb(other: AnimeLook) -> void:
	_all.append_array(other._all)
	_head_materials.append_array(other._head_materials)
	_of_hand.append_array(other._of_hand)
	_outlines.append_array(other._outlines)
	_sole_materials.append_array(other._sole_materials)
	_size = 0.0


## With her face at a hole in the wall, no strand of hair or tip of her nose comes through
## further than `wall`, in metres along x. NAN once she is gone from there.
## `hole` lets a hand through: where along the wall, half its width and its height.
## `low` spreads her cheek and hair on the floor.
func at_gap(wall: float, hole := Vector3.ZERO, low := false) -> void:
	if (wall == _wall or is_nan(wall) and is_nan(_wall)) and hole == _way and low == _low:
		return
	_wall = wall
	_way = hole
	_low = low
	for m: ShaderMaterial in _all + _outlines:
		m.set_shader_parameter("gap_wall", -1e6 if is_nan(wall) else wall)
		m.set_shader_parameter("gap_floor", 0.03 if low else -1e6)
		m.set_shader_parameter("gap_hole", hole if m in _of_hand else Vector3.ZERO)


## Hair and cloth keep this many metres away from the line between your eyes and hers.
func clear_view(yours: Vector3, hers: Vector3, room: float) -> void:
	if room <= 0.0 and not _clear:
		return
	_clear = room > 0.0
	for m: ShaderMaterial in _all:
		if m.get_shader_parameter("kind") in [Kind.SKIN, Kind.FACE, Kind.EYES]:
			continue
		for one: ShaderMaterial in [m, m.next_pass]:
			if one != null:
				one.set_shader_parameter("view_from", Vector4(yours.x, yours.y, yours.z, room))
				one.set_shader_parameter("view_to", hers)


## Brushes the hair away from one eye. `amount` goes from 0 to 1, and `out` points from her
## nose to that side of her face.
func part_hair(eye: Vector3, amount: float, turn: Basis, out: Vector3, unit: float) -> void:
	if amount <= 0.0 and not _parted:
		return
	_parted = amount > 0.0
	for m in _head_materials:
		if m.get_shader_parameter("kind") != Kind.HAIR:
			continue
		for one: ShaderMaterial in [m, m.next_pass]:
			if one == null:
				continue
			one.set_shader_parameter("parted", Vector4(eye.x, eye.y, eye.z, amount))
			one.set_shader_parameter("parted_up", turn.y.normalized())
			one.set_shader_parameter("parted_front", -turn.z.normalized())
			one.set_shader_parameter("parted_out", out.normalized())
			one.set_shader_parameter("parted_unit", unit)


## From 0, just washed, to 1, filthy.
func soil(amount: float) -> void:
	for m in _sole_materials:
		m.set_shader_parameter("dust", amount)
		m.set_shader_parameter("detail_strength", 1.0 + 0.6 * amount)


## Your blood under her feet: four spots for each, and where the feet are now.
func bleed_on(soles: Array, frames: Array, unit: float) -> void:
	var all := PackedVector4Array()
	for side: Array in soles:
		for i in 4:
			all.append(side[i] if i < side.size() else Vector4.ZERO)
	var on: bool = soles.any(func(side: Array) -> bool: return not side.is_empty())
	for m in _sole_materials:
		m.set_shader_parameter("bloody", on)
		m.set_shader_parameter("blood", all)
		for i in 2:
			m.set_shader_parameter(["left_sole", "right_sole"][i], Projection(Transform3D(Basis.from_scale(Vector3.ONE / unit)) * (frames[i] as Transform3D)))


## Her skin, and the cloth around it, gives way to you: every uniform of sole_give.gdshaderinc
## by its name, or nothing. See sole_press.gd.
func give(way: Dictionary) -> void:
	if way.is_empty() and not _gives:
		return
	_gives = not way.is_empty()
	for m: ShaderMaterial in _all + _outlines:
		m.set_shader_parameter("give_on", not way.is_empty())
		for what: String in way:
			m.set_shader_parameter(what, way[what])


## Where the dirt has been rubbed off, for as long as the foot stays where it is.
func wash(patches: Array) -> void:
	var all := PackedVector4Array(patches.slice(0, 12))
	var count := all.size()
	all.resize(12)
	for m in _sole_materials:
		m.set_shader_parameter("washed_count", count)
		m.set_shader_parameter("washed", all)


## Keeps the face shadow and the hair highlight fixed to the head.
func follow(centre: Vector3, turn: Basis, size: float) -> void:
	for m in _head_materials:
		m.set_shader_parameter("head_centre", centre)
		m.set_shader_parameter("head_forward", -turn.z.normalized())
		m.set_shader_parameter("head_up", turn.y.normalized())
		m.set_shader_parameter("head_size", size)
	if size != _size:
		_size = size
		for o in _outlines:
			o.set_shader_parameter("full_at", size * 20.0)
