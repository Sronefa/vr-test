class_name DenThings
extends RefCounted
## What you furnish the mouse hole with, and the tools for that: how each thing looks, how
## large it is and how it behaves once it stands. In metres around the middle of its solid
## box. The front points to -Z, so what hangs on a wall has its back at +Z.

const SIZES := {
	"nest_rug": Vector3(2.5, 0.04, 2.5),
	"nest_matchbox": Vector3(2.5, 0.42, 1.4),
	"nest_bed": Vector3(2.5, 0.4, 1.4),
	"nest_spool": Vector3(0.96, 0.74, 0.96),
	"nest_cap": Vector3(0.64, 0.42, 0.64),
	"nest_button": Vector3(1.5, 0.06, 1.5),
	"nest_lid": Vector3(2.0, 0.3, 2.0),
	"nest_mint": Vector3(0.62, 0.95, 0.06),
	"nest_ruler": Vector3(2.6, 0.08, 0.74),
	"nest_desk": Vector3(2.6, 0.74, 0.74),
	"nest_earbud": Vector3(0.5, 0.42, 0.9),
	"nest_speaker": Vector3(0.52, 0.94, 0.5),
	"nest_cloth": Vector3(1.0, 0.3, 0.7),
	"nest_curtain": Vector3(1.7, 2.2, 0.1),
	"nest_chair": Vector3(0.72, 0.52, 0.7),
	"nest_shelf": Vector3(1.5, 0.06, 0.36),
	"nest_sign": Vector3(1.7, 0.5, 0.08),
	"nest_fairy": Vector3(2.6, 0.5, 0.1),
	"nest_figure": Vector3(0.24, 0.42, 0.24),
	"nest_kit": Vector3(0.44, 0.14, 0.34),
	"nest_leds": Vector3(0.3, 0.12, 0.3),
	"nest_glow": Vector3(0.08, 0.08, 0.6),
	"nest_polish": Vector3(0.2, 0.2, 0.5),
	"nest_broom": Vector3(0.2, 0.12, 1.5),
	"nest_cotton": Vector3(0.46, 0.14, 0.46),
	"nest_paper": Vector3(0.36, 0.08, 0.46),
	"nest_polaroid": Vector3(0.36, 0.32, 0.3),
	"nest_photo_printer": Vector3(0.95, 0.36, 0.6),
	"cam_body": Vector3(0.36, 0.3, 0.26),
	"cam_lens": Vector3(0.18, 0.18, 0.12),
	"cam_flash": Vector3(0.18, 0.1, 0.1),
	"pho_body": Vector3(0.95, 0.34, 0.6),
	"pho_roller": Vector3(0.7, 0.12, 0.12),
	"pho_ink": Vector3(0.24, 0.14, 0.2),
}
## What a thing turns into once you have set it down at home.
const BECOMES := {"nest_matchbox": "nest_bed", "nest_ruler": "nest_desk", "nest_earbud": "nest_speaker", "nest_cloth": "nest_curtain",
	"kit_chair": "nest_chair", "kit_shelf": "nest_shelf", "kit_sign": "nest_sign", "kit_fairy": "nest_fairy"}
const KITS := {"kit_chair": "ff4f86", "kit_shelf": "d8b27a", "kit_sign": "4fd8ff", "kit_fairy": "ffd166"}
const TOLD := {
	"nest_bed": "A bed, of a matchbox and a bit of sponge.\nIn a real bed you sleep far better.",
	"nest_desk": "A ruler on two rubbers.\nThat is a desk. Put something on it.",
	"nest_speaker": "One of her earbuds. Tap it.\nIt is louder than you are.",
	"nest_curtain": "The corner of a handkerchief.\nHang it up anywhere.",
	"nest_spool": "A cotton reel. Now you have a table.",
	"nest_cap": "A bottle cap with a cushion. Sit down.",
	"nest_button": "The button off her coat.\nAs a rug it is only a little hard.",
	"nest_chair": "Click, click, done.\nA gaming chair, in your size.",
	"nest_shelf": "Click, done. Hold it against a wall and let go.\nThen put your treasures on it.",
	"nest_sign": "A neon sign! Hang it up.\nWrite what it says on the computer.",
	"nest_fairy": "Fairy lights. Hang them up anywhere.",
}
const HANGS := ["nest_mint", "nest_curtain", "nest_shelf", "nest_sign", "nest_fairy", "nest_photo", "nest_poster", "nest_instant"]
const PICTURES := ["nest_photo", "nest_poster", "nest_instant"]
const SOLID := ["nest_bed", "nest_spool", "nest_cap", "nest_desk", "nest_chair", "nest_shelf"]  # they carry you, and other things
const FLAT := ["nest_rug", "nest_button"]  # other things stand on them and never push them away
const TOOLS := ["nest_broom", "nest_glow", "nest_polish", "nest_leds", "nest_cotton", "nest_polaroid"]
const TILT := {"nest_broom": 0.75, "nest_glow": 0.25, "nest_polish": 0.25}  # radians down from where your fingers point
const FORTH := {"nest_broom": 0.42, "nest_glow": 0.22, "nest_polish": 0.16, "nest_polaroid": 0.1, "nest_leds": 0.12, "nest_cotton": 0.14}
const TIP := {"nest_broom": 1.1, "nest_glow": 0.5, "nest_polish": 0.42, "nest_leds": 0.24, "nest_cotton": 0.26}  # from your fist to where it touches
## How much each makes the place a home. The second one of a kind counts half, the next ones nothing.
const COSY := {"nest_bed": 3.0, "nest_desk": 2.0, "nest_chair": 3.0, "nest_spool": 1.0, "nest_cap": 1.0, "nest_button": 1.0, "nest_rug": 0.5, "nest_speaker": 1.5,
	"nest_curtain": 1.0, "nest_shelf": 1.0, "nest_sign": 2.5, "nest_fairy": 1.5, "nest_figure": 0.6, "den_tv": 1.0, "den_console": 0.5, "den_computer": 1.0, "den_printer": 0.5}
## For paint, glow sticks and what comes in several colours.
const COLORS := ["ff3fa4", "4fd8ff", "8f5bff", "5cff8a", "ffd23f", "ff5a3c", "fff4e6", "3f6bff", "ff9ad0", "2b2838"]
const FIGURES := 5


