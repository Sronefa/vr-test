class_name Figures
extends Node3D
## Three figures on the shelf in her bedroom. You can climb them, and each has a part that
## comes off: the point of a sword cuts like a nail, a robot's hand is good plastic for the
## printer, and a witch's wand is a walking stick for someone with a broken leg. She counts
## her figures. See tools/things.py for where the parts were.

const SHELF := 17.8
const NAMES := ["witch", "swordswoman", "robot"]
const AT := {"witch": Vector3(-54.0, SHELF, 43.35), "swordswoman": Vector3(-54.0, SHELF, 45.65), "robot": Vector3(-54.2, SHELF, 48.35)}
## What comes off: whose it is, where its middle is and which way it points, in her space.
const PARTS := {
	"wand": {of = "witch", at = Vector3(0.55, 2.02, -0.42), along = Vector3(0.12, 0.96, -0.25)},
	"sword": {of = "swordswoman", at = Vector3(-0.443, 0.529, -0.953), along = Vector3(-0.512, -0.563, -0.648)},
	"robot_arm": {of = "robot", at = Vector3(0.521, 2.295, -1.08), along = Vector3(0.615, 0.093, -0.783)},
}
const NETS := {
	"witch": [[Vector3(0.12, 0.15, -0.38), Vector3(0.14, 1.3, -0.4), Vector3(0.4, 1.95, -0.4)]],
	"swordswoman": [[Vector3(0.45, 0.15, -0.2), Vector3(0.35, 1.2, -0.25), Vector3(0.1, 2.1, -0.2)]],
	"robot": [[Vector3(0.72, 0.15, -0.95), Vector3(0.66, 0.7, -0.8), Vector3(0.35, 1.2, -0.72), Vector3(0.05, 1.75, -0.5), Vector3(0.0, 2.25, -0.52), Vector3(0.3, 2.3, -0.82)]],
}
const SAID := {
	"wand": "The wand comes off.\nSomething to lean on, if you ever break a leg.",
	"sword": "Snap. The point of the sword. It is sharp.",
	"robot_arm": "The hand pops off.\nThe printer would love this.",
}
const NEAR := 0.35  # metres: an item so close to its place belongs there

var gap := Vector3.INF  # where a part is missing that she hasn't noticed yet, in metres
var _next_look := 0.0
var _on := {}  # part: the item, while it is where it belongs


static func build(k: Kitchen) -> void:
	for who: String in NAMES:
		var look := Toon.thing(who)
		look.basis = place(who).basis
		k.deco(look, AT[who])
		k.shell(look)
		for net: Array in NETS[who]:
			for i in net.size() - 1:
				_net(k, place(who) * (net[i] as Vector3), place(who) * (net[i + 1] as Vector3))
	# A ribbon she keeps her hair clips on hangs down from the shelf: the way up.
	var s := Kitchen.K
	var band := Bedroom._cloth(Bedroom.ROSE, Bedroom.MILK, 0.5)
	k.climb(Vector3(-50.38, 0, 46.9) * s + Vector3(0, 0.3, 0), Vector3(0.24, SHELF * s - 0.3, 1.3 * s), band, SHELF * s, Vector3(-1.5, 0, 0))
	for i in 6:
		var clip := Toon.bevel(Vector3(0.2, 0.34, 0.9), Bedroom._paint([Color("ffd36a"), Color("8fb7ff"), Color("7cc6b8")][i % 3]), 0.05)
		clip.rotation.x = 0.4 * (-1.0 if i % 2 else 1.0)
		k.deco(clip, Vector3(-50.25, 2.6 + 2.6 * i, 46.9))


static func _net(k: Kitchen, from: Vector3, to: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.CLIMB
	body.collision_mask = 0
	body.set_meta("hangs", true)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, from.distance_to(to) + 0.1, 0.4) * Kitchen.K
	shape.shape = box
	body.add_child(shape)
	body.transform = Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) / 2.0 * Kitchen.K)
	k.add_child(body)


## They look into the room.
static func place(who: String) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -PI / 2.0), AT[who])


