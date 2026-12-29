class_name Accidents
extends Node3D
## What happens between the two of you without either meaning it: holding on to her
## clothes, being glued to her sole, and the weather that comes out of her face.

const RIDE_COST := 4.0  # stamina each time her foot swings
const SHAKE := 0.05  # chance per step that she feels you and kicks
const SWEAT := 0.1  # chance that a clean, bare foot sticks to you
const SNEEZE_REACH := 42.0  # layout units
const SNOT_SIZE := 1.8  # next to the snot she saves for you in her hand
const SNOT_STAYS := 100.0  # seconds
const SNOT_FLIES := 1.3  # seconds until it is down

var friend: Friend
var player: Player
var kitchen: Kitchen
var sfx: Sfx
var rng := RandomNumberGenerator.new()
var riding := -1  # which foot
var glued := -1
var stink := 0.0  # of a burp, 0 to 1
var _cuffs: Array[AnimatableBody3D] = []
var _was: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _swinging := false
var _steps := 0
var _limit := 0
var _next := 0.0
var _warning := -1.0
var _blast := 0.0
var _meal := false
var _snot: Sneeze


func setup(f: Friend, p: Player, k: Kitchen, s: Sfx) -> void:
	friend = f
	player = p
	kitchen = k
	sfx = s
	f.accidents = self
	rng.randomize()
	for i in 2:
		var cuff := AnimatableBody3D.new()
		cuff.collision_layer = Layers.CLIMB
		cuff.collision_mask = 0
		cuff.sync_to_physics = false
		cuff.set_meta("ride", i)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.1, 1.6, 0.8) * Kitchen.K
		shape.shape = box
		shape.position = Vector3(0, 0.9, 1.95) * Kitchen.K
		cuff.add_child(shape)
		# The seam has come undone: loose threads hang from the hem to the floor.
		for n in 3:
			var from := Vector3(-0.3 + 0.3 * n, 1.3, 1.66) * Kitchen.K
			var to := Vector3(-0.35 + 0.3 * n + 0.1 * (n % 2), 0.12 + 0.12 * n, 2.0) * Kitchen.K
			var strand := Toon.cylinder(0.035, from.distance_to(to), Toon.mat(Color("e9e2d0"), 0.008))
			strand.transform = Transform3D(Basis(Quaternion(Vector3.UP, (from - to).normalized())), (from + to) / 2.0)
			cuff.add_child(strand)
		add_child(cuff)
		_cuffs.append(cuff)


func reset() -> void:
	riding = -1
	glued = -1
	stink = 0.0
	_warning = -1.0
	_blast = 0.0
	_meal = false
	if is_instance_valid(_snot):
		_snot.queue_free()
	_snot = null
	_next = rng.randf_range(100.0, 260.0)
	player.riding = false
	player.glued = false


## Off her foot and off her clothes, before she or you are put somewhere else.
func release() -> void:
	if glued >= 0:
		_tear_off()
		player.fx.set_layer("step", 0.0)
	if riding >= 0:
		_let_go(Vector3.ZERO)


func tick(dt: float) -> void:
	for i in 2:
		_was[i] = _cuffs[i].global_transform
		_cuffs[i].visible = not friend.away and not friend.in_bed()
		_cuffs[i].collision_layer = Layers.CLIMB if _cuffs[i].visible else 0
		_cuffs[i].global_transform = Transform3D(Basis(Vector3.UP, friend.body.foot_yaw[i]), friend.body.feet[i])
	_ride(dt)
	_stay_glued()
	_weather(dt)


# --- Holding on -----------------------------------------------------------

