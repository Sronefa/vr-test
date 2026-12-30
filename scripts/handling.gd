class_name Handling
extends Node3D
## What the small things in your hands do by themselves: sugar melts in water, drops wobble
## and leave a wet spot, cloth soaks up blood, thread runs out, gum pulls strings between
## your hands, and a match you strike burns like a torch.

const MELTS := 25.0  # seconds under water until a sugar cube is gone
const BURNS := 20.0
const STRIKE := 1.6  # metres a second of the head over something hard
const HEAD := Vector3(0, 0, -0.46)  # of a match, in its own space
const LIT := 1.6  # how much easier she sees you with a flame in your hand
const SPOTS := 8  # wet ones, at the same time
const DRIES := 30.0
const SNAPS := 1.5  # metres between your hands
const WET := ["water", "sweat", "saliva"]
const LANDS := 1.2  # metres a second

var flame := 0.0  # seconds it still burns
var _match: Item
var _fire := Node3D.new()
var _glow: MeshInstance3D
var _pool: MeshInstance3D
var _gum: Node3D
var _snapped := false
var _spots: Array[Dictionary] = []
var _next := 0
var _clock := 0.0
var _told := false


func _ready() -> void:
	for part: Array in [[0.075, Color("ff8a2a"), 0.1], [0.045, Color("fff2b0"), 0.06]]:
		var tongue := Toon.ball(part[0], Bedroom._glow(part[1]))
		tongue.scale.y = 2.1
		tongue.position.y = part[2]
		_fire.add_child(tongue)
	add_child(_fire)
	_glow = _light(preload("res://shaders/flame_glow.gdshader"), 0.75, Vector3(0.9, 0.42, 0.13))
	# Warm light on the ground around you.
	_pool = _light(preload("res://shaders/glow_pool.gdshader"), 3.2, Vector3(0.75, 0.38, 0.12))
	_pool.rotation.x = -PI / 2.0
	_gum = _strands()
	add_child(_gum)
	for i in SPOTS:
		var disc := Toon.cylinder(1.0, 0.01, Held.drop(0.1, Color("8fb4c8"), 0.4).material_override)
		disc.visible = false
		add_child(disc)
		_spots.append({node = disc, left = 0.0, size = 0.3})
	_put_out()


func _light(shader: Shader, radius: float, color: Vector3) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * radius * 2.0
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("light", color)
	var node := Toon.mesh(quad, m)
	node.custom_aabb = AABB(Vector3.ONE * -radius, Vector3.ONE * radius * 2.0)
	add_child(node)
	return node


func settle() -> void:
	_put_out()
	_match = null
	_told = false
	for s in _spots:
		s.left = 0.0
		s.node.visible = false


## How much easier she sees you.
func bright() -> float:
	return LIT if flame > 0.0 else 1.0


func tick(dt: float, player: Player, items: Array, kitchen: Kitchen, sfx: Sfx) -> void:
	_clock += dt
	for i: Variant in items:
		if not is_instance_valid(i) or i.is_queued_for_deletion():
			continue
		if i.kind == "sugar":
			_melt(dt, i, player, kitchen, sfx)
		elif i.kind in WET:
			_wobble(dt, i)
	_burn(dt, player, items, kitchen, sfx)
	_aid(player)
	_stretch(player, sfx)
	for s in _spots:
		if s.left > 0.0:
			s.left -= dt
			s.node.visible = s.left > 0.0
			var size: float = s.size * clampf(s.left / DRIES * 2.0, 0.05, 1.0)
			s.node.scale = Vector3(size, 1.0, size * 0.85)


# --- Sugar and drops ------------------------------------------------------

func _melt(dt: float, item: Item, player: Player, kitchen: Kitchen, sfx: Sfx) -> void:
	# In your bag it is as wet as you are.
	var soaked := kitchen.in_water(item.global_position - Vector3(0, 0.2, 0))
	if item.stowed and player.in_water:
		soaked = true
	if not soaked:
		return
	var before := item.left
	item.left -= dt / MELTS
	if before == 1.0 and item.touched:
		player.hinted.emit("The sugar is melting. Hold it above the water!")
	if item.left <= 0.05:
		sfx.play("pop", item.global_position, -14.0, 1.6)
		_lose(item)