static func _m(color: String, line := 0.0) -> ShaderMaterial:
	return Toon.mat(Color(color), line)


static func _add(to: Node3D, part: Node3D, at: Vector3, turn := Vector3.ZERO) -> void:
	part.position = at
	part.rotation = turn
	to.add_child(part)


static func has(kind: String) -> bool:
	return SIZES.has(kind) or KITS.has(kind) or kind in PICTURES


static func color(look: int) -> Color:
	return Color(COLORS[posmod(look, COLORS.size())])


static func size(kind: String, look := 0) -> Vector3:
	if kind in PICTURES:
		var s := sheet(kind, look)
		return Vector3(s.x, s.y, 0.03)
	return SIZES["nest_kit"] if KITS.has(kind) else SIZES[kind]


## How large a print is, border and all.
static func sheet(kind: String, look: int) -> Vector2:
	if kind == "nest_instant":
		return Vector2(0.3, 0.36)
	var wide := Photos.aspect(look)
	var area := 0.42 * 0.32 if kind == "nest_photo" else 1.3 * 0.95
	return Vector2(sqrt(area * wide), sqrt(area / wide))


## Where a thing is while this hand holds it.
static func held(kind: String, h: Hand) -> Transform3D:
	var f := h.fingers()
	var ahead := f.x
	var up := f.y
	if kind in HANGS:
		if h.tracker == "":
			up = h.global_basis.y  # without a headset your palms look down
		# Upright before you, the way it will hang.
		var deep: float = 0.0 if not SIZES.has(kind) else SIZES[kind].z / 2.0
		return Transform3D(Basis(up.cross(ahead), up, ahead), h.global_position + ahead * (0.09 + deep))
	var side := ahead.cross(up)
	ahead = ahead.rotated(side, -float(TILT.get(kind, 0.0)))
	up = side.cross(ahead)
	return Transform3D(Basis(side, up, -ahead), h.global_position + ahead * float(FORTH.get(kind, 0.12)))


static func tip(kind: String, h: Hand) -> Vector3:
	var at := held(kind, h)
	return h.global_position - at.basis.z * float(TIP[kind])


static func create(kind: String, look := 0) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	if kind in PICTURES:
		_picture(out, kind, look)
		return out
	if KITS.has(kind):
		_kit(out, KITS[kind])
	else:
		match kind:
			"nest_rug": _rug(out)
			"nest_matchbox": _matchbox(out, false)
			"nest_bed": _matchbox(out, true)
			"nest_spool": _spool(out, look)
			"nest_cap": _cap(out, look)
			"nest_button": _button(out, look)
			"nest_lid": lid(out)
			"nest_mint": _mint(out)
			"nest_ruler": _ruler(out, 0.0)
			"nest_desk": _desk(out)
			"nest_earbud": _earbud(out)
			"nest_speaker": _speaker(out)
			"nest_cloth": _bundle(out, look)
			"nest_curtain": _curtain(out, look)
			"nest_chair": _chair(out)
			"nest_shelf": _shelf(out)
			"nest_sign": _sign(out)
			"nest_fairy": _fairy(out)
			"nest_figure": _figure(out, look)
			"nest_leds": _leds(out)
			"nest_glow": _glow(out, look)
			"nest_polish": _polish(out, look)
			"nest_broom": _broom(out)
			"nest_cotton": _cotton(out)
			"nest_paper": _paper(out)
			"nest_polaroid": _polaroid(out, true)
			"cam_body": _polaroid(out, false)
			"cam_lens": _lens(out)
			"cam_flash": _flash(out)
			"nest_photo_printer": _photo_printer(out, true)
			"pho_body": _photo_printer(out, false)
			"pho_roller": _roller(out)
			"pho_ink": _ink(out)
	var apart: Array[Node] = []
	for n: Node in out.get_children():
		if n.name.begins_with("Lamp") or n.name.begins_with("Part"):
			apart.append(n)
	for n in apart:
		if n.name.begins_with("Part"):
			Toon.paint(n)
	Toon.paint(out, apart)
	DenGear.seen_from(out, 60.0)
	return out


# --- Found around the house -----------------------------------------------

static func _rug(out: Node3D) -> void:
	for r: Array in [[1.25, 0.03, "b8566e"], [1.05, 0.034, "d98a98"], [0.5, 0.038, "b8566e"]]:
		_add(out, Toon.cylinder(r[0], r[1], _m(r[2])), Vector3(0, r[1] / 2.0 - 0.02, 0))


static func _matchbox(out: Node3D, made: bool) -> void:
	# The sleeve is gone or underneath: what you sleep in is the drawer.
	_add(out, Toon.box(Vector3(2.5, 0.03, 1.4), _m("e8d8b4", 0.01)), Vector3(0, -0.19, 0))
	for s: float in [-1.0, 1.0]:
		_add(out, Toon.box(Vector3(2.5, 0.34, 0.035), _m("efe2c4", 0.01)), Vector3(0, -0.03, s * 0.68))
		_add(out, Toon.box(Vector3(0.035, 0.34, 1.33), _m("e8d8b4", 0.01)), Vector3(s * 1.23, -0.03, 0))
		_add(out, Toon.box(Vector3(2.2, 0.2, 0.006), _m("c8433f")), Vector3(0, -0.04, s * 0.7))
		_add(out, Toon.box(Vector3(1.5, 0.05, 0.008), _m("ffe6b0")), Vector3(0, -0.04, s * 0.701))
	if not made:
		for i in 4:
			_add(out, Toon.box(Vector3(2.0, 0.06, 0.06), _m("e3bd84", 0.004)), Vector3(-0.05 * i, -0.13, -0.4 + 0.24 * i), Vector3(0, 0.08 * (i - 1), 0))
			_add(out, Toon.ball(0.06, _m("d8433f", 0.004)), Vector3(1.0 - 0.05 * i, -0.13, -0.4 + 0.24 * i - 0.08 * (i - 1)))
		return
	_add(out, Gear.shell(Vector3(2.38, 0.2, 1.28), 0.08, 0.03, _m("ffe08a", 0.01)), Vector3(0, -0.02, 0))
	for i in 26:
		var a := i * 2.4
		_add(out, Toon.cylinder(0.025 + 0.012 * (i % 3), 0.004, _m("e8bf5c")), Vector3(-1.05 + 0.083 * i, 0.081, 0.5 * sin(a)))
	# A blanket of tissue, folded back at the top, and a pillow of cotton.
	_add(out, Gear.shell(Vector3(1.55, 0.09, 1.36), 0.06, 0.03, _m("8f7bea", 0.01)), Vector3(0.38, 0.11, 0))
	_add(out, Gear.shell(Vector3(0.24, 0.1, 1.36), 0.05, 0.03, _m("c9bcff", 0.008)), Vector3(-0.38, 0.125, 0))
	for i in 3:
		_add(out, Toon.box(Vector3(0.05, 0.004, 1.3), _m("7a64d8")), Vector3(0.1 + 0.35 * i, 0.157, 0))
	var pillow := Toon.ball(0.3, _m("fbf7ff", 0.01))
	pillow.scale = Vector3(0.85, 0.36, 1.5)
	_add(out, pillow, Vector3(-0.86, 0.15, 0))