func _ride(dt: float) -> void:
	var foot := -1
	for h in player.hands:
		if h.climbing != null and h.climbing.has_meta("ride"):
			foot = h.climbing.get_meta("ride")
	if foot < 0:
		if riding >= 0:
			_let_go(Vector3.ZERO)
		return
	if riding < 0:
		player.collision_mask = Layers.WORLD
		player.riding = true
		player.hinted.emit("Hold on tight!")
	riding = foot
	if friend.away or friend.in_bed():
		_let_go(Vector3.ZERO)
		return
	# Carried along: the body and both grips move with the cloth.
	var moved := _cuffs[foot].global_transform * _was[foot].affine_inverse()
	var before := player.global_position
	player.global_position = moved * before
	for h in player.hands:
		if h.climbing != null:
			h.anchor = moved * h.anchor
	var up := friend.body.feet[foot].y > 0.3
	if up and not _swinging:
		player.health.use_stamina(RIDE_COST * (1.0 if player.hands[0].climbing != null and player.hands[1].climbing != null else 2.0))
		for h in player.hands:
			h.buzz(0.6, 0.2)
		if friend.enabled and rng.randf() < SHAKE:
			friend.say("Something's crawling on my ankle!" if not friend.knows else "Oh? A little passenger?")
			_let_go((player.global_position - before) / dt)
			player.velocity.y = 4.0
			if friend.hostile:
				friend.suspicion.hear(0.6, player.global_position)
	_swinging = up


func _let_go(speed: Vector3) -> void:
	riding = -1
	player.riding = false
	for h in player.hands:
		h.let_go()
	player.collision_mask = Layers.WORLD | Layers.FOOT
	player.velocity = speed.limit_length(6.0)


# --- Under her sole -------------------------------------------------------

## Her foot comes down. True if that is all that happens to the player.
func foot_down(foot: int) -> bool:
	if riding >= 0:
		return true
	if glued < 0:
		return false
	if glued != foot:
		return true
	_steps += 1
	player.fx.set_layer("step", 0.0)
	sfx.play("slap", player.global_position, 0.0, 0.7)
	for h in player.hands:
		h.buzz(0.9, 0.2)
	var parts := [BodyHealth.Part.THORAX, BodyHealth.Part.STOMACH, BodyHealth.Part.L_ARM, BodyHealth.Part.R_ARM, BodyHealth.Part.L_LEG, BodyHealth.Part.R_LEG]
	player.health.damage(parts[rng.randi() % parts.size()], rng.randf_range(5.0, 11.0), "life under her sole")
	if _steps >= _limit and not player.health.dead:
		_tear_off()
		friend.say("Ew, what's stuck to my foot?" if not friend.knows else "There you are. Stuck on me already?", 4.0)
		if friend.hostile:
			friend.suspicion.see(1.0, player.global_position, 5.0)
	return true


## After a step that didn't kill: gum, or a sweaty bare foot, takes the player along.
func sticks(foot: int, stomp: bool) -> bool:
	if stomp or player.health.dead:
		return false
	if not player.in_gum and rng.randf() > SWEAT + 0.2 * friend.dirt:
		return false
	glue(foot)
	return true


func glue(foot: int) -> void:
	player.free_from_pin()
	player.collision_mask = Layers.WORLD
	if not player.trampled:
		player.lie_back(Footprint.heel_way(friend.body.foot_yaw[foot]))
	player.glued = true
	if friend.underfoot == null:
		friend.underfoot = Underfoot.new(player, friend)
	friend.underfoot.begin(foot, true)
	player.stuck = 1.0
	glued = foot
	_steps = 0
	_limit = rng.randi_range(8, 16)
	player.hinted.emit("You are stuck to her sole! Yank your arms to tear loose.")


func _stay_glued() -> void:
	if glued < 0:
		player.fx.set_layer("step", 0.0)
		return
	if player.stuck <= 0.0 or friend.away or player.health.dead:
		_tear_off()
		return
	var f := friend.body.feet[glued]
	# Dark edges, so that being carried is easier on the stomach.
	player.fx.set_layer("step", clampf(0.8 - f.y / (4.0 * Kitchen.K), 0.35, 0.8))


