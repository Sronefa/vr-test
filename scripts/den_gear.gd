class_name DenGear
extends RefCounted
## How her four little decorations look, and what goes with them in the mouse hole. All in
## metres, around the middle of their solid box, with the front to -Z.

const TV := Vector3(1.9, 1.3, 0.42)
const PANEL := Vector2(1.9, 1.1)
const SCREEN := Vector2(1.82, 1.02375)  # 16 by 9
const PANEL_Y := 0.1  # the middle of the panel
const CONSOLE := Vector3(0.5, 0.2, 0.36)
const TOWER := Vector3(0.36, 0.72, 0.62)
const PRINTER := Vector3(0.78, 1.02, 0.54)
const CELL := Vector2(0.24, 1.35)  # radius and length of a battery
const BARS := 5  # on its gauge
## Where you touch each to switch it on or off. On the television the second one changes the channel.
const SWITCH := {"den_tv": Vector3(-0.72, 0.68, -0.02), "den_console": Vector3(-0.17, 0.12, -0.08), "den_computer": Vector3(0.0, 0.39, -0.2), "den_printer": Vector3(-0.27, -0.33, -0.27)}
const NEXT := Vector3(-0.42, 0.68, -0.02)
const SHOOT := Vector3(-0.12, 0.68, -0.02)  # keeps the picture that is on


static func _m(color: String, line := 0.0) -> ShaderMaterial:
	return Toon.mat(Color(color), line)


static func glow(color: Color) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	out.albedo_color = color
	return out


static func _add(to: Node3D, part: Node3D, at: Vector3, turn := Vector3.ZERO) -> void:
	part.position = at
	part.rotation = turn
	to.add_child(part)


## A push button with a lamp in it that tells whether the thing is on. Not fused with the rest.
static func _button(to: Node3D, at: Vector3, color: Color, turn := Vector3.ZERO, called := "Lamp") -> void:
	_add(to, Toon.cylinder(0.05, 0.02, _m("2f2b3d", 0.004)), at - Vector3(0, 0.02, 0) if turn == Vector3.ZERO else at + Vector3(0, 0, 0.02), turn)
	var lamp := Toon.cylinder(0.034, 0.026, glow(color))
	lamp.name = called
	_add(to, lamp, at if turn == Vector3.ZERO else at + Vector3(0, 0, 0.006), turn)


## From farther away it is less than a dot, and not worth drawing.
static func seen_from(root: Node3D, metres: float) -> void:
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not m.is_queued_for_deletion():
			m.visibility_range_end = metres


static func _finish(out: Node3D) -> void:
	var apart: Array[Node] = []
	for n: Node in out.get_children():
		if n.name.begins_with("Lamp") or n.name in [&"Glass", &"Fan"]:
			apart.append(n)
	Toon.paint(out, apart)
	Toon.fuse(out, apart)


## A flat one. To her it is a picture frame that somebody forgot the picture of.
static func tv() -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var y := PANEL_Y
	_add(out, Gear.shell(Vector3(PANEL.x, 0.05, PANEL.y), 0.03, 0.01, _m("2b2838", 0.012)), Vector3(0, y, 0), Gear.FLAT)
	_add(out, Gear.shell(Vector3(1.3, 0.05, 0.6), 0.05, 0.015, _m("3b3750", 0.01)), Vector3(0, y - 0.08, 0.045), Gear.FLAT)
	# A thin bright edge, and her sticker on the corner.
	for side: float in [-1.0, 1.0]:
		_add(out, Toon.box(Vector3(PANEL.x - 0.06, 0.008, 0.006), _m("6a6488")), Vector3(0, y + side * (PANEL.y / 2.0 - 0.012), -0.028))
	_add(out, Toon.box(Vector3(0.12, 0.012, 0.004), _m("ff7fae")), Vector3(0, y - PANEL.y / 2.0 + 0.02, -0.029))
	for i in 9:
		_add(out, Toon.box(Vector3(0.9, 0.012, 0.004), _m("1f1c2b")), Vector3(0, y - 0.24 + 0.04 * i, 0.072))
	# Two feet, set wide.
	for side: float in [-1.0, 1.0]:
		_add(out, Toon.box(Vector3(0.05, 0.12, 0.05), _m("3b3750", 0.008)), Vector3(side * 0.6, -0.49, 0.0))
		_add(out, Gear.shell(Vector3(0.1, 0.04, 0.42), 0.04, 0.012, _m("3b3750", 0.01)), Vector3(side * 0.6, -0.63, 0.0))
	var glass := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = SCREEN
	glass.mesh = quad
	glass.name = "Glass"
	glass.material_override = glow(Color("0c0b12"))
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(out, glass, Vector3(0, y, -0.0275), Vector3(0, PI, 0))
	_button(out, SWITCH.den_tv, Color("ff3a4a"))
	_button(out, NEXT, Color("4fb4ff"), Vector3.ZERO, "LampNext")
	_button(out, SHOOT, Color("ffd23f"), Vector3.ZERO, "LampShoot")
	_finish(out)
	return out