static func _spool(out: Node3D, look: int) -> void:
	var wood := _m("e3bd84", 0.01)
	_add(out, Toon.lathe(PackedVector2Array([Vector2(0.002, -0.37), Vector2(0.44, -0.37), Vector2(0.46, -0.34), Vector2(0.46, -0.28), Vector2(0.3, -0.2), Vector2(0.3, 0.22), Vector2(0.47, 0.28), Vector2(0.48, 0.34), Vector2(0.46, 0.37), Vector2(0.002, 0.37)]), wood, 28), Vector3.ZERO)
	var thread := color(look)
	for i in 9:
		_add(out, Toon.mesh(Item._ring(0.315 + 0.012 * (i % 2), 0.027), Toon.mat(thread if i % 2 else thread.darkened(0.16))), Vector3(0, -0.19 + 0.05 * i, 0))
	_add(out, Toon.cylinder(0.09, 0.004, _m("8a6238")), Vector3(0, 0.371, 0))
	_add(out, Toon.mesh(Item._ring(0.3, 0.006), _m("c08a52")), Vector3(0, 0.37, 0))


static func _cap(out: Node3D, look: int) -> void:
	var tint := color(look)
	_add(out, Toon.lathe(PackedVector2Array([Vector2(0.002, -0.21), Vector2(0.3, -0.21), Vector2(0.32, -0.19), Vector2(0.3, 0.08), Vector2(0.27, 0.12), Vector2(0.002, 0.12)]), Toon.mat(tint, 0.01), 24), Vector3.ZERO)
	for i in 24:
		var a := TAU * i / 24.0
		_add(out, Toon.box(Vector3(0.02, 0.24, 0.02), Toon.mat(tint.darkened(0.2))), Vector3(cos(a) * 0.308, -0.06, sin(a) * 0.308), Vector3(0, -a, 0))
	var cushion := Toon.ball(0.27, _m("fff3dc", 0.008))
	cushion.scale = Vector3(1.0, 0.36, 1.0)
	_add(out, cushion, Vector3(0, 0.12, 0))
	_add(out, Toon.ball(0.025, Toon.mat(tint)), Vector3(0, 0.215, 0))


## A crown cap off a big bottle, lying on its teeth. See DenGuard for what it is good for.
static func lid(out: Node3D) -> void:
	var red := _m("d8433f", 0.01)
	_add(out, Toon.lathe(PackedVector2Array([Vector2(0.002, 0.07), Vector2(0.88, 0.05), Vector2(0.96, -0.13), Vector2(1.0, -0.13), Vector2(0.93, 0.09), Vector2(0.84, 0.13), Vector2(0.002, 0.13)]), red, 36), Vector3.ZERO)
	for i in 21:
		var a := TAU * i / 21.0
		_add(out, Toon.box(Vector3(0.05, 0.25, 0.1), _m("b8322f")), Vector3(cos(a) * 0.965, -0.02, sin(a) * 0.965), Vector3(0, -a, 0))
	_add(out, Toon.cylinder(0.6, 0.006, _m("fff3dc")), Vector3(0, 0.133, 0))
	_add(out, Toon.cylinder(0.44, 0.006, _m("d8433f")), Vector3(0, 0.137, 0))
	for i in 3:
		_add(out, Toon.box(Vector3(0.5 - 0.1 * i, 0.004, 0.07), _m("fff3dc")), Vector3(0, 0.142, -0.14 + 0.14 * i))


static func _mint(out: Node3D) -> void:
	var leaf := _m("56b86a", 0.006)
	var rows: Array[PackedVector3Array] = []
	for i in 9:
		var t := i / 8.0
		var half := 0.3 * pow(sin(PI * minf(0.98, 0.06 + t * 0.94)), 0.75) * (1.0 + 0.12 * float(i % 2))
		var y := -0.32 + 0.76 * t
		var deep := 0.02 * sin(t * 9.0)
		rows.append(PackedVector3Array([Vector3(-half, y - 0.05, deep + 0.012), Vector3(0, y, deep + 0.022), Vector3(half, y - 0.05, deep + 0.012), Vector3(0, y, deep - 0.018)]))
	_add(out, Toon.loft(rows, leaf), Vector3.ZERO)
	_add(out, Toon.cord(PackedVector3Array([Vector3(0, -0.46, 0), Vector3(0, -0.3, -0.02), Vector3(0, 0.42, -0.022)]), 0.012, _m("a8e6a0"), 4), Vector3.ZERO)
	for i in 6:
		for s: float in [-1.0, 1.0]:
			var y := -0.2 + 0.1 * i
			_add(out, Toon.cord(PackedVector3Array([Vector3(0, y, -0.026), Vector3(s * 0.2 * sin(PI * (i + 1.4) / 7.5), y + 0.06, -0.016)]), 0.006, _m("8fd68f"), 3), Vector3.ZERO)


static func _button(out: Node3D, look: int) -> void:
	var tint := color(look + 2)
	_add(out, Toon.lathe(PackedVector2Array([Vector2(0.002, -0.03), Vector2(0.7, -0.03), Vector2(0.75, 0.0), Vector2(0.72, 0.03), Vector2(0.62, 0.03), Vector2(0.58, 0.012), Vector2(0.002, 0.012)]), Toon.mat(tint, 0.008), 36), Vector3.ZERO)
	_add(out, Toon.mesh(Item._ring(0.5, 0.012), Toon.mat(tint.lightened(0.35))), Vector3(0, 0.012, 0))
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		_add(out, Toon.cylinder(0.075, 0.006, _m("241c3a")), Vector3(cos(a) * 0.17, 0.013, sin(a) * 0.17))