func _tear_off() -> void:
	glued = -1
	if friend.underfoot != null:
		friend.underfoot.sticks = false
	player.squashed = INF
	player.glued = false
	player.stuck = 0.0
	player.in_gum = false
	player.collision_mask = Layers.WORLD | Layers.FOOT
	friend.forgive(1.5)


# --- Sneezes and burps ----------------------------------------------------

func _weather(dt: float) -> void:
	stink = move_toward(stink, 0.0, dt * 0.15)
	_blast = maxf(0.0, _blast - dt)
	var eating := friend.state == Friend.State.MEAL
	if _meal and not eating and friend.state == Friend.State.ROUTINE and rng.randf() < 0.6:
		burp()
	_meal = eating
	if _warning >= 0.0:
		_warning -= dt
		if is_instance_valid(_snot):
			# It hangs, and she sniffs it back up just before.
			_snot.hang(3.4 * smoothstep(2.0, 0.5, _warning) * smoothstep(0.0, 0.25, _warning))
		if _warning < 0.0:
			sneeze()
		return
	if not friend.enabled or friend.away:
		return
	_next -= dt
	if _next <= 0.0 and friend.state in [Friend.State.ROUTINE, Friend.State.MEAL, Friend.State.SNACK, Friend.State.VACUUM]:
		_next = rng.randf_range(150.0, 400.0)
		_warning = 2.2
		_get_snot()
		friend.cut_in("Ah... ah...", 2.2)


## A new nose full. What is left of the last one goes on drying where it is.
func _get_snot() -> void:
	_snot = Sneeze.new(get_parent())
	_snot.stays = SNOT_STAYS
	_snot.grow(SNOT_SIZE)
	get_parent().add_child(_snot)


## All over the floor in front of her, and over you if you are there.
func _spray() -> void:
	if not is_instance_valid(_snot) or _snot.flew():
		_get_snot()
	var ahead := friend._forward()
	var off := (player.global_position - friend.body.ground) * Vector3(1, 0, 1)
	var far := clampf(off.length(), 12.0 * Kitchen.K, SNEEZE_REACH * 0.7 * Kitchen.K)
	if off.length() < SNEEZE_REACH * Kitchen.K and off.angle_to(ahead) < 0.6:
		ahead = off.normalized()
	else:
		far = 20.0 * Kitchen.K
	_snot.burst(friend.body.ground + ahead * far, 0.4, SNOT_FLIES)


func sneeze() -> void:
	_spray()
	_blast = 0.8
	friend.cut_in("ACHOO!", 2.0)
	sfx.play("sneeze", friend.body.eye(), 8.0)
	if wind(player.global_position).length() > 4.0 and not player.prone and not player.is_pinned and riding < 0:
		player.knock_down()
		player.health.damage(BodyHealth.Part.STOMACH, 5.0, "a sneeze")


func burp() -> void:
	stink = 1.0
	friend.say("*burp* ...Nobody heard that.")
	if friend.voice.has("burp"):
		friend.voice.utter("burp", 2.0)
	else:
		sfx.play("burp", friend.body.eye(), 4.0)


## Moving air at `pos`, in metres a second.
func wind(pos: Vector3) -> Vector3:
	if friend.away or kitchen.is_covered(pos):
		return Vector3.ZERO
	var d := (pos - friend.body.ground) * Vector3(1, 0, 1) / Kitchen.K
	var out := Vector3.ZERO
	if _blast > 0.0 and d.length() < SNEEZE_REACH and d.angle_to(friend._forward()) < 0.9:
		out += d.normalized() * 11.0 * (1.0 - 0.7 * d.length() / SNEEZE_REACH)
	if stink > 0.6 and d.length() < 24.0:
		out += d.normalized() * 2.0
	return out


## How badly the air smells of her lunch.
func smell(pos: Vector3) -> float:
	var gap := pos.distance_to(friend.body.ground) / Kitchen.K
	return stink * clampf(1.0 - gap / 30.0, 0.0, 1.0) * 0.9 if not friend.away else 0.0
