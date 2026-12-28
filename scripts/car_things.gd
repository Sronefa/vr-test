class_name CarThings
extends RefCounted
## What the printer makes for the cars, and the hand drill that gets you a garage.

const SIZES := {  # of the solid box
	"car_wheel": Vector3(0.28, 0.68, 0.68),
	"car_motor": Vector3(0.4, 0.34, 0.46),
	"car_panel": Vector3(0.62, 0.08, 0.5),
	"car_glass": Vector3(0.74, 0.06, 0.42),
	"car_paint": Vector3(0.14, 0.34, 0.14),
	"car_boost": Vector3(0.2, 0.2, 0.44),
	"car_quiet": Vector3(0.4, 0.16, 0.4),
	"car_glow": Vector3(0.34, 0.1, 0.34),
	"hand_drill": Vector3(0.16, 0.3, 0.7),
}


static func create(kind: String) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var steel := Prints._m(Prints.STEEL, 0.006)
	var dark := Prints._m(Prints.DARK, 0.006)
	match kind:
		"car_wheel":
			var side := Vector3(0, 0, PI / 2.0)
			Prints._add(out, Toon.cylinder(0.34, 0.2, Prints._m("2b2a33", 0.01)), Vector3.ZERO, side)
			Prints._add(out, Toon.cylinder(0.3, 0.25, Prints._m("33323c", 0.0)), Vector3.ZERO, side)
			for i in 14:
				var turn := TAU * i / 14.0
				Prints._add(out, Toon.box(Vector3(0.21, 0.03, 0.05), Prints._m("1f1e26")), Vector3(0, 0.34 * cos(turn), 0.34 * sin(turn)), Vector3(turn, 0, 0))
			for x: float in [-0.128, 0.128]:
				Prints._add(out, Toon.cylinder(0.19, 0.012, Prints._m("d9d3e4", 0.004)), Vector3(x, 0, 0), side)
				for i in 5:
					var turn := TAU * i / 5.0
					Prints._add(out, Toon.box(Vector3(0.014, 0.13, 0.05), Prints._m("8f7bea")), Vector3(x * 1.05, 0.1 * cos(turn), 0.1 * sin(turn)), Vector3(turn, 0, 0))
				Prints._add(out, Toon.cylinder(0.045, 0.03, Prints._m("ffc94d", 0.004)), Vector3(x * 1.1, 0, 0), side)
		"car_motor":
			Prints._add(out, Toon.box(Vector3(0.28, 0.2, 0.3), dark), Vector3(0, -0.04, 0))
			Prints._add(out, Toon.cylinder(0.12, 0.36, steel), Vector3(0, 0.02, 0.02), Vector3(PI / 2.0, 0, 0))
			for z: float in [-0.1, 0.0, 0.1]:
				Prints._add(out, Toon.cylinder(0.128, 0.025, Prints._m("d99a5b", 0.003)), Vector3(0, 0.02, z), Vector3(PI / 2.0, 0, 0))
			Prints._add(out, Toon.cylinder(0.025, 0.14, steel), Vector3(0, 0.02, -0.2), Vector3(PI / 2.0, 0, 0))
			Prints._add(out, Toon.cylinder(0.07, 0.04, Prints._m("ffc94d", 0.004)), Vector3(0, 0.02, -0.24), Vector3(PI / 2.0, 0, 0))
			for i in 3:
				var x := -0.1 + 0.1 * i
				Prints._add(out, Toon.cord(PackedVector3Array([Vector3(x, 0.05, 0.14), Vector3(x, 0.16, 0.2), Vector3(x * 1.4, 0.1, 0.25)]), 0.014, Toon.mat(Wires.COLORS[i], 0.003)), Vector3.ZERO)
		"car_panel":
			Prints._add(out, Toon.bevel(Vector3(0.6, 0.03, 0.48), Prints._m("b9c2d2", 0.008), 0.015), Vector3.ZERO)
			for z: float in [-0.12, 0.0, 0.12]:
				Prints._add(out, Toon.box(Vector3(0.5, 0.02, 0.03), Prints._m("97a2b6")), Vector3(0, 0.02, z))
			for x: float in [-0.26, 0.26]:
				for z: float in [-0.2, 0.2]:
					Prints._add(out, Toon.cylinder(0.02, 0.02, dark), Vector3(x, 0.02, z))
		"car_glass":
			var pane := Toon.box(Vector3(0.7, 0.012, 0.38), Prints._m("bfeaf2", 0.0))
			Prints._add(out, pane, Vector3.ZERO)
			for z: float in [-0.19, 0.19]:
				Prints._add(out, Toon.box(Vector3(0.74, 0.03, 0.025), dark), Vector3(0, 0, z))
			for x: float in [-0.36, 0.36]:
				Prints._add(out, Toon.box(Vector3(0.025, 0.03, 0.4), dark), Vector3(x, 0, 0))
			for x: float in [-0.14, 0.02]:
				Prints._add(out, Toon.box(Vector3(0.03, 0.002, 0.34), Prints._m("f2fdff")), Vector3(x, 0.008, 0), Vector3(0, 0.5, 0))
		"car_paint":
			Prints._add(out, Toon.cylinder(0.06, 0.24, Prints._m("f4f0e6", 0.006)), Vector3(0, -0.03, 0))
			for i in 4:
				Prints._add(out, Toon.cylinder(0.0615, 0.04, Prints._m(["d8342c", "f2b632", "1f9e6a", "7a4fd0"][i])), Vector3(0, -0.1 + 0.045 * i, 0))
			Prints._add(out, Toon.cylinder(0.05, 0.03, steel, 0.03), Vector3(0, 0.105, 0))
			Prints._add(out, Toon.cylinder(0.024, 0.04, Prints._m("e0405a", 0.004)), Vector3(0, 0.14, 0))
		"car_boost":
			Prints._add(out, Toon.cylinder(0.075, 0.3, Prints._m("3f8fd0", 0.007)), Vector3.ZERO, Vector3(PI / 2.0, 0, 0))
			Prints._add(out, Toon.ball(0.075, Prints._m("3f8fd0", 0.006)), Vector3(0, 0, 0.15))
			Prints._add(out, Toon.cylinder(0.077, 0.06, Prints._m("f4f0e6")), Vector3(0, 0, 0.02), Vector3(PI / 2.0, 0, 0))
			Prints._add(out, Toon.cylinder(0.03, 0.08, steel, 0.05), Vector3(0, 0, -0.19), Vector3(PI / 2.0, 0, 0))
			Prints._add(out, Toon.cylinder(0.03, 0.03, Prints._m("e0405a", 0.004)), Vector3(0, 0.08, -0.08))
		"car_quiet":
			for i in 4:
				Prints._add(out, Toon.cylinder(0.19 - 0.012 * i, 0.032, Prints._m(["8d8fa6", "a3a5ba"][i % 2], 0.004)), Vector3(0.01 * i, -0.05 + 0.034 * i, 0))
			Prints._add(out, Toon.box(Vector3(0.05, 0.15, 0.4), Prints._m("e0405a", 0.003)), Vector3(0, 0, 0))
		"car_glow":
			Prints._add(out, Toon.mesh(Item._ring(0.13, 0.022), DenGear.glow(Color("ff5cf0"))), Vector3.ZERO)
			Prints._add(out, Toon.mesh(Item._ring(0.1, 0.02), DenGear.glow(Color("c65cff"))), Vector3(0, 0.02, 0))
			Prints._add(out, Toon.box(Vector3(0.07, 0.05, 0.05), dark), Vector3(0.13, 0.01, 0))
		"hand_drill":
			# It points ahead. The left hand holds it from behind, and the right one cranks.
			Prints._add(out, Toon.cylinder(0.045, 0.16, Prints._m("d8342c", 0.006), 0.06), Vector3(0, 0, 0.26), Vector3(PI / 2.0, 0, 0))
			Prints._add(out, Toon.cylinder(0.022, 0.4, steel), Vector3(0, 0, 0.03), Vector3(PI / 2.0, 0, 0))
			Prints._add(out, Toon.cylinder(0.04, 0.09, dark), Vector3(0, 0, -0.17), Vector3(PI / 2.0, 0, 0))
			Prints._add(out, Toon.cylinder(0.004, 0.22, steel, 0.02), Vector3(0, 0, -0.32), Vector3(-PI / 2.0, 0, 0))
			for i in 6:
				var ring := Toon.mesh(Item._ring(0.02 - 0.002 * i, 0.005), Prints._m("8b93a6"))
				Prints._add(out, ring, Vector3(0, 0, -0.24 - 0.028 * i), Vector3(PI / 2.0 + 0.35, 0, 0))
			var crank := Node3D.new()
			crank.name = "Crank"
			crank.position = Vector3(0.05, 0, 0.05)
			out.add_child(crank)
			var gear := Toon.cylinder(0.1, 0.03, Prints._m("8f7bea", 0.006))
			gear.rotation.z = PI / 2.0
			crank.add_child(gear)
			for i in 12:
				var tooth := Toon.box(Vector3(0.03, 0.025, 0.025), Prints._m("8f7bea", 0.003))
				tooth.position = Vector3(0, 0.105 * cos(TAU * i / 12.0), 0.105 * sin(TAU * i / 12.0))
				tooth.rotation.x = TAU * i / 12.0
				crank.add_child(tooth)
			var arm := Toon.box(Vector3(0.02, 0.17, 0.035), steel)
			arm.position = Vector3(0.03, 0.085, 0)
			crank.add_child(arm)
			var grip := Toon.cylinder(0.026, 0.12, Prints._m("d8342c", 0.005))
			grip.rotation.z = PI / 2.0
			grip.position = Vector3(0.095, 0.16, 0)
			crank.add_child(grip)
	return out
