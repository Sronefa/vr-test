class_name Item
extends RigidBody3D
## Something the player can pick up: food, water or first aid.

const KINDS := {
	"crumb": {food = true, label = "fresh crumb"},
	"tiny": {food = true, label = "tiny crumb, hardly a bite"},
	"stale": {food = true, label = "old crumb, smells off"},
	"sugar": {food = true, label = "sugar cube"},
	"cheese": {food = true, label = "cheese"},
	"chocolate": {food = true, label = "chocolate from her nightstand"},
	"water": {food = true, label = "bead of water"},
	"grape": {food = true, label = "grape, needs both arms", bites = 4, heavy = true},
	"biscuit": {food = true, label = "big scrap, needs both arms", bites = 3, heavy = true},
	"hair": {food = false, label = "her hair: throw it at a brass pin to climb it"},
	"nail": {food = false, label = "nail clipping: a sharp blade"},
	"console": {food = false, label = "game console"},
	"computer": {food = false, label = "computer, hold on and it comes along", heavy = true},
	"gamepad": {food = false, label = "controller"},
	"ball": {food = false, label = "ball: throw it at the pans"},
	"keyboard": {food = false, label = "keyboard: bring it to the television"},
	"mouse": {food = false, label = "mouse: bring it to the television"},
	"smartphone": {food = false, label = "smartphone, just your size"},
	"pad": {food = false, label = "used cotton pad: your pillow"},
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
	"bandage": {food = false, label = "roll of bandage: wrap it around a wound", uses = 3},
	"grapple": {food = false, label = "grappling hook: aim, and hold the trigger", uses = 14},
	"gloves": {food = false, label = "suction gloves: put your other hand in"},
	"parachute": {food = false, label = "parachute: hold it to your back", big = true},
	"bead": {food = false, label = "glass bead: the computer takes them"},
	"earring": {food = false, label = "her lost earring: worth a lot of beads"},
	"shard": {food = false, label = "bit of plastic: the printer eats it"},
	"rattler": {food = false, label = "plastic cake. Something rattles in it", big = true},
	"printer_frame": {food = false, label = "frame of a tiny machine", big = true},
	"printer_plate": {food = false, label = "glass plate in a tray", big = true},
	"printer_motor": {food = false, label = "little motor"},
	"printer_arm": {food = false, label = "rail with two belts", big = true},
	"printer_nozzle": {food = false, label = "brass nozzle, sticky"},
	"match": {food = false, label = "wood splinter: splint, sets a broken limb"},
}
## What food can look like, the likelier ones more than once, and how large next to the sculpture.
const LOOKS := {
	"crumb": [["bread", 1.1], ["bread", 1.1], ["bread", 1.1], ["toast", 1.1], ["cornflake", 0.95], ["rice", 1.0], ["crisp", 0.7], ["lettuce", 0.45]],
	"tiny": [["tiny", 1.0]],
	"stale": [["mouldy", 0.62], ["mouldy", 0.62], ["trodden", 0.65]],
	"cheese": [["cheese", 0.85]],
	"chocolate": [["chocolate", 0.8]],
	"grape": [["grape", 0.9]],
	"biscuit": [["biscuit", 1.0], ["biscuit", 1.0], ["pepperoni", 0.85], ["spaghetti", 0.8], ["lettuce", 0.9]],
	"grime": [["grime", 0.85]],
	"leftover": [["chewed", 0.75]],
	"solecrumb": [["trodden", 0.65]],
}
const TINY := 24  # versions of the tiny ones, see Scraps

var kind := ""
var holder: Node3D:
	set(value):
		holder = value
		set_physics_process(holder != null or _below != null)  # a hundred things lie about
var helper: Node3D  # the second hand on something heavy
var bites := 1
var uses := 1  # of a tool
var touched := false  # by you
var found := false  # she has noticed that
var laid := Vector3.ZERO  # where she put it as bait
var stowed := false:
	set(value):
		stowed = value
		visible = true
		_resize()
var look := 0  # decides version and size of a scrap, so that it is the same one after a break
var _visual: MeshInstance3D
var _below: Node3D  # its shadow and its spit, only there while it lies on something
var _tall := 0.0  # of a scrap
var _size := Vector3.ZERO  # of its solid box