## Where a part belongs, in metres.
static func mount(part: String) -> Transform3D:
	var p: Dictionary = PARTS[part]
	var way: Vector3 = p.along
	var at := place(p.of) * Transform3D(Basis.looking_at(way.normalized(), Vector3.UP if absf(way.y) < 0.9 else Vector3.BACK), p.at)
	return Transform3D(at.basis, at.origin * Kitchen.K)


static func supplies() -> Array:
	return PARTS.keys().map(func(part: String) -> Array: return [part, mount(part).origin])


## A new item in the world. If it is one of the parts, in its place, it stays there.
func hold(item: Item) -> void:
	if PARTS.has(item.kind) and item.position.distance_to(mount(item.kind).origin) < NEAR:
		item.freeze = true
		item.transform = mount(item.kind)
		_on[item.kind] = item


func whole(part: String) -> bool:
	return is_instance_valid(_on.get(part)) and not _on[part].is_queued_for_deletion()


func tick(dt: float, player: Player, friend: Friend, sfx: Sfx) -> void:
	for part: String in _on.keys():
		if not whole(part):
			_on.erase(part)
		elif _on[part].holder != null:
			_on.erase(part)
			var at := mount(part).origin
			sfx.play("crack", at, 0.0, 1.3)
			player.sound("broken figure", at, 0.35)
			for h in player.hands:
				h.buzz(0.7, 0.12)
			player.hinted.emit(SAID[part])
			gap = Vector3(-50.0 * Kitchen.K, at.y, at.z)  # she sees it from the room, not from inside the shelf
	_next_look -= dt
	if gap != Vector3.INF and _next_look <= 0.0:
		_next_look = 0.5
		if friend.state == Friend.State.ROUTINE and friend.enabled and _sees(friend):
			var at := gap
			gap = Vector3.INF
			friend.find("figure", at)


## From anywhere in her bedroom. She looks at them every day.
func _sees(friend: Friend) -> bool:
	var d := friend._flat(gap)
	if not Bedroom.holds(friend.body.ground) or friend._forward().angle_to(d) > 1.0:
		return false
	var ray := PhysicsRayQueryParameters3D.create(friend.body.eye(), gap, Layers.WORLD)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## The wand as an item: a crooked stick with a glass star. It points along -Z.
static func wand() -> MeshInstance3D:
	var root := MeshInstance3D.new()
	var wood := Toon.room(Toon.Kind.WOOD, Color("6b4a8c"), Color("4a2f66"))
	var gold := Toon.room(Toon.Kind.METAL, Color("e8b45a"))
	var line: Array[Vector3] = [Vector3(0, 0, 0.78), Vector3(0.03, 0.02, 0.4), Vector3(-0.02, 0.0, 0.05), Vector3(0.025, -0.02, -0.3), Vector3(0, 0, -0.6)]
	for i in line.size() - 1:
		var bit := Toon.cylinder(0.034 - 0.003 * i, line[i].distance_to(line[i + 1]) + 0.02, wood, 0.032 - 0.003 * i)
		bit.basis = Basis(Quaternion(Vector3.UP, (line[i + 1] - line[i]).normalized()))
		bit.position = (line[i] + line[i + 1]) / 2.0
		root.add_child(bit)
	for z: float in [0.76, 0.2, -0.58]:
		var ring := Toon.cylinder(0.05, 0.05, gold)
		ring.rotation.x = PI / 2.0
		ring.position.z = z
		root.add_child(ring)
	for i in 4:
		var ray := Toon.cylinder(0.05, 0.2, Toon.room(Toon.Kind.METAL, Color("9fe8ff")), 0.0)
		ray.rotation = Vector3(-PI / 2.0, 0, 0) if i == 0 else Vector3(0, 0, TAU * i / 3.0)
		ray.position = Vector3(0, 0, -0.76) if i == 0 else Vector3(-sin(TAU * i / 3.0), cos(TAU * i / 3.0), 0) * 0.08 + Vector3(0, 0, -0.68)
		root.add_child(ray)
	return root