static func _ruler(out: Node3D, y: float) -> void:
	_add(out, Toon.box(Vector3(2.6, 0.06, 0.74), _m("f2cf8a", 0.01)), Vector3(0, y, 0))
	_add(out, Toon.box(Vector3(2.6, 0.02, 0.03), _m("c9d3e0")), Vector3(0, y + 0.03, -0.36))
	for i in 26:
		var long := 0.2 if i % 10 == 0 else (0.14 if i % 5 == 0 else 0.09)
		_add(out, Toon.box(Vector3(0.012, 0.004, long), _m("3a3244")), Vector3(-1.25 + 0.1 * i, y + 0.032, -0.33 + long / 2.0))
	# Broken off on one side.
	for i in 5:
		_add(out, Toon.box(Vector3(0.05 + 0.02 * (i % 3), 0.05, 0.13), _m("d8b06a")), Vector3(1.31, y, -0.28 + 0.14 * i), Vector3(0, 0.3 * (i % 2), 0))


static func _desk(out: Node3D) -> void:
	_ruler(out, 0.34)
	for s: float in [-1.0, 1.0]:
		_add(out, Gear.shell(Vector3(0.42, 0.68, 0.62), 0.06, 0.03, _m("fbf7ff", 0.01)), Vector3(s * 0.95, -0.03, 0))
		_add(out, Gear.shell(Vector3(0.44, 0.4, 0.64), 0.06, 0.02, _m("4f8bd0", 0.01)), Vector3(s * 0.95, -0.17, 0))
		_add(out, Toon.box(Vector3(0.45, 0.05, 0.65), _m("ff7fae")), Vector3(s * 0.95, -0.05, 0))
	# A mat for the mouse, and a sticky note.
	_add(out, Gear.shell(Vector3(0.9, 0.012, 0.42), 0.04, 0.004, _m("2b2838")), Vector3(0.1, 0.377, -0.08))
	_add(out, Toon.box(Vector3(0.86, 0.002, 0.012), _m("ff3fa4")), Vector3(0.1, 0.385, -0.27))
	_add(out, Toon.box(Vector3(0.18, 0.004, 0.18), _m("ffe86a")), Vector3(-0.85, 0.374, 0.05), Vector3(0, 0.3, 0))


static func _earbud(out: Node3D) -> void:
	var white := _m("fbf7ff", 0.01)
	var head := Toon.ball(0.24, white)
	head.scale = Vector3(1.0, 0.85, 1.0)
	_add(out, head, Vector3(0, 0, -0.18))
	_add(out, Toon.cylinder(0.17, 0.05, _m("2f2b3d", 0.004)), Vector3(0, 0.0, -0.4), Vector3(PI / 2.0, 0, 0))
	_add(out, Toon.cylinder(0.085, 0.6, white), Vector3(0.08, 0.02, 0.14), Vector3(PI / 2.0, 0, 0))
	_add(out, Toon.cylinder(0.088, 0.05, _m("c9d3e0")), Vector3(0.08, 0.02, 0.42), Vector3(PI / 2.0, 0, 0))
	_add(out, Toon.ball(0.05, _m("e8c98a")), Vector3(-0.06, 0.1, -0.36))


static func _speaker(out: Node3D) -> void:
	var white := _m("fbf7ff", 0.01)
	_add(out, Toon.cylinder(0.24, 0.05, _m("2b2838", 0.008)), Vector3(0, -0.445, 0.02))
	_add(out, Toon.cylinder(0.09, 0.62, white), Vector3(0, -0.13, 0.06))
	var head := Toon.ball(0.25, white)
	head.scale = Vector3(1.0, 1.0, 0.9)
	_add(out, head, Vector3(0, 0.22, 0.02))
	_add(out, Toon.cylinder(0.19, 0.06, _m("c9d3e0", 0.006)), Vector3(0, 0.22, -0.19), Vector3(PI / 2.0, 0, 0))
	_add(out, Toon.cylinder(0.165, 0.07, _m("2f2b3d")), Vector3(0, 0.22, -0.195), Vector3(PI / 2.0, 0, 0))
	for i in 19:
		var r := 0.05 * (0 if i == 0 else (1 if i < 7 else 2))
		var a := TAU * i / (6.0 if i < 7 else 12.0)
		_add(out, Toon.cylinder(0.014, 0.004, _m("6a6488")), Vector3(cos(a) * r, 0.22 + sin(a) * r, -0.232), Vector3(PI / 2.0, 0, 0))
	_lamp(out, Toon.mesh(Item._ring(0.185, 0.012), DenGear.glow(Color("2a2438"))), Vector3(0, 0.22, -0.225), Vector3(PI / 2.0, 0, 0))


## Something that shines when it has power. Its colour is set by DenDecor.
static func _lamp(out: Node3D, part: MeshInstance3D, at: Vector3, turn := Vector3.ZERO, called := "Lamp") -> void:
	part.name = called
	_add(out, part, at, turn)


static func _bundle(out: Node3D, look: int) -> void:
	var tint := color(look)
	for i in 6:
		var fold := Toon.ball(0.24, Toon.mat(tint if i % 2 else tint.darkened(0.15), 0.008))
		fold.scale = Vector3(1.3, 0.5, 0.9)
		_add(out, fold, Vector3(-0.28 + 0.12 * i, -0.04 + 0.04 * (i % 3), 0.12 * sin(i * 2.0)), Vector3(0.2 * sin(i), i * 1.1, 0.2 * cos(i)))