## `as_look` is an earlier item's `look`, or -1 for any.
static func create(item_kind: String, as_look := -1) -> Item:
	var item := Item.new()
	item.kind = item_kind
	item.look = as_look if as_look >= 0 else randi() % 1000000
	item.name = item_kind.capitalize()
	item.add_to_group("items")
	item.collision_layer = Layers.ITEM
	item.collision_mask = Layers.WORLD | Layers.ITEM
	if item_kind == "tiny":
		item.collision_layer = Layers.TINY  # nothing trips over it
		item.collision_mask = Layers.WORLD
		item.add_to_group("tiny")
	item.bites = KINDS[item_kind].get("bites", 1)
	item.uses = KINDS[item_kind].get("uses", 1)
	item.mass = 12.0 if item.is_heavy() else (0.3 if item_kind == "tiny" else 2.0)
	item.continuous_cd = true
	var size := Vector3(0.35, 0.35, 0.35)
	var visual: MeshInstance3D
	match item_kind:
		_ when LOOKS.has(item_kind):
			visual = item._scrap()
			size = (visual.get_child(0) as MeshInstance3D).mesh.get_aabb().size * visual.get_child(0).scale
			item._tall = size.y
			size = size.max(Vector3(0.05, 0.05, 0.05) if item_kind == "tiny" else Vector3(0.2, 0.1, 0.2))
			visual.position.y = -size.y / 2.0
		"sugar":
			visual = Toon.box(Vector3(0.38, 0.38, 0.38), Toon.mat(Color("ffffff"), 0.015))
		"water":
			visual = Toon.ball(0.19, Toon.mat(Color("8fdcff"), 0.01))
		"hair":
			visual = Toon.mesh(_ring(0.24, 0.05), Toon.mat(Color("d8b86a"), 0.01))
			size = Vector3(0.5, 0.12, 0.5)
		"nail":
			visual = Toon.mesh(_crescent(), Toon.mat(Color("f7ead2"), 0.008))
			size = Vector3(0.6, 0.06, 0.3)
		"console":
			visual = console_box()
			size = Vector3(0.44, 0.14, 0.34)
		"computer":
			visual = tower()
			size = Vector3(0.22, 0.42, 0.38)
		"gamepad":
			visual = game_pad()
			size = Vector3(0.32, 0.08, 0.2)
		"keyboard":
			visual = keyboard()
			size = Vector3(0.54, 0.05, 0.27)
		"mouse":
			visual = mouse()
			size = Vector3(0.09, 0.06, 0.13)
		"smartphone":
			visual = Smartphone.model()
			size = Vector3(Smartphone.BODY.x, Smartphone.BODY.y, 0.03)
		"ball":
			visual = Toon.ball(0.17, Toon.mat(Color("ff8a5c"), 0.01))
			for turn: float in [0.0, PI / 2.0]:
				var seam := Toon.mesh(_ring(0.168, 0.008), Toon.mat(Color("fff0d8")))
				seam.rotation.x = turn
				visual.add_child(seam)
			var rubber := PhysicsMaterial.new()
			rubber.bounce = 0.72
			rubber.friction = 0.6
			item.physics_material_override = rubber
		"pad":
			visual = _pad()
			size = Vector3(0.8, 0.14, 0.8)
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
		_ when Prints.SIZES.has(item_kind):
			visual = Prints.create(item_kind)
			size = Prints.SIZES[item_kind]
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
	item._size = size
	shape.shape = b
	if item_kind == "ball":
		shape.shape = SphereShape3D.new()
		(shape.shape as SphereShape3D).radius = 0.17
	item.add_child(shape)
	if item_kind == "smartphone":
		item.add_child(Smartphone.new(item, visual))
	Toon.by_lamp(item)
	return item


func _ready() -> void:
	holder = holder  # stops it from running in every tick


