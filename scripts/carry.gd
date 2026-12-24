class_name Carry
extends Node3D
## What you can take along without holding it: two slots on the thread belt, and
## a bag on your back once you have made one. Put things in and take them out by hand.

const BELT := 2
const BAG := 4
const REACH := 0.3  # how close to a slot you have to let go
const CRAFT_TIME := 1.2


class Slot extends Node3D:
	var item: Item

	func lose_item() -> void:
		item = null


var slots: Array[Slot] = []  # belt first, then bag
var has_bag := false
var _belt: MeshInstance3D
var _bag: MeshInstance3D
var _craft := 0.0


func _init() -> void:
	top_level = true
	for i in BELT + BAG:
		var s := Slot.new()
		add_child(s)
		slots.append(s)
	_belt = Toon.cylinder(0.17, 0.035, Toon.mat(Color("e0405a"), 0.006))
	add_child(_belt)
	_bag = Toon.ball(0.2, Toon.mat(Color("f4f6ff"), 0.01))
	_bag.scale = Vector3(1.0, 1.2, 0.7)
	_bag.visible = false
	add_child(_bag)


## Follows the hips, or the back when lying down. `waist` is where a visible body
## has its waist, with the girth of the belt as its scale.
func follow(head: Vector3, facing: Vector3, floor_y: float, prone: bool, waist := Transform3D.IDENTITY) -> void:
	var tall := maxf(0.6, head.y - floor_y)
	var hips := Vector3(head.x, floor_y + tall * 0.56, head.z) - facing * 0.1
	var back := Vector3(head.x, head.y - 0.32, head.z) - facing * 0.4
	if prone:
		hips = Vector3(head.x, floor_y + 0.2, head.z) - facing * 0.8
		back = Vector3(head.x, floor_y + 0.4, head.z) - facing * 0.45
	var fitted := waist != Transform3D.IDENTITY and not prone
	if fitted:
		hips = waist.origin
	global_transform = Transform3D(Basis.looking_at(facing), hips)
	_belt.basis = global_basis.inverse() * waist.basis if fitted else Basis.IDENTITY
	for i in BELT:
		slots[i].position = Vector3(-0.29 if i == 0 else 0.29, 0, -0.04)
		if fitted:
			slots[i].position = Vector3(-0.22 if i == 0 else 0.22, -0.13, -0.02)
	var pack := global_transform.affine_inverse() * back
	for i in BAG:
		slots[BELT + i].position = pack + Vector3(-0.09 + 0.18 * (i % 2), -0.08 + 0.16 * (i / 2), 0.0)
	_belt.visible = not prone
	_bag.position = pack


## Puts the item in the nearest free slot. False if there is none, or it is too big.
func stow(item: Item, at: Vector3) -> bool:
	if item.is_heavy():
		return false
	var best: Slot = null
	for i in slots.size():
		var s := slots[i]
		if (i >= BELT and not has_bag) or (i < BELT and not item.is_small()) or _content(s) != null:
			continue
		if s.global_position.distance_to(at) < REACH and (best == null
				or s.global_position.distance_to(at) < best.global_position.distance_to(at)):
			best = s
	if best == null:
		return false
	put(item, best)
	return true


func put(item: Item, slot: Slot) -> void:
	item.grab(slot)
	item.stowed = true
	slot.item = item


## Tissue in one hand and thread in the other, held together, become a bag.
func craft(a: Item, b: Item, together: bool, dt: float) -> bool:
	var ready := together and not has_bag and a != null and b != null \
		and [a.kind, b.kind] in [["tissue", "thread"], ["thread", "tissue"]]
	_craft = _craft + dt if ready else 0.0
	if _craft < CRAFT_TIME:
		return false
	_craft = 0.0
	give_bag()
	return true


func crafting() -> bool:
	return _craft > 0.0


func give_bag() -> void:
	has_bag = true
	_bag.visible = true


## Everything falls to the floor, bag included.
func clear() -> void:
	for s in slots:
		var item := _content(s)
		s.item = null
		if item != null:
			item.release(Vector3.ZERO)
	has_bag = false
	_bag.visible = false


func to_dict() -> Dictionary:
	return {"bag": has_bag, "kinds": slots.map(func(s: Slot) -> String:
		var item := _content(s)
		return item.kind if item != null else "")}


func _content(s: Slot) -> Item:
	return s.item if is_instance_valid(s.item) and not s.item.is_queued_for_deletion() else null