static func _curtain(out: Node3D, look: int) -> void:
	var tint := color(look)
	_add(out, Toon.cylinder(0.03, 1.74, _m("d8b27a", 0.006)), Vector3(0, 1.04, 0.0), Vector3(0, 0, PI / 2.0))
	for s: float in [-1.0, 1.0]:
		_add(out, Toon.ball(0.05, _m("ff7fae", 0.005)), Vector3(s * 0.88, 1.04, 0))
	var rings: Array[PackedVector3Array] = []
	for row in 7:
		var t := row / 6.0
		var ring := PackedVector3Array()
		for i in 34:
			var a := i / 33.0
			ring.append(Vector3(0.8 * (1.0 - 2.0 * a) * (1.0 + 0.04 * t), 1.03 - 2.08 * t + 0.02 * sin(a * 21.0) * t, 0.035 * sin(a * 40.0) * (0.6 + 0.4 * t) - 0.01))
		rings.append(ring)
	for side in 2:
		if side == 1:
			for ring in rings:
				ring.reverse()
				for i in ring.size():
					ring[i].z += 0.004
		_add(out, Toon.loft(rings, Toon.mat(tint if side == 0 else tint.darkened(0.25)), true), Vector3.ZERO)
	for i in 9:
		_add(out, Toon.mesh(Item._ring(0.038, 0.006), _m("c9d3e0")), Vector3(-0.76 + 0.19 * i, 1.04, 0), Vector3(0, 0, PI / 2.0))


# --- Printed --------------------------------------------------------------

static func _kit(out: Node3D, tint: String) -> void:
	_add(out, Gear.shell(Vector3(0.42, 0.12, 0.32), 0.02, 0.008, _m("fbf7ff", 0.008)), Vector3.ZERO)
	_add(out, Gear.shell(Vector3(0.3, 0.126, 0.33), 0.015, 0.004, _m(tint)), Vector3.ZERO)
	for i in 3:
		_add(out, Toon.box(Vector3(0.18 - 0.05 * i, 0.002, 0.018), _m("fbf7ff")), Vector3(-0.02 * i, 0.064, -0.06 + 0.045 * i))
	_add(out, Toon.cord(PackedVector3Array([Vector3(-0.08, 0.06, 0.0), Vector3(-0.05, 0.11, 0.0), Vector3(0.05, 0.11, 0.0), Vector3(0.08, 0.06, 0.0)]), 0.008, _m("2f2b3d")), Vector3.ZERO)


## Its solid box is only the seat.
static func _chair(out: Node3D) -> void:
	var black := _m("2b2838", 0.01)
	var pink := _m("ff4f86", 0.008)
	for i in 5:
		var a := TAU * i / 5.0
		_add(out, Toon.box(Vector3(0.3, 0.035, 0.05), black), Vector3(cos(a) * 0.15, -0.2, sin(a) * 0.15), Vector3(0, -a, 0))
		_add(out, Toon.ball(0.035, _m("6a6488")), Vector3(cos(a) * 0.3, -0.225, sin(a) * 0.3))
	_add(out, Toon.cylinder(0.04, 0.26, _m("c9d3e0", 0.005)), Vector3(0, -0.06, 0))
	# The seat is a bottle cap. Nobody will ever know.
	_add(out, Toon.lathe(PackedVector2Array([Vector2(0.002, 0.04), Vector2(0.3, 0.04), Vector2(0.34, 0.06), Vector2(0.33, 0.15), Vector2(0.002, 0.15)]), black, 26), Vector3.ZERO)
	var cushion := Toon.ball(0.3, pink)
	cushion.scale = Vector3(1.0, 0.3, 1.0)
	_add(out, cushion, Vector3(0, 0.17, 0))
	# The back leans, with two stripes and holes for a belt that nobody needs.
	var back := Node3D.new()
	_add(back, Gear.shell(Vector3(0.54, 0.09, 0.78), 0.12, 0.02, black), Vector3.ZERO, Gear.FLAT)
	for s: float in [-1.0, 1.0]:
		_add(back, Gear.shell(Vector3(0.1, 0.1, 0.7), 0.04, 0.02, pink), Vector3(s * 0.19, 0, -0.005), Gear.FLAT)
		_add(back, Gear.shell(Vector3(0.09, 0.105, 0.05), 0.02, 0.01, _m("6a6488")), Vector3(s * 0.07, 0.24, -0.004), Gear.FLAT)
	_add(back, Gear.shell(Vector3(0.3, 0.1, 0.17), 0.06, 0.02, _m("4fd8ff", 0.006)), Vector3(0, 0.3, -0.055), Gear.FLAT)
	_add(back, Gear.shell(Vector3(0.28, 0.08, 0.13), 0.05, 0.02, _m("4fd8ff", 0.006)), Vector3(0, -0.2, -0.05), Gear.FLAT)
	_add(out, back, Vector3(0, 0.6, 0.31), Vector3(0.14, 0, 0))
	for s: float in [-1.0, 1.0]:
		_add(out, Toon.box(Vector3(0.05, 0.24, 0.05), black), Vector3(s * 0.34, 0.24, 0.05))
		_add(out, Gear.shell(Vector3(0.1, 0.04, 0.34), 0.03, 0.012, black), Vector3(s * 0.34, 0.37, 0.0))


static func _shelf(out: Node3D) -> void:
	_add(out, Gear.shell(Vector3(1.5, 0.05, 0.36), 0.03, 0.01, _m("8f7bea", 0.01)), Vector3.ZERO)
	_add(out, Toon.box(Vector3(1.4, 0.012, 0.006), _m("ff7fae")), Vector3(0, 0, -0.181))
	for x: float in [-0.55, 0.55]:
		_add(out, Toon.cord(PackedVector3Array([Vector3(x, -0.02, -0.12), Vector3(x, -0.12, -0.02), Vector3(x, -0.24, 0.15)]), 0.018, _m("6a54c8")), Vector3.ZERO)
		_add(out, Toon.box(Vector3(0.05, 0.28, 0.02), _m("6a54c8", 0.005)), Vector3(x, -0.12, 0.165))


## The words are put in by DenDecor.
static func _sign(out: Node3D) -> void:
	_add(out, Gear.shell(Vector3(1.7, 0.03, 0.5), 0.08, 0.01, _m("1f1a2e", 0.01)), Vector3(0, 0, 0.02), Gear.FLAT)
	for s: float in [-1.0, 1.0]:
		_add(out, Toon.cylinder(0.025, 0.05, _m("c9d3e0")), Vector3(s * 0.78, 0.18, 0.0), Gear.FLAT)
	var words := MeshInstance3D.new()
	words.material_override = DenGear.glow(Color("4a4458"))
	words.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp(out, words, Vector3(0, 0, -0.02), Vector3(0, PI, 0), "LampWords")
	var halo := MeshInstance3D.new()
	halo.mesh = _soft(Vector2(2.3, 1.0))
	halo.material_override = _shine()
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp(out, halo, Vector3(0, 0, -0.03), Vector3(0, PI, 0), "LampHalo")


