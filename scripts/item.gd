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
	"popcorn": {food = true, label = "popcorn, as big as your chest", bites = 3, big = true},
	"biscuit": {food = true, label = "big scrap, needs both arms", bites = 3, heavy = true},
	"hair": {food = false, label = "her hair: throw it at a brass pin to climb it"},
	"nail": {food = false, label = "nail clipping: a sharp blade"},
	"sword": {food = false, label = "point of a plastic sword: a sharp blade", big = true},
	"wand": {food = false, label = "a witch's wand: lean on it when a leg is broken", big = true},
	"robot_arm": {food = false, label = "hand of a robot: a lot of plastic for the printer", big = true},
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
	# Her decorations, which work after all, and what makes them work. See Heists and Den.
	"den_console": {food = false, label = "tiny game console from her keychain", big = true},
	"den_pad": {food = false, label = "controller: hold it in front of the television"},
	"den_tv": {food = false, label = "flat television: drag it, or tie a thread to it", heavy = true, drag = 1.1},
	"den_computer": {food = false, label = "computer with a glass side: carry it in both arms", heavy = true, drag = 1.3},
	"den_printer": {food = false, label = "a whole 3D printer: tie a thread to it", heavy = true, drag = 1.0},
	"battery": {food = false, label = "battery, as big as you: roll it home", heavy = true, drag = 1.6, uses = 1000},
	# To make a home of the mouse hole. See DenThings.
	"nest_rug": {food = false, label = "old felt rug", heavy = true, drag = 1.6},
	"nest_matchbox": {food = false, label = "matchbox: would make a fine bed", heavy = true, drag = 1.6},
	"nest_bed": {food = false, label = "your bed", heavy = true, drag = 1.6},
	"nest_spool": {food = false, label = "cotton reel: a table", heavy = true, drag = 1.6},
	"nest_cap": {food = false, label = "bottle cap: a stool", heavy = true, drag = 1.8},
	"nest_lid": {food = false, label = "big bottle cap: a door for your hole", heavy = true, drag = 1.6},
	"nest_mint": {food = false, label = "mint leaf: hang it up against the smell", big = true, uses = 6},
	"nest_button": {food = false, label = "button off her coat: a rug", heavy = true, drag = 1.8},
	"nest_ruler": {food = false, label = "broken ruler: would make a desk", heavy = true, drag = 1.6},
	"nest_desk": {food = false, label = "your desk", heavy = true, drag = 1.6},
	"nest_earbud": {food = false, label = "one of her earbuds: a loudspeaker", heavy = true, drag = 1.8},
	"nest_speaker": {food = false, label = "loudspeaker: tap it", heavy = true, drag = 1.8},
	"nest_cloth": {food = false, label = "bit of cloth: a curtain", big = true},
	"nest_curtain": {food = false, label = "curtain: hang it on a wall", big = true},
	"nest_chair": {food = false, label = "gaming chair", heavy = true, drag = 1.8},
	"nest_shelf": {food = false, label = "shelf: hold it to a wall", big = true},
	"nest_sign": {food = false, label = "neon sign: hold it to a wall", big = true},
	"nest_fairy": {food = false, label = "fairy lights: hold them to a wall", big = true},
	"nest_figure": {food = false, label = "little figure for your shelf"},
	"kit_chair": {food = false, label = "gaming chair, folded: set it down at home", big = true},
	"kit_shelf": {food = false, label = "shelf, folded: set it down at home", big = true},
	"kit_sign": {food = false, label = "neon sign, folded: set it down at home", big = true},
	"kit_fairy": {food = false, label = "fairy lights, packed: set them down at home", big = true},
	"nest_leds": {food = false, label = "roll of light strip"},
	"nest_glow": {food = false, label = "glow stick: draw on the walls"},
	"nest_polish": {food = false, label = "nail polish: paint for a whole room"},
	"nest_broom": {food = false, label = "broom, once a toothbrush", big = true},
	"nest_cotton": {food = false, label = "cotton pad: wet it and wipe"},
	"nest_paper": {food = false, label = "photo paper: for a printer or a polaroid", uses = 10},
	"nest_polaroid": {food = false, label = "polaroid: aim and pull the trigger", uses = 9},
	"nest_photo_printer": {food = false, label = "photo printer", big = true, uses = 6},
	"nest_photo": {food = false, label = "photo: hold it to a wall"},
	"nest_poster": {food = false, label = "poster: hold it to a wall", big = true},
	"nest_instant": {food = false, label = "instant picture: hold it to a wall"},
	"cam_body": {food = false, label = "camera without lens or flash", big = true},
	"cam_lens": {food = false, label = "lens of a tiny camera"},
	"cam_flash": {food = false, label = "flash of a tiny camera"},
	"pho_body": {food = false, label = "half of a photo printer", big = true},
	"pho_roller": {food = false, label = "roller of a photo printer", big = true},
	"pho_ink": {food = false, label = "four colours of ink"},
	# For the cars. See Cars and Garage.
	"car_wheel": {food = false, label = "wheel for a toy car", big = true},
	"car_motor": {food = false, label = "motor for a toy car", big = true},
	"car_panel": {food = false, label = "sheet of metal: hold it to a dent", big = true},
	"car_glass": {food = false, label = "windscreen: hold it to the frame", big = true},
	"car_paint": {food = false, label = "spray can: trigger next to a car", uses = 5},
	"car_boost": {food = false, label = "gas bottle: makes a car jump ahead", big = true},
	"car_quiet": {food = false, label = "felt for tyres: she hears less"},
	"car_glow": {food = false, label = "light for under a car"},
	"hand_drill": {food = false, label = "hand drill: there is a hollow behind your wall", big = true},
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
	"popcorn": [["popcorn", 0.8]],
	"grime": [["grime", 0.85]],
	"leftover": [["chewed", 0.75]],
	"solecrumb": [["trodden", 0.65]],
}
const SHARP := ["nail", "sword"]
const DEN := ["den_tv", "den_console", "den_computer", "den_printer"]  # what she thinks of as decoration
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
var _falls := 0.0  # metres per second
var found := false  # she has noticed that
var laid := Vector3.ZERO  # where she put it as bait
var stowed := false:
	set(value):
		stowed = value
		visible = true
		_resize()