## Off her keychain, so there is still a ring on it.
static func console() -> MeshInstance3D:
	var out := MeshInstance3D.new()
	_add(out, Gear.shell(Vector3(0.5, 0.12, 0.34), 0.08, 0.025, _m("38e0c8", 0.01)), Vector3(0, -0.02, 0))
	_add(out, Gear.shell(Vector3(0.44, 0.03, 0.28), 0.06, 0.012, _m("f7f4ff", 0.006)), Vector3(0, 0.05, 0))
	_add(out, Gear.shell(Vector3(0.2, 0.02, 0.09), 0.02, 0.006, _m("2f2b3d", 0.003)), Vector3(0.06, 0.07, 0.03))
	_add(out, Toon.box(Vector3(0.15, 0.05, 0.03), _m("8f6fd0", 0.004)), Vector3(0.06, 0.09, 0.03))
	for i in 2:
		_add(out, Toon.cylinder(0.026, 0.006, _m("2f2b3d")), Vector3(0.02 + 0.13 * i, -0.02, -0.171), Gear.FLAT)
	for i in 6:
		_add(out, Toon.box(Vector3(0.02, 0.05, 0.004), _m("1f9c8c")), Vector3(-0.16 + 0.064 * i, -0.02, 0.171))
	# Scratches of the keys it has been knocking against.
	for i in 5:
		_add(out, Toon.box(Vector3(0.07, 0.002, 0.004), _m("9ff5e8")), Vector3(-0.15 + 0.07 * i, 0.041, -0.15 + 0.01 * (i % 3)), Vector3(0, 0.5 + i * 0.9, 0))
	_add(out, Toon.mesh(Item._ring(0.06, 0.012), _m("c9d3e0", 0.004)), Vector3(0.27, -0.02, 0.0), Vector3(0.4, 0, 0))
	_button(out, SWITCH.den_console, Color("ff3a4a"))
	_finish(out)
	return out


## You see its fans through the glass side.
static func tower() -> MeshInstance3D:
	var out := MeshInstance3D.new()
	_add(out, Toon.box(Vector3(0.03, 0.66, 0.6), _m("2b2838", 0.01)), Vector3(0.16, 0, 0))
	for y: float in [-0.33, 0.33]:
		_add(out, Gear.shell(Vector3(0.35, 0.05, 0.62), 0.03, 0.012, _m("2b2838", 0.01)), Vector3(0, y, 0))
	_add(out, Toon.box(Vector3(0.33, 0.62, 0.025), _m("2b2838")), Vector3(0, 0, 0.29))
	_add(out, Toon.box(Vector3(0.33, 0.62, 0.025), _m("3b3750")), Vector3(0, 0, -0.29))
	# The board, a card lying across it, and two sticks of memory.
	_add(out, Toon.box(Vector3(0.012, 0.52, 0.44), _m("1d4f46")), Vector3(0.135, 0.02, 0.02))
	_add(out, Toon.box(Vector3(0.16, 0.045, 0.4), _m("d8d3e8", 0.005)), Vector3(0.05, -0.06, 0.02))
	_add(out, Toon.box(Vector3(0.05, 0.05, 0.3), _m("ff5c9a")), Vector3(0.0, -0.06, 0.02))
	for i in 3:
		_add(out, Toon.box(Vector3(0.05, 0.17, 0.014), _m(["5c8bff", "ff5c9a", "5c8bff"][i])), Vector3(0.1, 0.16, -0.06 - 0.03 * i))
	_add(out, Toon.box(Vector3(0.1, 0.13, 0.13), _m("c9d3e0", 0.004)), Vector3(0.08, 0.15, 0.1))
	for i in 5:
		_add(out, Toon.box(Vector3(0.102, 0.005, 0.134), _m("8d87a0")), Vector3(0.08, 0.1 + 0.024 * i, 0.1))
	_add(out, Toon.cord(PackedVector3Array([Vector3(0.1, -0.25, 0.2), Vector3(0.02, -0.2, 0.1), Vector3(0.03, -0.14, 0.12), Vector3(0.06, -0.08, 0.15)]), 0.012, _m("ffd166")), Vector3.ZERO)
	_add(out, Toon.box(Vector3(0.2, 0.12, 0.5), _m("1f1c2b")), Vector3(0.05, -0.24, 0.02))
	for y: float in [-0.17, 0.17]:
		_add(out, Toon.mesh(Item._ring(0.115, 0.01), _m("6a6488", 0.003)), Vector3(0, y * 0.75 + 0.02, -0.305), Gear.FLAT)
		_add(out, Toon.cylinder(0.03, 0.01, _m("6a6488")), Vector3(0, y * 0.75 + 0.02, -0.306), Gear.FLAT)
		for i in 7:
			var a := TAU * i / 7.0
			_add(out, Toon.box(Vector3(0.028, 0.08, 0.004), _m("8d87b8")), Vector3(cos(a) * 0.07, y * 0.75 + 0.02 + sin(a) * 0.07, -0.306), Vector3(0, 0, a - PI / 2.0 + 0.5))
	# Two strips of light, dark while it is off.
	for i in 2:
		var strip := Toon.box(Vector3(0.012, 0.6, 0.012), glow(Color("2a2438")))
		strip.name = "LampStrip%d" % i
		_add(out, strip, Vector3(-0.155 if i == 0 else 0.155, 0, -0.306))
	var pane := StandardMaterial3D.new()
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pane.albedo_color = Color(0.75, 0.85, 1.0, 0.13)
	var side := Toon.box(Vector3(0.008, 0.62, 0.58), pane)
	side.name = "Glass"
	_add(out, side, Vector3(-0.172, 0, 0))
	_button(out, SWITCH.den_computer, Color("ff3a4a"))
	_finish(out)
	return out


