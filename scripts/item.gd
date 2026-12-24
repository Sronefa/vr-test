class_name Item
extends RigidBody3D
## Something the player can pick up: food to bring home, or first aid.

signal bumped(pos: Vector3, loudness: float)

const KINDS := {
	"cookie": {food = true, label = "cookie crumb"},
	"sugar": {food = true, label = "sugar cube"},
	"cheese": {food = true, label = "cheese"},
	"berry": {food = true, label = "blueberry"},
	"tissue": {food = false, label = "tissue: bandage, slows bleeding"},
	"thread": {food = false, label = "thread: tourniquet, stops a limb bleeding"},
	"match": {food = false, label = "matchstick: splint, sets a broken limb"},
	"toothpick": {food = false, label = "toothpick: stab her if you are pinned"},
}

var kind := ""
var holder: Node3D
var _last_speed := 0.0


static func create(item_kind: String) -> Item:
	var item := Item.new()
	item.kind = item_kind
	item.name = item_kind.capitalize()
	item.collision_layer = Layers.ITEM
	item.collision_mask = Layers.WORLD | Layers.ITEM
	item.mass = 2.0
	item.continuous_cd = true
	var size := Vector3(0.35, 0.35, 0.35)
	var visual: MeshInstance3D
	match item_kind:
		"cookie":
			visual = Toon.cylinder(0.25, 0.2, Toon.mat(Color("c98a4b"), 0.015))
			size = Vector3(0.45, 0.2, 0.45)
		"sugar":
			visual = Toon.box(Vector3(0.38, 0.38, 0.38), Toon.mat(Color("ffffff"), 0.015))
		"cheese":
			var prism := PrismMesh.new()
			prism.size = Vector3(0.45, 0.3, 0.35)
			visual = Toon.mesh(prism, Toon.mat(Color("ffc93c"), 0.015))
			size = Vector3(0.45, 0.3, 0.35)
		"berry":
			visual = Toon.ball(0.2, Toon.mat(Color("4a5bd4"), 0.015))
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
		"toothpick":
			visual = Toon.cylinder(0.04, 1.1, Toon.mat(Color("f0d9a8"), 0.01), 0.005)
			visual.rotation.x = -PI / 2.0
			size = Vector3(0.1, 0.1, 1.1)
	item.add_child(visual)
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	item.add_child(shape)
	item.contact_monitor = true
	item.max_contacts_reported = 1
	item.body_entered.connect(item._on_hit)
	return item


func is_food() -> bool:
	return KINDS[kind].food


func label() -> String:
	return KINDS[kind].label


func grab(hand: Node3D) -> void:
	if holder != null:
		holder.call("lose_item")
	holder = hand
	freeze = true


func release(velocity: Vector3) -> void:
	holder = null
	freeze = false
	linear_velocity = velocity.limit_length(9.0)


func _physics_process(_dt: float) -> void:
	if holder != null:
		global_transform = holder.global_transform.translated_local(Vector3(0, 0, -0.12))
	else:
		_last_speed = linear_velocity.length()


func _on_hit(_body: Node) -> void:
	if holder == null and _last_speed > 1.5:
		bumped.emit(global_position, clampf(_last_speed / 8.0, 0.1, 1.0))
