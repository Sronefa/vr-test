class_name Prints
extends RefCounted
## How the market's goods, the money for them and the parts of the printer look.

const SIZES := {  # of the solid box
	"bandage": Vector3(0.2, 0.16, 0.2),
	"grapple": Vector3(0.12, 0.24, 0.42),
	"gloves": Vector3(0.28, 0.1, 0.26),
	"parachute": Vector3(0.26, 0.32, 0.12),
	"bead": Vector3(0.14, 0.12, 0.14),
	"earring": Vector3(0.26, 0.1, 0.3),
	"shard": Vector3(0.2, 0.06, 0.16),
	"rattler": Vector3(0.32, 0.22, 0.32),
	"printer_frame": Vector3(0.72, 0.1, 0.62),
	"printer_plate": Vector3(0.5, 0.06, 0.42),
	"printer_motor": Vector3(0.18, 0.18, 0.2),
	"printer_arm": Vector3(0.66, 0.1, 0.12),
	"printer_nozzle": Vector3(0.14, 0.2, 0.14),
}
const SHELL := "8f7bea"
const DARK := "2f2b44"
const STEEL := "c9d3e0"


static func _m(color: String, line := 0.0) -> ShaderMaterial:
	return Toon.mat(Color(color), line)


static func _add(to: Node3D, part: Node3D, at: Vector3, turn := Vector3.ZERO) -> void:
	part.position = at
	part.rotation = turn
	to.add_child(part)