var look := 0  # decides version and size of a scrap, so that it is the same one after a break
var left := 1.0:  # of a sugar cube that got wet
	set(value):
		left = value
		_resize()
var shook := 0.0  # how much a drop wobbles, 0 to 1
var shook_by := 0.0  # its last speed
var at_rest := true
var drag := 0.9  # metres a second, along the floor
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
		"sword", "robot_arm":
			visual = Toon.thing(item_kind)
			visual.scale *= Kitchen.K
			size = visual.mesh.get_aabb().size * Kitchen.K
			size = size.max(Vector3(0.08, 0.08, 0.08))
		"wand":
			visual = Figures.wand()
			size = Vector3(0.12, 0.12, 1.6)
		"sugar":
			visual = Held.centred("sugar", item.look)
		"water":
			visual = Held.drop(0.19, Color("a4e6ff"), 0.2)
		"hair":
			visual = _curl()
			size = Vector3(0.5, 0.12, 0.5)
		"nail":
			visual = Held.centred("nail")
			size = Vector3(0.6, 0.06, 0.3)
		"console":
			visual = Gear.console()
			size = Vector3(0.44, 0.14, 0.34)
		"computer":
			visual = Gear.tower()
			size = Vector3(0.22, 0.42, 0.38)
		"gamepad":
			visual = Gear.game_pad()
			size = Vector3(0.32, 0.08, 0.2)
		"keyboard":
			visual = keyboard()
			size = Vector3(0.54, 0.05, 0.27)
		"mouse":
			visual = Gear.mouse()
			size = Vector3(0.09, 0.06, 0.13)
		"smartphone":
			visual = Smartphone.model()
			size = Vector3(Smartphone.BODY.x, Smartphone.BODY.y, 0.03)
		"ball":
			visual = Gear.ball()
			var rubber := PhysicsMaterial.new()
			rubber.bounce = 0.72
			rubber.friction = 0.6
			item.physics_material_override = rubber
		"pad":
			visual = _pad()
			size = Vector3(0.8, 0.14, 0.8)
		"gum":
			visual = Held.centred("gum")
			size = Vector3(0.28, 0.2, 0.26)
		"ointment":
			visual = Held.centred("ointment")
			size = Vector3(0.34, 0.2, 0.34)
		"sweat":
			visual = Held.drop(0.19, Color("efdf7e"), 0.42)
		"saliva":
			visual = Held.drop(0.2, Color("e4f0ea"), 0.5)
			visual.scale = Vector3(1.1, 0.85, 1.0)
			for i in 7:  # bubbles, and a string that hangs from it
				var bubble := Held.drop(0.022 + 0.013 * (i % 3), Color("ffffff"), 0.3)
				bubble.position = Vector3(0.2 * sin(i * 2.4), 0.13 - 0.01 * i, 0.2 * cos(i * 2.4)) * 0.75
				visual.add_child(bubble)
			var string := Toon.cylinder(0.006, 0.26, visual.material_override, 0.03)
			string.position = Vector3(0.05, -0.26, 0.02)
			visual.add_child(string)
		"tissue":
			visual = Held.centred("tissue")
			size = Vector3(0.45, 0.1, 0.35)
		"thread":
			visual = Held.centred("thread")
			size = Vector3(0.32, 0.16, 0.32)
		_ when CarThings.SIZES.has(item_kind):
			visual = CarThings.create(item_kind)
			size = CarThings.SIZES[item_kind]
		_ when Prints.SIZES.has(item_kind):
			visual = Prints.create(item_kind)
			size = Prints.SIZES[item_kind]
		"den_console":
			visual = DenGear.console()
			size = DenGear.CONSOLE
		"den_pad":
			visual = Gear.game_pad()
			Toon.paint(visual)
			size = Vector3(0.32, 0.08, 0.2)
		"den_tv":
			visual = DenGear.tv()
			size = DenGear.TV
		"den_computer":
			visual = DenGear.tower()
			size = DenGear.TOWER
		"den_printer":
			visual = DenGear.printer()
			size = DenGear.PRINTER
		"battery":
			visual = DenGear.battery()
			size = Vector3(DenGear.CELL.x * 2.0, DenGear.CELL.x * 2.0, DenGear.CELL.y)
		_ when DenThings.has(item_kind):
			visual = DenThings.create(item_kind, item.look)
			size = DenThings.size(item_kind, item.look)
		"match":
			visual = Held.centred("match")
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
	if item_kind == "battery":
		var round_ := CylinderShape3D.new()
		round_.radius = DenGear.CELL.x
		round_.height = DenGear.CELL.y
		shape.shape = round_
		shape.rotation.x = PI / 2.0
		item.angular_damp = 0.5
	elif item_kind in DEN:
		item.axis_lock_angular_x = true  # they are never on their side or upside down
		item.axis_lock_angular_z = true
		DenGear.seen_from(visual, 75.0)
	elif item_kind in DenThings.FLAT or DenThings.has(item_kind) and item.is_heavy() or item_kind in ["nest_photo_printer", "nest_figure"]:
		item.axis_lock_angular_x = true
		item.axis_lock_angular_z = true
	item.drag = KINDS[item_kind].get("drag", 0.9)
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
	var scrap := Held.create(choice[0], version) if kind == "popcorn" else Scraps.create(choice[0], version)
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