## One of the sculpted scraps, turned and sized its own way, standing on its origin.
func _scrap() -> MeshInstance3D:
	var luck := RandomNumberGenerator.new()
	luck.seed = look
	var choice: Array = LOOKS[kind][luck.randi() % LOOKS[kind].size()]
	var version: int = look % TINY if kind == "tiny" else luck.randi()
	var scrap := Scraps.create(choice[0], version)
	scrap.scale = Vector3.ONE * choice[1] * luck.randf_range(0.88, 1.12)
	var base := MeshInstance3D.new()
	base.add_child(scrap)
	if kind == "tiny":
		scrap.visibility_range_end = 14.0
		return base
	_below = Node3D.new()
	base.add_child(_below)
	var box := scrap.mesh.get_aabb().size * scrap.scale
	var shade := Scraps.shade(Vector2(box.x, box.z))
	shade.position.y = 0.006
	_below.add_child(shade)
	for spit: MeshInstance3D in scrap.get_children():
		scrap.remove_child(spit)
		spit.scale = scrap.scale
		_below.add_child(spit)
	return base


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
## Grey, with a lid for games as thin as paper, and a lamp that still burns.
static func console_box() -> MeshInstance3D:
	var box := Toon.box(Vector3(0.44, 0.11, 0.34), Toon.mat(Color("cfc9d8"), 0.01))
	var add := func(size: Vector3, at: Vector3, color: String) -> void:
		var part := Toon.box(size, Toon.mat(Color(color)))
		part.position = at
		box.add_child(part)
	add.call(Vector3(0.26, 0.012, 0.16), Vector3(0, 0.058, -0.03), "8a84a0")
	add.call(Vector3(0.45, 0.03, 0.345), Vector3(0, -0.035, 0), "5b5570")
	add.call(Vector3(0.05, 0.02, 0.01), Vector3(-0.06, 0.02, -0.172), "3a2d38")
	add.call(Vector3(0.05, 0.02, 0.01), Vector3(0.03, 0.02, -0.172), "3a2d38")
	add.call(Vector3(0.05, 0.015, 0.03), Vector3(-0.17, 0.06, -0.12), "ff5c9a")
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.albedo_color = Color("ff3a4a")
	var lamp := Toon.ball(0.013, red)
	lamp.position = Vector3(0.17, 0.02, -0.17)
	box.add_child(lamp)
	return box


## A computer the size of a sugar cube, to her. One sticker says it is hers.
static func tower() -> MeshInstance3D:
	var box := Toon.box(Vector3(0.2, 0.42, 0.36), Toon.mat(Color("ece4d2"), 0.01))
	var add := func(size: Vector3, at: Vector3, color: String) -> void:
		var part := Toon.box(size, Toon.mat(Color(color)))
		part.position = at
		box.add_child(part)
	for y: float in [0.15, 0.1]:
		add.call(Vector3(0.15, 0.03, 0.01), Vector3(0, y, -0.182), "b8ad98")
	for i in 5:
		add.call(Vector3(0.13, 0.008, 0.01), Vector3(0, -0.08 - 0.022 * i, -0.182), "8a8070")
	add.call(Vector3(0.06, 0.06, 0.01), Vector3(-0.03, 0.02, -0.182), "ff7fae")
	add.call(Vector3(0.01, 0.12, 0.16), Vector3(0.1, 0.05, 0.02), "7a5cc8")
	var green := StandardMaterial3D.new()
	green.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	green.albedo_color = Color("5cff8a")
	var lamp := Toon.ball(0.011, green)
	lamp.position = Vector3(0.05, 0.03, -0.182)
	box.add_child(lamp)
	return box


## Printed in one go, letters and all. Its first child is what you type on.
static func keyboard() -> MeshInstance3D:
	var base := Toon.box(Vector3(0.53, 0.02, 0.26), Toon.mat(Color("cfc9d8"), 0.006))
	var keys := Keys.create(0.045)
	keys.position.y = 0.01
	base.add_child(keys)
	return base


static func mouse() -> MeshInstance3D:
	var body := Toon.ball(0.05, Toon.mat(Color("cfc9d8"), 0.005))
	body.scale = Vector3(0.8, 0.55, 1.2)
	var add := func(part: MeshInstance3D, at: Vector3) -> void:
		part.position = at
		body.add_child(part)
	add.call(Toon.box(Vector3(0.003, 0.02, 0.05), Toon.mat(Color("5b5570"))), Vector3(0, 0.036, -0.026))
	var wheel := Toon.cylinder(0.012, 0.01, Toon.mat(Color("ff5c9a")))
	wheel.rotation.z = PI / 2.0
	add.call(wheel, Vector3(0, 0.044, -0.022))
	return body