static func create(kind: String) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	match kind:
		"grapple":
			return Gadgets.gun()
		"parachute":
			return Gadgets.pack()
		"bandage":
			_add(out, Toon.cylinder(0.095, 0.14, _m("f6f1e4", 0.008)), Vector3.ZERO)
			_add(out, Toon.cylinder(0.035, 0.145, _m("d9cdb2")), Vector3.ZERO)
			_add(out, Toon.box(Vector3(0.012, 0.14, 0.1), _m("f6f1e4", 0.006)), Vector3(0.095, 0, 0.05))
			for turn: float in [0.0, PI / 2.0]:
				_add(out, Toon.box(Vector3(0.028, 0.08, 0.012), _m("e0405a")), Vector3(0, 0, -0.092), Vector3(0, 0, turn))
		"gloves":
			for x: float in [-0.075, 0.075]:
				var palm := Toon.ball(0.06, _m("ff8a5c", 0.006))
				palm.scale = Vector3(1.0, 0.5, 1.25)
				_add(out, palm, Vector3(x, 0, 0.02))
				for i in 4:
					var finger := Toon.box(Vector3(0.02, 0.026, 0.07), _m("ff8a5c", 0.005))
					_add(out, finger, Vector3(x - 0.036 + 0.024 * i, 0, -0.08))
				var pads := Gadgets.cups()
				_add(out, pads, Vector3(x, -0.03, 0.02))
				_add(out, Toon.cylinder(0.045, 0.05, _m("fff3dc", 0.005)), Vector3(x, 0, 0.105), Vector3(PI / 2.0, 0, 0))
		"bead":
			_add(out, Toon.mesh(Item._ring(0.043, 0.03), _m("4fb4ff", 0.007)), Vector3.ZERO)
			glass.albedo_color = Color("eafaff")
			_add(out, Toon.ball(0.012, glass), Vector3(0.03, 0.026, -0.03))
		"earring":
			_add(out, Toon.mesh(Item._ring(0.1, 0.012), _m("ffc94d", 0.006)), Vector3(0, 0, 0.03))
			var gem := Toon.ball(0.05, _m("ff4f86", 0.006))
			gem.scale = Vector3(1.0, 0.7, 1.3)
			_add(out, gem, Vector3(0, 0, -0.11))
			glass.albedo_color = Color("ffe6ef")
			_add(out, Toon.ball(0.012, glass), Vector3(0.015, 0.032, -0.13))
		"shard":
			var chip := PrismMesh.new()
			chip.size = Vector3(0.18, 0.05, 0.14)
			chip.left_to_right = 0.2
			_add(out, Toon.mesh(chip, _m("ff8fb0", 0.007)), Vector3.ZERO)
		"rattler":
			_add(out, Toon.cylinder(0.15, 0.12, _m("ffe0b8", 0.012)), Vector3(0, -0.05, 0))
			_add(out, Toon.cylinder(0.156, 0.05, _m("b98cff")), Vector3(0, 0.02, 0))
			_add(out, Toon.cylinder(0.152, 0.008, _m("5b4a3a")), Vector3(0, -0.055, 0))  # it has been glued
			_add(out, Toon.ball(0.035, _m("e0405a", 0.006)), Vector3(0, 0.07, 0))
		"printer_frame":
			# Lying folded: the base with the two posts laid across it.
			_add(out, Toon.box(Vector3(0.7, 0.05, 0.05), _m(SHELL, 0.008)), Vector3(0, 0, 0.28))
			_add(out, Toon.box(Vector3(0.7, 0.05, 0.05), _m(SHELL, 0.008)), Vector3(0, 0, -0.28))
			for x: float in [-0.32, 0.32]:
				_add(out, Toon.box(Vector3(0.05, 0.05, 0.56), _m(SHELL, 0.008)), Vector3(x, 0, 0))
				_add(out, Toon.box(Vector3(0.04, 0.04, 0.6), _m(STEEL, 0.006)), Vector3(x * 0.4, 0.03, 0), Vector3(0, x * 0.6, 0))
		"printer_plate":
			_add(out, Toon.box(Vector3(0.48, 0.03, 0.4), _m(DARK, 0.008)), Vector3.ZERO)
			_add(out, Toon.box(Vector3(0.44, 0.012, 0.36), _m("a9e4ea")), Vector3(0, 0.018, 0))
			for x: float in [-0.12, 0.05]:
				_add(out, Toon.box(Vector3(0.02, 0.002, 0.3), _m("e4fbff")), Vector3(x, 0.025, 0), Vector3(0, 0.5, 0))
		"printer_motor":
			_add(out, Toon.box(Vector3(0.15, 0.15, 0.13), _m(DARK, 0.008)), Vector3.ZERO)
			_add(out, Toon.box(Vector3(0.155, 0.155, 0.03), _m(STEEL)), Vector3(0, 0, 0.05))
			_add(out, Toon.cylinder(0.018, 0.08, _m(STEEL, 0.004)), Vector3(0, 0, -0.09), Vector3(PI / 2.0, 0, 0))
			_add(out, Toon.cylinder(0.035, 0.02, _m("ffc94d", 0.004)), Vector3(0, 0, -0.1), Vector3(PI / 2.0, 0, 0))
		"printer_arm":
			for z: float in [-0.035, 0.035]:
				_add(out, Toon.cylinder(0.014, 0.62, _m(STEEL, 0.005)), Vector3(0, 0, z), Vector3(0, 0, PI / 2.0))
			for x: float in [-0.31, 0.31]:
				_add(out, Toon.box(Vector3(0.04, 0.08, 0.12), _m(SHELL, 0.007)), Vector3(x, 0, 0))
			_add(out, Toon.box(Vector3(0.6, 0.02, 0.008), _m(DARK)), Vector3(0, 0.02, 0))
		"printer_nozzle":
			_add(out, Toon.box(Vector3(0.11, 0.09, 0.1), _m(DARK, 0.007)), Vector3(0, 0.05, 0))
			_add(out, Toon.cylinder(0.035, 0.05, _m("e8b45a", 0.005)), Vector3(0, -0.02, 0))
			_add(out, Toon.cylinder(0.008, 0.045, _m("e8b45a", 0.004), 0.034), Vector3(0, -0.065, 0))
			_add(out, Toon.cylinder(0.035, 0.012, _m("ff5c9a")), Vector3(0, 0.05, -0.052), Vector3(PI / 2.0, 0, 0))
	return out