func _wobble(dt: float, item: Item) -> void:
	var speed := item.linear_velocity.length() if item.holder == null else 0.0
	if item.holder is Hand:
		speed = (item.holder as Hand).velocity.length()
	var hit := absf(speed - item.shook_by)
	item.shook = minf(1.0, maxf(item.shook - dt * 0.9, hit * 0.35))
	if item.holder == null and item.shook_by > LANDS and speed < item.shook_by * 0.6:
		_leave_wet(item)
	item.shook_by = speed
	if item.shook > 0.01 or not item.at_rest:
		var by := 0.16 * item.shook * sin(_clock * 21.0 + item.look)
		item.at_rest = item.shook <= 0.01
		item.squash(Vector3(1.0 + by, 1.0 - by, 1.0 + by * 0.5))


func _leave_wet(item: Item) -> void:
	var ray := PhysicsRayQueryParameters3D.create(item.global_position, item.global_position - Vector3(0, 0.6, 0), Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < 0.9:
		return
	var s := _spots[_next]
	_next = (_next + 1) % SPOTS
	s.left = DRIES
	s.size = 0.34
	s.node.global_position = hit.position + Vector3(0, 0.008, 0)


# --- First aid ------------------------------------------------------------

## Tissue and bandage turn red where they touch a wound, and the coil gets smaller.
func _aid(player: Player) -> void:
	for h in player.hands:
		if h.item == null or h.item.kind not in ["tissue", "bandage", "thread"]:
			continue
		var done: float = player._aid[h.index]
		if h.item.kind == "thread":
			h.item.squash(Vector3.ONE * lerpf(1.0, 0.35, done))
			continue
		if done <= 0.0:
			continue
		var blot: MeshInstance3D = h.item.get_meta("blot") if h.item.has_meta("blot") else null
		if blot == null:
			blot = Toon.ball(0.13, Toon.mat(Color("b3122e")))
			blot.position = Vector3(0.02, 0.0, -0.05) if h.item.kind == "tissue" else Vector3(0.055 - 0.11 * h.index, 0.0, -0.03)
			h.item.add_child(blot)
			h.item.set_meta("blot", blot)
		var tall := 0.42 if h.item.kind == "tissue" else 0.5
		var most := 0.97 if h.item.kind == "tissue" else 0.58
		var size := maxf(blot.scale.x if blot.scale.x < 0.99 else 0.0, 0.25 + (most - 0.25) * done)
		blot.scale = Vector3(size, tall, size)


# --- Gum ------------------------------------------------------------------

func _stretch(player: Player, sfx: Sfx) -> void:
	var a := player.hands[0].global_position
	var b := player.hands[1].global_position
	var gap := a.distance_to(b)
	var on := player.sticky > 0.0 and player.hands[0].climbing == null and player.hands[1].climbing == null
	if gap < 0.2:
		_snapped = false
	elif gap > SNAPS and on and not _snapped:
		_snapped = true
		sfx.play("pop", (a + b) / 2.0, -10.0, 1.5)
	_gum.visible = on and not _snapped and gap > 0.06
	if not _gum.visible:
		return
	# The farther apart, the thinner and straighter.
	var way := (b - a) / gap
	var level := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	var slack := lerpf(1.0, 0.35, gap / SNAPS)
	_gum.global_transform = Transform3D(Basis(way * gap, level.cross(way) * slack, -level * slack), (a + b) / 2.0)


## Strings of gum a metre long along x: thick lumps at your fingers, thin and sagging between.
func _strands() -> Node3D:
	var root := Node3D.new()
	var gum := Toon.mat(Color("ff8fc0"), 0.003)
	for s: Array in [[0.030, 0.012, 0.0, 0.10], [-0.012, -0.020, 0.012, 0.17], [-0.034, 0.022, -0.02, 0.06], [0.008, 0.0, 0.03, 0.24]]:
		var rings: Array[PackedVector3Array] = []
		for i in 15:
			var t := i / 14.0
			var out := absf(t * 2.0 - 1.0)
			var middle := Vector3(t - 0.5, s[0] * (0.4 + 0.6 * out) - s[3] * (1.0 - out * out), lerpf(s[1], s[2], t))
			var thick := 0.0035 + 0.017 * pow(out, 5.0) + 0.0015 * sin(t * 19.0 + s[3] * 40.0)
			if i == 0 or i == 14:
				thick = 0.0005
			var ring := PackedVector3Array()
			for c in 6:
				var turn := -TAU * c / 6.0
				ring.append(middle + Vector3(0, cos(turn), -sin(turn)) * thick)
			rings.append(ring)
		root.add_child(Toon.loft(rings, gum))
	Toon.fuse(root)
	return root


# --- Fire -----------------------------------------------------------------

func light(item: Item, player: Player, sfx: Sfx) -> void:
	_match = item
	flame = BURNS
	sfx.play("slap", item.global_position, -6.0, 2.2)
	player.sound("match", item.global_position, 0.2)
	player.hinted.emit("A torch. It lights your way, and shows her where you are.")


func _put_out() -> void:
	flame = 0.0
	for part: Node3D in [_fire, _glow, _pool]:
		part.visible = false


func _burn(dt: float, player: Player, items: Array, kitchen: Kitchen, sfx: Sfx) -> void:
	if flame <= 0.0:
		for h in player.hands:
			if h.item != null and h.item.kind == "match" and player._aid[h.index] <= 0.0 and _struck(h, player.flat):
				light(h.item, player, sfx)
				return
		return
	if not is_instance_valid(_match) or _match.is_queued_for_deletion() or _match.stowed:
		_put_out()
		return
	var tip := _match.global_transform * HEAD
	if kitchen.in_water(tip):
		sfx.play("slap", tip, -8.0, 2.6)
		_put_out()
		_lose(_match)
		return
	flame -= dt
	var flicker := 1.0 + 0.12 * sin(_clock * 23.0) + 0.07 * sin(_clock * 41.0)
	for part: Node3D in [_fire, _glow, _pool]:
		part.visible = true
	_fire.global_transform = Transform3D(Basis.from_scale(Vector3(1, flicker, 1) * clampf(flame / 3.0, 0.45, 1.0)), tip)
	_glow.global_position = tip + Vector3(0, 0.1, 0)
	_glow.scale = Vector3.ONE * flicker
	var ray := PhysicsRayQueryParameters3D.create(tip, tip - Vector3(0, 2.5, 0), Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	_pool.visible = not hit.is_empty()
	if not hit.is_empty():
		_pool.global_position = hit.position + Vector3(0, 0.03, 0)
	_match.char(1.0 - flame / BURNS)
	# It lights her candle, too.
	var lounge := kitchen.living.lounge
	if lounge.candle <= 0.0 and tip.distance_to((Lounge.CANDLE + Vector3(0, 1.9, 0)) * Kitchen.K) < 0.9:
		lounge.light_candle()
	if flame < 3.0 and not _told:
		_told = true
		player.hinted.emit("It has burned down to your fingers. Drop it!")
	if flame > 0.0:
		return
	if _match.holder is Hand:
		var h := _match.holder as Hand
		h.buzz(1.0, 0.3)
		player.health.damage(BodyHealth.Part.L_ARM + h.index, 10.0, "a match")
		player.hinted.emit("Ow! Your fingers.")
	_told = false
	_lose(_match)
	_put_out()


func _lose(item: Item) -> void:
	item.release(Vector3.ZERO)
	item.queue_free()


## Its head scrapes along something hard.
func _struck(h: Hand, flat: bool) -> bool:
	if flat:
		return Input.is_key_pressed(KEY_F)
	if h.velocity.length() < STRIKE:
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	var tip := SphereShape3D.new()
	tip.radius = 0.12
	q.shape = tip
	q.transform.origin = h.item.global_transform * HEAD
	q.collision_mask = Layers.WORLD
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