## A sheet that is bright in the middle and fades to nothing at the edge.
static func _soft(wide: Vector2) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 20
	for r in 3:
		for i in around:
			var quad := []
			for c: Array in [[r, i], [r, i + 1], [r + 1, i + 1], [r + 1, i]]:
				var t: float = c[0] / 3.0
				var way := Vector2.from_angle(TAU * c[1] / around) * wide / 2.0 * t
				quad.append([Vector3(way.x, way.y, 0), (1.0 - t) * (1.0 - t)])
			for n: int in [0, 2, 1, 0, 3, 2]:
				st.set_color(Color(1, 1, 1, quad[n][1]))
				st.add_vertex(quad[n][0])
	return st.commit()


static func _shine() -> StandardMaterial3D:
	var out := DenGear.glow(Color.BLACK)
	out.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	out.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	out.vertex_color_use_as_albedo = true
	out.cull_mode = BaseMaterial3D.CULL_DISABLED
	return out


static func _fairy(out: Node3D) -> void:
	var line := PackedVector3Array()
	for i in 41:
		var t := i / 40.0
		line.append(Vector3(1.28 - 2.56 * t, 0.22 - 0.3 * absf(sin(t * PI * 2.0)), -0.01))
	_add(out, Toon.cord(line, 0.008, _m("2f5a3c"), 5), Vector3.ZERO)
	for t: int in [0, 20, 40]:
		_add(out, Toon.ball(0.03, _m("ffd166", 0.004)), line[t])
	for set_ in 2:
		var st := SurfaceTool.new()
		for i in range(2, 40, 3):
			if (i / 3) % 2 == set_:
				var bulb := SphereMesh.new()
				bulb.radius = 0.036
				bulb.height = 0.09
				bulb.radial_segments = 8
				bulb.rings = 4
				st.append_from(bulb, 0, Transform3D(Basis.IDENTITY, line[i] - Vector3(0, 0.05, 0)))
		_lamp(out, Toon.mesh(st.commit(), DenGear.glow(Color("6e6258"))), Vector3.ZERO, Vector3.ZERO, "LampFairy%d" % set_)


## Little trophies, one after the other: a crumb with a crown, a boot, a cat, a bead cup, and her.
static func _figure(out: Node3D, look: int) -> void:
	_add(out, Toon.cylinder(0.11, 0.05, _m("2b2838", 0.006)), Vector3(0, -0.185, 0))
	_add(out, Toon.box(Vector3(0.12, 0.022, 0.004), _m("ffd166")), Vector3(0, -0.185, -0.111))
	match posmod(look, FIGURES):
		0:
			var crumb := Toon.ball(0.1, _m("e8b45a", 0.006))
			crumb.scale = Vector3(1.0, 0.9, 1.1)
			_add(out, crumb, Vector3(0, -0.07, 0))
			for s: float in [-1.0, 1.0]:
				_add(out, Toon.ball(0.014, _m("2b2838")), Vector3(s * 0.035, -0.05, -0.1))
			for i in 5:
				var a := TAU * i / 5.0
				_add(out, Toon.cylinder(0.018, 0.07, _m("ffd23f", 0.003), 0.002), Vector3(cos(a) * 0.05, 0.05, sin(a) * 0.05))
			_add(out, Toon.cylinder(0.06, 0.03, _m("ffd23f", 0.003)), Vector3(0, 0.02, 0))
		1:
			_add(out, Gear.shell(Vector3(0.11, 0.07, 0.24), 0.05, 0.02, _m("7a4a34", 0.006)), Vector3(0, -0.12, -0.02))
			_add(out, Toon.cylinder(0.055, 0.2, _m("7a4a34", 0.006), 0.065), Vector3(0, 0.0, 0.05))
			_add(out, Gear.shell(Vector3(0.125, 0.025, 0.255), 0.05, 0.006, _m("2b2838")), Vector3(0, -0.15, -0.02))
			for i in 3:
				_add(out, Toon.box(Vector3(0.06, 0.01, 0.01), _m("ffd166")), Vector3(0, -0.03 + 0.04 * i, -0.01))
		2:
			var cat := Toon.ball(0.085, _m("fbf7ff", 0.006))
			cat.scale = Vector3(1.0, 1.2, 0.9)
			_add(out, cat, Vector3(0, -0.07, 0.01))
			_add(out, Toon.ball(0.075, _m("fbf7ff", 0.006)), Vector3(0, 0.06, 0))
			for s: float in [-1.0, 1.0]:
				_add(out, Toon.cylinder(0.028, 0.06, _m("ff9ad0", 0.004), 0.002), Vector3(s * 0.045, 0.135, 0), Vector3(0, 0, -s * 0.3))
				_add(out, Toon.ball(0.01, _m("2b2838")), Vector3(s * 0.028, 0.07, -0.07))
			_add(out, Toon.cylinder(0.02, 0.1, _m("fbf7ff", 0.004)), Vector3(0.09, 0.02, -0.02), Vector3(0, 0, -0.2))
		3:
			_add(out, Toon.lathe(PackedVector2Array([Vector2(0.002, -0.16), Vector2(0.05, -0.15), Vector2(0.018, -0.1), Vector2(0.018, -0.05), Vector2(0.09, 0.04), Vector2(0.105, 0.13), Vector2(0.09, 0.13), Vector2(0.07, 0.04), Vector2(0.002, 0.0)]), _m("ffc94d", 0.006), 20), Vector3.ZERO)
			for s: float in [-1.0, 1.0]:
				_add(out, Toon.mesh(Item._ring(0.045, 0.009), _m("ffc94d", 0.004)), Vector3(s * 0.115, 0.07, 0), Vector3(PI / 2.0, 0, 0))
			_add(out, Toon.ball(0.05, _m("4fb4ff", 0.004)), Vector3(0, 0.13, 0))
		4:
			# From memory. You only ever see her from below.
			_add(out, Toon.cylinder(0.075, 0.17, _m("ff8fb0", 0.006), 0.035), Vector3(0, -0.08, 0))
			_add(out, Toon.ball(0.075, _m("ffe0cc", 0.006)), Vector3(0, 0.07, 0))
			var hair := Toon.ball(0.086, _m("e2c276", 0.006))
			_add(out, hair, Vector3(0, 0.082, 0.018))
			for s: float in [-1.0, 1.0]:
				_add(out, Toon.cylinder(0.02, 0.17, _m("e2c276", 0.004), 0.034), Vector3(s * 0.08, 0.0, 0.03))
				_add(out, Toon.ball(0.013, _m("8a2be2")), Vector3(s * 0.03, 0.07, -0.068))
			_add(out, Toon.box(Vector3(0.05, 0.008, 0.006), _m("c8304f")), Vector3(0, 0.04, -0.07))