## All of it, screwed together by somebody who had hands of the right size.
static func printer() -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var shell := _m(Prints.SHELL, 0.01)
	for b: Array in [[Vector3(0, -0.46, 0), Vector3(0.74, 0.1, 0.5), shell], [Vector3(-0.32, 0.0, 0.05), Vector3(0.05, 0.85, 0.06), _m("c9d3e0", 0.006)],
			[Vector3(0.32, 0.0, 0.05), Vector3(0.05, 0.85, 0.06), _m("c9d3e0", 0.006)], [Vector3(0, 0.43, 0.05), Vector3(0.74, 0.07, 0.1), shell],
			[Vector3(0, -0.35, 0), Vector3(0.12, 0.1, 0.42), _m("2f2b44", 0.006)]]:
		_add(out, Toon.box(b[1], b[2]), b[0])
	_add(out, Prints.create("printer_plate"), Vector3(0, -0.26, 0), Vector3(0, PI, 0))
	_add(out, Prints.create("printer_arm"), Vector3(0, 0.16, 0), Vector3(0, PI, 0))
	_add(out, Prints.create("printer_nozzle"), Vector3(0.12, 0.14, -0.1), Vector3(0, PI, 0))
	_add(out, Prints.create("printer_motor"), Vector3(-0.24, -0.29, -0.12), Vector3(0, PI, 0))
	for n: Node3D in out.find_children("*", "MeshInstance3D", true, false):
		n.name = "part"
	_button(out, SWITCH.den_printer, Color("ff3a4a"), Gear.FLAT)
	_finish(out)
	return out


## As long as you are tall. The end with the nub is plus, and points to -Z.
static func battery() -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var r := CELL.x
	var half := CELL.y / 2.0
	var turned := func(profile: Array, material: Material) -> void:
		var points := PackedVector2Array()
		for p: Array in profile:
			points.append(Vector2(p[0], p[1]))
		_add(out, Toon.lathe(points, material, 28), Vector3.ZERO, Vector3(-PI / 2.0, 0, 0))
	# Black, with a copper end.
	turned.call([[0.002, -half], [r * 0.8, -half], [r, -half + 0.03], [r, half * 0.35]], _m("2b2838", 0.01))
	turned.call([[r + 0.001, half * 0.35], [r + 0.001, half - 0.09], [r * 0.93, half - 0.05], [0.002, half - 0.05]], _m("e08a4a", 0.01))
	turned.call([[0.08, half - 0.05], [0.08, half - 0.01], [0.07, half], [0.002, half]], _m("e6e2f0", 0.005))
	turned.call([[r + 0.004, half * 0.33], [r + 0.004, half * 0.38]], _m("fff1d6"))
	for i in 3:
		var a := TAU * i / 3.0
		var turn := Basis(Vector3.BACK, a)
		# Plus and minus, so large that even you can read them.
		for bar: Array in [[Vector3(0, r + 0.003, -half + 0.2), Vector3(0.14, 0.006, 0.04)], [Vector3(0, r + 0.003, -half + 0.2), Vector3(0.04, 0.0065, 0.14)], [Vector3(0, r + 0.001, half - 0.15), Vector3(0.14, 0.006, 0.04)]]:
			var stroke := Toon.box(bar[1], _m("fff1d6"))
			stroke.transform = Transform3D(turn, turn * (bar[0] as Vector3))
			out.add_child(stroke)
		# The gauge: press it, it says. It is always on.
		var back := Toon.box(Vector3(0.12, 0.006, 0.42), _m("14121c"))
		back.transform = Transform3D(turn, turn * Vector3(0, r + 0.002, 0.12))
		out.add_child(back)
	var bars := []
	for n in BARS:
		var st := SurfaceTool.new()
		var piece := BoxMesh.new()
		piece.size = Vector3(0.09, 0.01, 0.055)
		for i in 3:
			var turn := Basis(Vector3.BACK, TAU * i / 3.0)
			st.append_from(piece, 0, Transform3D(turn, turn * Vector3(0, r + 0.004, 0.28 - 0.08 * n)))
		bars.append(st.commit().get_faces())
	var gauge := MeshInstance3D.new()
	gauge.name = "Lamp"
	var shine := glow(Color.WHITE)
	shine.vertex_color_use_as_albedo = true
	shine.vertex_color_is_srgb = true
	gauge.material_override = shine
	gauge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gauge.set_meta("bars", bars)
	_light_bars(gauge, 1.0)
	out.add_child(gauge)
	_finish(out)
	seen_from(out, 45.0)
	return out


