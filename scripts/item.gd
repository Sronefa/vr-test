class_name Item
extends RigidBody3D
## Something the player can pick up: food, water or first aid.

const KINDS := {
	"crumb": {food = true, label = "fresh crumb"},
	"stale": {food = true, label = "old crumb, smells off"},
	"sugar": {food = true, label = "sugar cube"},
	"cheese": {food = true, label = "cheese"},
	"chocolate": {food = true, label = "chocolate from her nightstand"},
	"water": {food = true, label = "bead of water"},
	"grape": {food = true, label = "grape, needs both arms", bites = 4, heavy = true},
	"biscuit": {food = true, label = "piece of biscuit, needs both arms", bites = 3, heavy = true},
	"hair": {food = false, label = "her hair: throw it at a brass pin to climb it"},
	"nail": {food = false, label = "nail clipping: a sharp blade"},
	"gum": {food = false, label = "gum: press it between your hands to climb walls"},
	"ointment": {food = false, label = "ointment: heals an infected wound"},
	"sweat": {food = true, label = "bead of sweat"},
	"grime": {food = true, label = "scrap from under her foot"},
	"leftover": {food = true, label = "bit of food from between her teeth"},
	"solecrumb": {food = true, label = "crumb that stuck under her foot"},
	"saliva": {food = true, label = "drop of her saliva"},
	"toy_apple": {food = true, label = "apple?"},
	"toy_cheese": {food = true, label = "cheese?"},
	"toy_cake": {food = true, label = "cake?"},
	"toy_egg": {food = true, label = "egg?"},
	"real_apple": {food = true, label = "apple?"},
	"real_cheese": {food = true, label = "cheese?"},
	"real_cake": {food = true, label = "cake?"},
	"real_egg": {food = true, label = "egg?"},
	"foul_apple": {food = true, label = "apple?"},
	"foul_cheese": {food = true, label = "cheese?"},
	"foul_cake": {food = true, label = "cake?"},
	"foul_egg": {food = true, label = "egg?"},
	"tissue": {food = false, label = "tissue: bandage, slows bleeding"},
	"thread": {food = false, label = "thread: tourniquet, stops a limb bleeding"},
	"match": {food = false, label = "wood splinter: splint, sets a broken limb"},
}

var kind := ""
var holder: Node3D
var helper: Node3D  # the second hand on something heavy
var bites := 1
var stowed := false:
	set(value):
		stowed = value
		visible = true
		_visual.scale = Vector3.ONE * (0.55 if value else 1.0)
var _visual: MeshInstance3D