# --- Tools ----------------------------------------------------------------

static func _leds(out: Node3D) -> void:
	_add(out, Toon.lathe(PackedVector2Array([Vector2(0.05, -0.05), Vector2(0.15, -0.05), Vector2(0.15, -0.04), Vector2(0.06, -0.035), Vector2(0.06, 0.035), Vector2(0.15, 0.04), Vector2(0.15, 0.05), Vector2(0.05, 0.05), Vector2(0.05, -0.05)]), _m("2b2838", 0.005), 24), Vector3.ZERO)
	for i in 3:
		_add(out, Toon.mesh(Item._ring(0.09 + 0.018 * i, 0.012), _m("fbf7ff")), Vector3(0, -0.018 + 0.018 * i, 0))
	_add(out, Toon.box(Vector3(0.02, 0.05, 0.13), _m("fbf7ff", 0.003)), Vector3(0.12, 0, -0.08))
	for i in 3:
		_add(out, Toon.box(Vector3(0.024, 0.02, 0.02), _m(["ff3fa4", "4fd8ff", "ffd23f"][i])), Vector3(0.12, 0, -0.04 - 0.04 * i))


static func _glow(out: Node3D, look: int) -> void:
	_lamp(out, Toon.cylinder(0.03, 0.5, DenGear.glow(color(look))), Vector3(0, 0, -0.02), Vector3(PI / 2.0, 0, 0), "LampStick")
	for z: float in [-0.27, 0.24]:
		_add(out, Toon.cylinder(0.034, 0.05, _m("fbf7ff", 0.004)), Vector3(0, 0, z), Vector3(PI / 2.0, 0, 0))
	_add(out, Toon.mesh(Item._ring(0.03, 0.006), _m("fbf7ff")), Vector3(0, 0, 0.29), Vector3(0, 0, PI / 2.0))


static func _polish(out: Node3D, look: int) -> void:
	_add(out, Toon.cylinder(0.055, 0.2, _m("2b2838", 0.005), 0.045), Vector3(0, 0, 0.12), Vector3(PI / 2.0, 0, 0))
	_add(out, Toon.cylinder(0.012, 0.2, _m("c9d3e0")), Vector3(0, 0, -0.06), Vector3(PI / 2.0, 0, 0))
	var brush := Toon.cylinder(0.05, 0.14, DenGear.glow(color(look)), 0.02)
	brush.scale = Vector3(1.0, 1.0, 0.5)
	_lamp(out, brush, Vector3(0, 0, -0.2), Vector3(PI / 2.0, 0, 0), "LampBrush")


## A match, and the bristles of an old toothbrush.
static func _broom(out: Node3D) -> void:
	_add(out, Toon.box(Vector3(0.05, 0.05, 1.1), _m("e3bd84", 0.006)), Vector3(0, 0, 0.2))
	_add(out, Toon.ball(0.045, _m("d8433f", 0.005)), Vector3(0, 0, 0.76))
	for i in 4:
		_add(out, Toon.mesh(Item._ring(0.04, 0.009), _m("fbf7ff")), Vector3(0, 0, -0.3 - 0.016 * i), Vector3(PI / 2.0, 0, 0))
	for i in 34:
		var a := i * 2.4
		var r := 0.028 * sqrt(i / 34.0)
		var out_ := Vector3(cos(a) * r * 3.6, sin(a) * r * 1.6, -0.74)
		_add(out, Toon.cord(PackedVector3Array([Vector3(cos(a) * r, sin(a) * r, -0.28), (Vector3(cos(a) * r, sin(a) * r, -0.28) + out_) / 2.0, out_]), 0.008, _m(["4fd8c0", "fbf7ff", "4f8bd0"][i % 3]), 4), Vector3.ZERO)


static func _cotton(out: Node3D) -> void:
	_add(out, Toon.cylinder(0.22, 0.08, _m("fbf7ff", 0.008), 0.2), Vector3.ZERO)
	_add(out, Toon.cylinder(0.225, 0.03, _m("e8e2f0")), Vector3.ZERO)
	var wet := Toon.cylinder(0.19, 0.012, _m("9fd8f0"))
	var whole := Node3D.new()
	whole.name = "PartWet"
	_add(whole, wet, Vector3(0, 0.04, 0))
	for i in 3:
		_add(whole, Toon.ball(0.02, _m("d8f6ff")), Vector3(0.12 * cos(i * 2.1), 0.048, 0.12 * sin(i * 2.1)))
	whole.visible = false
	out.add_child(whole)


static func _paper(out: Node3D) -> void:
	for i in 5:
		_add(out, Toon.box(Vector3(0.34, 0.012, 0.44), _m("fbf7ff" if i % 2 else "e0dae8", 0.003)), Vector3(0.004 * (i % 2), -0.028 + 0.013 * i, 0))
	_add(out, Toon.box(Vector3(0.35, 0.07, 0.12), _m("4fb4ff")), Vector3(0, -0.002, 0))
	_add(out, Toon.box(Vector3(0.1, 0.072, 0.07), _m("ffd166")), Vector3(0, -0.002, 0))


# --- Cameras and prints ---------------------------------------------------