## Printed in one go, letters and all. Its first child is what you type on.
static func keyboard() -> MeshInstance3D:
	var base := Toon.box(Vector3(0.53, 0.02, 0.26), Toon.mat(Color("cfc9d8"), 0.006))
	var keys := Keys.create(0.045)
	keys.position.y = 0.01
	base.add_child(keys)
	return base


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


## Her hair, coiled up: a few strands that don't quite lie together, and two loose ends.
static func _curl() -> MeshInstance3D:
	var out := MeshInstance3D.new()
	for n in 5:
		var way := PackedVector3Array()
		var from := n * 1.3
		var turns := 1.5 if n < 2 else 1.1
		for i in 26:
			var t := i / 25.0
			var a := from + t * turns * TAU
			var r := 0.235 + 0.028 * sin(a * 2.0 + n) + 0.018 * (n - 2) + (0.07 * maxf(0.0, t - 0.85) / 0.15 if n < 2 else 0.0)
			way.append(Vector3(cos(a) * r, 0.03 * sin(a * 1.5 + n * 2.0) + 0.012 * (n - 2), sin(a) * r))
		out.add_child(Toon.cord(way, 0.013, Toon.mat(Color("e2c276") if n % 2 else Color("c79a4c"), 0.004), 4))
	Toon.fuse(out)
	return out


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