static func create(item_kind: String) -> Item:
	var item := Item.new()
	item.kind = item_kind
	item.name = item_kind.capitalize()
	item.add_to_group("items")
	item.collision_layer = Layers.ITEM
	item.collision_mask = Layers.WORLD | Layers.ITEM
	item.bites = KINDS[item_kind].get("bites", 1)
	item.mass = 12.0 if item.is_heavy() else 2.0
	item.continuous_cd = true
	var size := Vector3(0.35, 0.35, 0.35)
	var visual: MeshInstance3D
	match item_kind:
		"crumb", "stale":
			var tone := Color("d99a50") if item_kind == "crumb" else Color("8a9a68")
			visual = Toon.cylinder(0.25, 0.2, Toon.mat(tone, 0.015))
			size = Vector3(0.45, 0.2, 0.45)
		"sugar":
			visual = Toon.box(Vector3(0.38, 0.38, 0.38), Toon.mat(Color("ffffff"), 0.015))
		"cheese":
			var prism := PrismMesh.new()
			prism.size = Vector3(0.45, 0.3, 0.35)
			visual = Toon.mesh(prism, Toon.mat(Color("ffc93c"), 0.015))
			size = Vector3(0.45, 0.3, 0.35)
		"chocolate":
			visual = Toon.box(Vector3(0.36, 0.16, 0.36), Toon.mat(Color("5a2f22"), 0.015))
			var swirl := Toon.ball(0.13, Toon.mat(Color("8a4a32")))
			swirl.position.y = 0.08
			visual.add_child(swirl)
			size = Vector3(0.36, 0.2, 0.36)
		"water":
			visual = Toon.ball(0.19, Toon.mat(Color("8fdcff"), 0.01))
		"grape":
			visual = Toon.ball(0.42, Toon.mat(Color("8a5bd0"), 0.015))
			visual.scale = Vector3(0.95, 1.1, 0.95)
			size = Vector3(0.7, 0.8, 0.7)
		"biscuit":
			visual = Toon.cylinder(0.5, 0.16, Toon.mat(Color("d9a35c"), 0.015))
			for p: Vector2 in [Vector2(0.2, 0.1), Vector2(-0.15, 0.25), Vector2(-0.2, -0.2), Vector2(0.15, -0.25)]:
				var chip := Toon.ball(0.06, Toon.mat(Color("5a3322")))
				chip.position = Vector3(p.x, 0.08, p.y)
				visual.add_child(chip)
			size = Vector3(0.9, 0.16, 0.9)
		"hair":
			visual = Toon.mesh(_ring(0.24, 0.05), Toon.mat(Color("d8b86a"), 0.01))
			size = Vector3(0.5, 0.12, 0.5)
		"nail":
			visual = Toon.mesh(_crescent(), Toon.mat(Color("f7ead2"), 0.008))
			size = Vector3(0.6, 0.06, 0.3)
		"gum":
			visual = Toon.ball(0.13, Toon.mat(Color("ff8fc0"), 0.01))
			visual.scale = Vector3(1.2, 0.8, 1.0)
			size = Vector3(0.28, 0.2, 0.26)
		"ointment":
			visual = Toon.ball(0.17, Toon.mat(Color("7fe0c0"), 0.012))
			visual.scale = Vector3(1.0, 0.6, 1.0)
			size = Vector3(0.34, 0.2, 0.34)
		"sweat":
			visual = Toon.ball(0.19, Toon.mat(Color("e3dc9c"), 0.01))
		"grime":
			visual = Toon.cylinder(0.24, 0.12, Toon.mat(Color("5a4338"), 0.015))
			size = Vector3(0.45, 0.14, 0.45)
		"leftover":
			visual = Toon.ball(0.15, Toon.mat(Color("c9b27a"), 0.01))
			visual.scale = Vector3(1.4, 0.7, 1.0)
			for p: Vector3 in [Vector3(0.1, 0.05, 0.05), Vector3(-0.1, 0.03, -0.06), Vector3(0.0, 0.08, 0.08)]:
				var bit := Toon.ball(0.08, Toon.mat(Color("7f9a4a") if p.x < 0.0 else Color("b5794a")))
				bit.position = p
				visual.add_child(bit)
			size = Vector3(0.42, 0.22, 0.3)
		"solecrumb":
			visual = Toon.cylinder(0.25, 0.09, Toon.mat(Color("a87c4c"), 0.015))
			for i in 7:
				var speck := Toon.ball(0.045, Toon.mat(FriendBody.DIRT.darkened(0.1 * (i % 3))))
				speck.position = Vector3(0.17, 0.045, 0).rotated(Vector3.UP, i * 2.4) * (1.0 if i % 2 == 0 else 0.6)
				speck.scale.y = 0.5
				visual.add_child(speck)
			size = Vector3(0.45, 0.12, 0.45)
		"saliva":
			visual = Toon.ball(0.2, Toon.mat(Color("dfe8e6"), 0.01))
			visual.scale = Vector3(1.1, 0.85, 1.0)
			for p: Vector3 in [Vector3(0.09, 0.15, 0.06), Vector3(-0.07, 0.16, 0.08), Vector3(0.0, 0.17, -0.08)]:
				var bubble := Toon.ball(0.04, Toon.mat(Color("ffffff")))
				bubble.position = p
				visual.add_child(bubble)
		"tissue":
			visual = Toon.box(Vector3(0.45, 0.06, 0.35), Toon.mat(Color("f4f6ff"), 0.012))
			size = Vector3(0.45, 0.1, 0.35)
		"thread":
			visual = Toon.cylinder(0.16, 0.16, Toon.mat(Color("e0405a"), 0.012))
			size = Vector3(0.32, 0.16, 0.32)
		"match":
			visual = Toon.box(Vector3(0.08, 0.08, 0.9), Toon.mat(Color("e8c990"), 0.01))
			var tip := Toon.ball(0.08, Toon.mat(Color("d03030")))
			tip.position.z = -0.45
			visual.add_child(tip)
			size = Vector3(0.1, 0.1, 0.95)
		_:
			visual = _toy(item_kind)
			size = Vector3(0.3, 0.24, 0.3)
	var holder_mesh := MeshInstance3D.new()  # scales without touching the shape
	holder_mesh.add_child(visual)
	item._visual = holder_mesh
	item.add_child(holder_mesh)
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	item.add_child(shape)
	Toon.by_lamp(item)
	return item


func is_food() -> bool:
	return KINDS[kind].food


func label() -> String:
	return KINDS[kind].label


static func _ring(radius: float, thick: float) -> Mesh:
	var ring := TorusMesh.new()
	ring.inner_radius = radius - thick
	ring.outer_radius = radius + thick
	ring.rings = 16
	ring.ring_segments = 6
	return ring