## The parts that you put on by hand are there from the start and only hidden.
static func _polaroid(out: Node3D, whole: bool) -> void:
	_add(out, Gear.shell(Vector3(0.34, 0.24, 0.2), 0.04, 0.02, _m("fbf4e6", 0.008)), Vector3(0, 0, 0.02))
	_add(out, Gear.shell(Vector3(0.345, 0.05, 0.24), 0.03, 0.01, _m("2b2838", 0.006)), Vector3(0, -0.1, 0.0))
	_add(out, Toon.box(Vector3(0.28, 0.012, 0.01), _m("0f0c18")), Vector3(0, -0.095, -0.122))
	for i in 5:
		_add(out, Toon.box(Vector3(0.018, 0.13, 0.004), _m(["ff5a3c", "ffa23c", "ffd23f", "5cd88a", "4fb4ff"][i])), Vector3(0.1 + 0.017 * i, 0.03, -0.082))
	_add(out, Toon.box(Vector3(0.07, 0.05, 0.06), _m("2b2838", 0.004)), Vector3(-0.1, 0.14, 0.03))
	_add(out, Toon.box(Vector3(0.05, 0.032, 0.004), _m("8fd8ff")), Vector3(-0.1, 0.14, -0.002))
	_add(out, Toon.cylinder(0.022, 0.02, _m("e0405a", 0.003)), Vector3(0.12, 0.13, 0.0))
	var lens := Node3D.new()
	lens.name = "Part1"
	_lens(lens)
	lens.position = Vector3(-0.02, 0.01, -0.12)
	lens.visible = whole
	out.add_child(lens)
	var flash := Node3D.new()
	flash.name = "Part2"
	_flash(flash)
	flash.position = Vector3(0.04, 0.17, 0.0)
	flash.visible = whole
	out.add_child(flash)


static func _lens(out: Node3D) -> void:
	_add(out, Toon.cylinder(0.08, 0.07, _m("2b2838", 0.005)), Vector3.ZERO, Gear.FLAT)
	_add(out, Toon.mesh(Item._ring(0.07, 0.01), _m("c9d3e0")), Vector3(0, 0, -0.036), Gear.FLAT)
	_add(out, Toon.cylinder(0.055, 0.012, _m("3a2c6e")), Vector3(0, 0, -0.034), Gear.FLAT)
	_add(out, Toon.cylinder(0.026, 0.014, _m("8f7bea")), Vector3(0.008, 0.006, -0.035), Gear.FLAT)
	_add(out, Toon.cylinder(0.009, 0.016, _m("ffffff")), Vector3(-0.02, 0.024, -0.035), Gear.FLAT)


static func _flash(out: Node3D) -> void:
	_add(out, Gear.shell(Vector3(0.17, 0.09, 0.08), 0.015, 0.008, _m("2b2838", 0.005)), Vector3.ZERO)
	_add(out, Toon.box(Vector3(0.14, 0.055, 0.006), _m("f4fbff")), Vector3(0, 0, -0.041))
	for i in 4:
		_add(out, Toon.box(Vector3(0.002, 0.055, 0.008), _m("b8c8e0")), Vector3(-0.045 + 0.03 * i, 0, -0.041))


static func _photo_printer(out: Node3D, whole: bool) -> void:
	_add(out, Gear.shell(Vector3(0.93, 0.22, 0.58), 0.06, 0.025, _m("fbf7ff", 0.01)), Vector3(0, -0.06, 0))
	_add(out, Gear.shell(Vector3(0.86, 0.06, 0.2), 0.04, 0.015, _m("8f7bea", 0.008)), Vector3(0, 0.06, 0.17))
	_add(out, Toon.box(Vector3(0.78, 0.04, 0.03), _m("0f0c18")), Vector3(0, -0.06, -0.285))
	_add(out, Toon.box(Vector3(0.8, 0.012, 0.22), _m("c9bcff", 0.005)), Vector3(0, -0.12, -0.33), Vector3(0.12, 0, 0))
	# The paper stands in at the back.
	_add(out, Toon.box(Vector3(0.5, 0.26, 0.012), _m("fffaf0", 0.004)), Vector3(0, 0.1, 0.25), Vector3(0.25, 0, 0))
	var roller := Node3D.new()
	roller.name = "Part1"
	_roller(roller)
	roller.position = Vector3(0, 0.07, -0.02)
	roller.visible = whole
	out.add_child(roller)
	var ink := Node3D.new()
	ink.name = "Part2"
	_ink(ink)
	ink.position = Vector3(-0.26, 0.09, 0.15)
	ink.visible = whole
	out.add_child(ink)
	if whole:
		_lamp(out, Toon.cylinder(0.03, 0.02, DenGear.glow(Color("4a4458"))), Vector3(0.38, 0.06, -0.12))


static func _roller(out: Node3D) -> void:
	_add(out, Toon.cylinder(0.045, 0.6, _m("4a4458", 0.005)), Vector3.ZERO, Vector3(0, 0, PI / 2.0))
	for s: float in [-1.0, 1.0]:
		_add(out, Toon.cylinder(0.055, 0.04, _m("ffd166", 0.004)), Vector3(s * 0.31, 0, 0), Vector3(0, 0, PI / 2.0))
	for i in 5:
		_add(out, Toon.cylinder(0.048, 0.02, _m("2b2838")), Vector3(-0.2 + 0.1 * i, 0, 0), Vector3(0, 0, PI / 2.0))


static func _ink(out: Node3D) -> void:
	for i in 4:
		_add(out, Toon.box(Vector3(0.05, 0.11, 0.16), _m(["4fb4ff", "ff4fa0", "ffd23f", "2b2838"][i], 0.004)), Vector3(-0.084 + 0.056 * i, 0, 0))
		_add(out, Toon.box(Vector3(0.03, 0.006, 0.09), _m("fbf7ff")), Vector3(-0.084 + 0.056 * i, 0.057, 0))


static func _picture(out: MeshInstance3D, kind: String, look: int) -> void:
	var s := sheet(kind, look)
	var quad := QuadMesh.new()
	quad.size = s
	var paper := ShaderMaterial.new()
	paper.shader = preload("res://shaders/print.gdshader")
	paper.set_shader_parameter("picture", Photos.printed(look, kind == "nest_instant"))
	if kind == "nest_instant":
		paper.set_shader_parameter("window", Vector4(0.06, 0.05, 0.94, 0.78))
	var front := Toon.mesh(quad, paper)
	front.name = "Print"
	front.rotation.y = PI
	front.visibility_range_end = 25.0
	out.add_child(front)
	# A strip of tape that only shows once it hangs.
	var tape := Toon.box(Vector3(0.12, 0.05, 0.003) if kind != "nest_poster" else Vector3(0.24, 0.09, 0.003), _m("ffe9a8"))
	tape.name = "Tape"
	tape.position = Vector3(0, s.y / 2.0 - 0.005, -0.003)
	tape.rotation.z = 0.12
	tape.visible = false
	tape.visibility_range_end = 25.0
	out.add_child(tape)