## You carry these in both arms as fast as you walk, and you can run with them.
func is_computer() -> bool:
	return kind in ["computer", "den_computer"]


## Broadside against your chest: it takes up most of what you see in front of you.
func _hug(side: Vector3, middle: Vector3) -> void:
	var on := -side.cross(Vector3.UP).normalized() if side.length() > 0.05 else global_basis.x
	if holder is Hand and (holder as Hand).index == 1:
		on = -on
	var eyes := middle - on
	for n in holder.get_parent().get_children():
		if n is XRCamera3D:
			eyes = (n as Node3D).global_position
	var at := middle + on * _size.x / 2.0
	at += on * maxf(0.0, 0.24 + _size.x / 2.0 - (at - eyes).dot(on))  # never in your face
	at.y = maxf(at.y + 0.1, eyes.y - 0.12 - _size.y * 0.12)
	global_transform = Transform3D(Basis.looking_at(on.cross(Vector3.UP)), at)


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
	var size := 0.55 if stowed else lerpf(0.5, 1.0, float(bites) / KINDS[kind].get("bites", 1))
	size *= lerpf(0.3, 1.0, clampf(left, 0.0, 1.0))
	_visual.scale = Vector3.ONE * size
	_visual.position.y = 0.0 if stowed else (size - 1.0) * (_tall if _tall > 0.0 else _size.y) / 2.0


## Out of shape for a moment, next to its usual size.
func squash(by: Vector3) -> void:
	if not stowed:
		_visual.scale = by


## A burnt match gets black and short, from its head to your fingers.
func char(burnt: float) -> void:
	var coal: MeshInstance3D = get_meta("coal") if has_meta("coal") else null
	if coal == null:
		coal = Toon.box(Vector3(0.075, 0.075, 1.0), Toon.mat(Color("2a2228"), 0.006))
		add_child(coal)
		set_meta("coal", coal)
	var long := 0.12 + 0.5 * burnt
	coal.scale.z = long
	coal.position.z = -0.47 + long / 2.0


## Something big that comes down from a height is heard in the whole house.
func _land() -> void:
	const HARD := 12.0
	if not touched or not is_heavy() or freeze:
		return
	var v := -linear_velocity.y
	_falls = maxf(_falls, v)
	if v > 3.0:
		return
	if _falls > HARD:
		get_tree().call_group("player", "sound", "drop", global_position, 1.0)
	_falls = 0.0


func _physics_process(_dt: float) -> void:
	if _below != null:
		_below.visible = holder == null and linear_velocity.length_squared() < 0.5 and global_basis.y.y > 0.95
	if holder == null:
		_land()
		return
	_falls = 0.0
	if kind == "hand_drill" and holder is Hand and not stowed:
		var ahead := Gadgets.aim(holder)
		global_transform = Transform3D(ahead, holder.global_position - ahead.z * 0.26)
		return
	if kind == "grapple" and holder is Hand:
		var way := Gadgets.aim(holder)
		global_transform = Transform3D(way, holder.global_position - way.z * 0.04 + way.y * 0.07)
	elif not is_heavy():
		# In a hand it sits in front of the fist, in a slot it stands upright.
		if kind == "smartphone" and not stowed and holder is Hand:
			global_transform = Smartphone.held_by(holder)
			return
		if not stowed and holder is Hand and DenThings.has(kind):
			global_transform = DenThings.held(kind, holder)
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
		var middle := holder.global_position + apart / 2.0
		if is_computer():
			_hug(side, middle)
			return
		if DenThings.has(kind):
			# Its front to you, and far enough away that you still see where you are going.
			if side.length() > 0.05 and holder is Hand and (holder as Hand).index == 1:
				turn = turn.rotated(Vector3.UP, PI)
			middle += turn.z * (_size.z / 2.0 + 0.12) - Vector3(0, minf(_size.y / 2.0, 0.3), 0)
		global_transform = Transform3D(turn, middle)
	else:
		# With one hand it only drags along the floor.
		var pull := holder.global_position - global_position
		if pull.length() > 1.6:
			release(Vector3.ZERO)
			return
		pull.y = 0.0
		# The computer is meant to come along with you, however fast you walk.
		var fast := kind == "computer"
		linear_velocity = Vector3(0, linear_velocity.y, 0) + (pull * (6.0 if fast or drag > 1.0 else 3.0)).limit_length(2.4 if fast else drag)
