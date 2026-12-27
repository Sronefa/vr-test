class_name Gallery
extends Node3D
## Your drawings, where you left them. She finds the ones she looks at, and the next
## morning they hang on the fridge, as low as they go, for someone very small to see.

const MOST := 8
const HANG := 3  # on the fridge
const SEES := 16.0  # layout units
const LOOKS := 0.55  # radians from the middle of her view
const SPOTS := [Vector3(30.2, 1.65, -16.97), Vector3(31.0, 1.6, -16.97), Vector3(31.8, 1.68, -16.97)]  # layout units
const KIND := ["Aww, a tiny drawing! Who made this?", "Did I draw this? It's so small.", "Another one! I love these.",
	"Someone tiny is an artist."]
const CRUEL := ["A drawing? So you have time to play.", "Cute. The paper is still warm.", "You draw. I'm keeping this one.",
	"You left me something. How sweet."]

var lying: Array[Drawing] = []
var hung: Array[Drawing] = []
var _wait := 0.0


func add(d: Drawing) -> void:
	d.reparent(self)
	lying.append(d)
	while lying.size() > MOST:
		lying.pop_front().queue_free()


func clear() -> void:
	for d in lying + hung:
		d.queue_free()
	lying.clear()
	hung.clear()


func tick(dt: float, friend: Friend) -> void:
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = 0.5
	if not friend.enabled or friend.away or friend.state != Friend.State.ROUTINE:
		return
	for d in lying:
		if not d.seen and _in_view(friend, d.global_position):
			d.seen = true
			friend.say((CRUEL if friend.hostile else KIND).pick_random(), 4.0)
			if friend.hostile:
				# She knows where you were, not where you are.
				friend.suspicion.hear(0.7, d.global_position)
			return


func _in_view(friend: Friend, at: Vector3) -> bool:
	var eye := friend.body.eye()
	var off := at - eye
	if Vector2(off.x, off.z).length() > SEES * Kitchen.K or Kitchen.room_of(at) != Kitchen.room_of(friend.body.ground):
		return false
	# Looking ahead as she walks, she still notices what is on the floor in front of her.
	var ahead := friend.body.gaze()
	var side := absf(Vector2(ahead.x, ahead.z).angle_to(Vector2(off.x, off.z)))
	if side > LOOKS:
		return false
	var ray := PhysicsRayQueryParameters3D.create(eye, at + Vector3(0, 0.05, 0), Layers.WORLD)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func next_day() -> void:
	for d in lying.filter(func(l: Drawing) -> bool: return l.seen):
		lying.erase(d)
		hung.append(d)
		_magnet(d)
	while hung.size() > HANG:
		hung.pop_front().queue_free()
	_hang()


func _magnet(d: Drawing) -> void:
	var magnet := Toon.ball(0.03, Toon.mat(Color("e0405a"), 0.002))
	magnet.position = Vector3(0, 0.01, -Drawing.SIZE.y * 0.42)
	d.add_child(magnet)


func _hang() -> void:
	for i in hung.size():
		var k := Kitchen.K
		hung[i].global_transform = Transform3D(Basis(Vector3.BACK, [0.06, -0.09, 0.04][i]) * Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3.ONE * 3.0), SPOTS[i] * k)


func to_dict() -> Dictionary:
	return {
		"lying": lying.map(func(d: Drawing) -> Array: return [d.to_png(), d.global_transform, d.seen]),
		"hung": hung.map(func(d: Drawing) -> PackedByteArray: return d.to_png()),
	}


func from_dict(saved: Dictionary) -> void:
	clear()
	for one: Array in saved.get("lying", []):
		var d := Drawing.from_png(one[0])
		if d != null:
			add_child(d)
			d.global_transform = one[1]
			d.seen = one[2]
			lying.append(d)
	for png: PackedByteArray in saved.get("hung", []):
		var d := Drawing.from_png(png)
		if d != null:
			add_child(d)
			_magnet(d)
			hung.append(d)
	_hang()