static func game_pad() -> MeshInstance3D:
	var pad := Toon.box(Vector3(0.24, 0.05, 0.13), Toon.mat(Color("cfc9d8"), 0.008))
	var add := func(part: MeshInstance3D, at: Vector3) -> void:
		part.position = at
		pad.add_child(part)
	for s: float in [-1.0, 1.0]:
		var grip := Toon.ball(0.055, Toon.mat(Color("cfc9d8"), 0.008))
		grip.scale = Vector3(1.0, 0.7, 1.5)
		add.call(grip, Vector3(s * 0.115, -0.005, 0.03))
	for size: Vector3 in [Vector3(0.07, 0.014, 0.022), Vector3(0.022, 0.014, 0.07)]:
		add.call(Toon.box(size, Toon.mat(Color("3a2d38"))), Vector3(-0.09, 0.03, -0.01))
	for b: Array in [[Vector3(0.07, 0.03, 0.01), "ff5c9a"], [Vector3(0.115, 0.03, -0.02), "ffd166"]]:
		add.call(Toon.cylinder(0.018, 0.016, Toon.mat(Color(b[1]))), b[0])
	# What it picked up in there.
	for m: Array in [[Vector3(-0.03, 0.026, 0.04), 0.03], [Vector3(0.02, 0.026, -0.045), 0.022], [Vector3(0.13, 0.02, 0.07), 0.026]]:
		var fur := Toon.ball(m[1], Toon.mat(Color("a9b98c")))
		fur.scale.y = 0.4
		add.call(fur, m[0])
	return pad


## She took her make-up off with it, and then she cleaned her ears.
static func _pad() -> MeshInstance3D:
	var pad := Toon.cylinder(0.4, 0.1, Toon.mat(Color("e9dfcd"), 0.012), 0.37)
	var rim := Toon.cylinder(0.41, 0.045, Toon.mat(Color("d6c8b0")))
	pad.add_child(rim)
	var luck := RandomNumberGenerator.new()
	luck.seed = 2
	for stain: Array in [["d9a184", 0.27, -0.06, 0.04], ["b56a66", 0.13, 0.12, 0.13], ["2c2530", 0.11, -0.16, -0.14], ["59505f", 0.075, 0.03, -0.2],
			["c98a1e", 0.1, 0.17, -0.09], ["9a5d10", 0.055, 0.2, -0.06], ["c98a1e", 0.05, 0.07, 0.24]]:
		for i in 3:
			var blot := SphereMesh.new()
			blot.radius = stain[1] * (1.0 if i == 0 else luck.randf_range(0.35, 0.6))
			blot.height = 0.016 if stain[0] not in ["c98a1e", "9a5d10"] else 0.07
			var patch := Toon.mesh(blot, Toon.mat(Color(stain[0])))
			var off: Vector2 = Vector2.ZERO if i == 0 else Vector2.from_angle(luck.randf() * TAU) * stain[1] * 0.8
			patch.position = Vector3(stain[2] + off.x, 0.05 + 0.002 * i, stain[3] + off.y)
			pad.add_child(patch)
	return pad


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


## How far `p` is from its surface.
func gap_to(p: Vector3) -> float:
	var half := _size / 2.0
	var at := to_local(p)
	return at.distance_to(at.clamp(-half, half))


func is_heavy() -> bool:
	return KINDS[kind].get("heavy", false)


## Small enough for the belt.
func is_small() -> bool:
	return kind not in ["cheese", "match", "keyboard"] and not is_heavy() and not KINDS[kind].get("big", false)


func lifted() -> bool:
	return holder != null and (not is_heavy() or helper != null)


## Something heavy only leaves the floor once both hands hold it.
func grab(hand: Node3D) -> void:
	stowed = false
	touched = true
	found = false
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
	_resize()
	return bites <= 0


## Smaller after a bite, but still on the floor, and smaller on the belt.
func _resize() -> void:
	var left := 0.55 if stowed else lerpf(0.5, 1.0, float(bites) / KINDS[kind].get("bites", 1))
	_visual.scale = Vector3.ONE * left
	_visual.position.y = 0.0 if stowed else (left - 1.0) * _tall / 2.0


func _physics_process(_dt: float) -> void:
	if _below != null:
		_below.visible = holder == null and linear_velocity.length_squared() < 0.5 and global_basis.y.y > 0.95
	if holder == null:
		return
	if kind == "grapple" and holder is Hand:
		var way := Gadgets.aim(holder)
		global_transform = Transform3D(way, holder.global_position - way.z * 0.04 + way.y * 0.07)
	elif not is_heavy():
		# In a hand it sits in front of the fist, in a slot it stands upright.
		if kind == "smartphone" and not stowed and holder is Hand:
			global_transform = Smartphone.held_by(holder)
			return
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
		# The computer is meant to come along with you, however fast you walk.
		var fast := kind == "computer"
		linear_velocity = Vector3(0, linear_velocity.y, 0) + (pull * (6.0 if fast else 3.0)).limit_length(2.4 if fast else 0.9)