## A curved clipping, thin and pointed at both ends.
static func _crescent() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	const N := 10
	for i in N:
		var ring := []
		for j in 2:
			var a := lerpf(0.35, PI - 0.35, float(i + j) / N)
			var wide := 0.09 * sin(PI * float(i + j) / N) + 0.004
			var out := Vector3(cos(a) * 0.34, 0, 0.14 - sin(a) * 0.34)
			var dir := Vector3(cos(a), 0, -sin(a))
			ring.append([out + dir * wide, out - dir * wide * 0.6 + Vector3(0, 0.02, 0), out - dir * wide * 0.6 - Vector3(0, 0.02, 0)])
		for side in 3:
			var n := (side + 1) % 3
			for v: Vector3 in [ring[0][side], ring[1][n], ring[1][side], ring[0][side], ring[0][n], ring[1][n]]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## From the kitchen of the dollhouse. The plastic ones shine and have a seam. A real one has
## neither, and a foul one has specks on its underside.
static func _toy(of: String) -> MeshInstance3D:
	var real := not of.begins_with("toy_")
	var line := 0.012
	var out: MeshInstance3D
	match of.get_slice("_", 1):
		"apple":
			out = Toon.ball(0.14, Toon.mat(Color("d84a42") if real else Color("ff5a50"), line))
			var stalk := Toon.cylinder(0.012, 0.09, Toon.mat(Color("6b4a2c")))
			stalk.position.y = 0.16
			out.add_child(stalk)
		"cheese":
			var wedge := PrismMesh.new()
			wedge.size = Vector3(0.3, 0.2, 0.22)
			out = Toon.mesh(wedge, Toon.mat(Color("f0bd45") if real else Color("ffd23f"), line))
		"cake":
			out = Toon.cylinder(0.15, 0.12, Toon.mat(Color("ecc9a0") if real else Color("ffe0b8"), line))
			var icing := Toon.cylinder(0.155, 0.05, Toon.mat(Color("f29ab0") if real else Color("ff8fb0")))
			icing.position.y = 0.07
			out.add_child(icing)
		_:
			out = Toon.ball(0.11, Toon.mat(Color("f3e6d2") if real else Color("ffffff"), line))
			out.scale.y = 1.25
	if not real:
		var seam := Toon.mesh(_ring(0.13, 0.006), Toon.mat(Color("ffffff")))
		seam.rotation.x = PI / 2.0
		out.add_child(seam)
		var shine := Toon.ball(0.03, Toon.mat(Color("ffffff")))
		shine.position = Vector3(0.05, 0.09, 0.08)
		out.add_child(shine)
	elif of.begins_with("foul_"):
		for i in 6:
			var speck := Toon.ball(0.022, Toon.mat(FriendBody.DIRT.darkened(0.1 * (i % 3))))
			speck.position = Vector3(0.1, -0.05 - 0.02 * (i % 2), 0).rotated(Vector3.UP, i * 1.1)
			out.add_child(speck)
	return out


func is_heavy() -> bool:
	return KINDS[kind].get("heavy", false)


## Small enough for the belt.
func is_small() -> bool:
	return kind not in ["cheese", "match"] and not is_heavy()


func lifted() -> bool:
	return holder != null and (not is_heavy() or helper != null)


## Something heavy only leaves the floor once both hands hold it.
func grab(hand: Node3D) -> void:
	stowed = false
	if is_heavy() and holder != null and holder != hand:
		helper = hand
		freeze = true
		return
	if holder != null:
		holder.call("lose_item")
	holder = hand
	freeze = not is_heavy()


func release(velocity: Vector3) -> void:
	for hand: Node3D in [holder, helper]:
		if hand != null:
			hand.call("lose_item")
	holder = null
	helper = null
	stowed = false
	freeze = false
	linear_velocity = velocity.limit_length(2.0 if is_heavy() else 9.0)


## One bite. True when nothing is left.
func bite() -> bool:
	if kind.begins_with("toy_"):
		return false
	bites -= 1
	_visual.scale = Vector3.ONE * lerpf(0.5, 1.0, float(bites) / KINDS[kind].get("bites", 1))
	return bites <= 0


func _physics_process(_dt: float) -> void:
	if holder == null:
		return
	if not is_heavy():
		# In a hand it sits in front of the fist, in a slot it stands upright.
		global_transform = holder.global_transform * (Transform3D(Basis(Vector3.RIGHT, PI / 2.0)) if stowed
			else Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.12)))
	elif helper != null:
		var apart := helper.global_position - holder.global_position
		if apart.length() > 1.5:
			release(Vector3.ZERO)
			return
		var side := Vector3(apart.x, 0, apart.z)
		var turn := Basis.looking_at(side.cross(Vector3.UP)) if side.length() > 0.05 else global_basis
		global_transform = Transform3D(turn, holder.global_position + apart / 2.0)
	else:
		# With one hand it only drags along the floor.
		var pull := holder.global_position - global_position
		if pull.length() > 1.6:
			release(Vector3.ZERO)
			return
		pull.y = 0.0
		linear_velocity = Vector3(0, linear_velocity.y, 0) + (pull * 3.0).limit_length(0.9)