## Lights up as many bars as there is charge, 0 to 1.
static func show_charge(cell: Item, share: float) -> void:
	_light_bars(cell._visual.get_child(0).get_node("Lamp") as MeshInstance3D, share)


static func _light_bars(gauge: MeshInstance3D, share: float) -> void:
	var lit := ceili(share * BARS - 0.02)
	if gauge.get_meta("lit", -1) == lit:
		return
	gauge.set_meta("lit", lit)
	var bars: Array = gauge.get_meta("bars")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in BARS:
		st.set_color((Color("ff4a4a") if lit <= 1 else (Color("ffd23f") if lit == 2 else Color("5cff8a"))) if n < lit else Color("332f42"))
		for p: Vector3 in bars[n]:
			st.add_vertex(p)
	gauge.mesh = st.commit()


## From a jar of honey. Turned over it slides like a sled.
static func lid() -> MeshInstance3D:
	var out := MeshInstance3D.new()
	_add(out, Toon.lathe(PackedVector2Array([Vector2(0.002, -0.05), Vector2(0.52, -0.05), Vector2(0.6, -0.02), Vector2(0.62, 0.07), Vector2(0.59, 0.075), Vector2(0.57, 0.0), Vector2(0.5, -0.025), Vector2(0.002, -0.025)]), _m("d8433f", 0.01), 36), Vector3.ZERO)
	_add(out, Toon.mesh(Item._ring(0.4, 0.008), _m("ffd9a0")), Vector3(0, -0.024, 0))
	for i in 5:
		_add(out, Toon.ball(0.03 + 0.008 * (i % 2), _m("e8a22e")), Vector3(0.5 * cos(i * 1.9), -0.01, 0.5 * sin(i * 1.9)))
	Toon.paint(out)
	return out


## Bits of foil and a clothes peg. The battery lies between them with its plus to -Z.
static func cradle() -> Node3D:
	var out := Node3D.new()
	var half := CELL.y / 2.0
	var wood := _m("d8b27a", 0.01)
	for z: float in [-0.4, 0.4]:
		_add(out, Toon.box(Vector3(0.7, 0.08, 0.14), wood), Vector3(0, 0.04, z))
		for side: float in [-1.0, 1.0]:
			_add(out, Toon.box(Vector3(0.1, 0.16, 0.14), wood), Vector3(side * 0.27, 0.1, z), Vector3(0, 0, side * 0.5))
	for side: float in [-1.0, 1.0]:
		_add(out, Toon.box(Vector3(0.44, 0.52, 0.07), wood), Vector3(0, 0.26, side * (half + 0.12)))
		_add(out, Toon.box(Vector3(0.24, 0.3, 0.012), _m("dfe6f2", 0.004)), Vector3(0, 0.29, side * (half + 0.075)), Vector3(side * -0.12, 0, 0))
		# Signs scratched into the wood and filled with nail polish.
		var tint := _m("ff3a5c") if side < 0.0 else _m("4f8bff")
		_add(out, Toon.box(Vector3(0.18, 0.05, 0.012), tint), Vector3(0, 0.62, side * (half + 0.12)))
		if side < 0.0:
			_add(out, Toon.box(Vector3(0.05, 0.18, 0.012), tint), Vector3(0, 0.62, side * (half + 0.12)))
		_add(out, Toon.cord(PackedVector3Array([Vector3(0.1, 0.3, side * (half + 0.14)), Vector3(0.3, 0.12, side * (half + 0.1)), Vector3(0.4, 0.03, side * 0.4), Vector3(0.46, 0.02, 0)]), 0.014, tint), Vector3.ZERO)
	Toon.paint(out)
	return out
