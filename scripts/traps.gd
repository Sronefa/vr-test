class_name Traps
extends Node3D
## Everything in the bedroom that kills without her: the fan, spilled tacks, mouse traps,
## a glue board, a frayed cable, a tower of comics, perfume and hot straighteners.
## Every one of them gives a warning, and most can be cheated. Positions are in layout units.

enum { SET, BITING, SPRUNG }

const FAN := Vector3(-52, 0, 58)
const FAN_HUB := 4.6
const FAN_RADIUS := 4.5
const FAN_YAW := -1.27  # it faces the open floor between the door and the bed
const FAN_REACH := 36.0
const TACKS := Vector3(0.6, 0, 57.8)
const TACK_SPREAD := 3.5
const TACK_COUNT := 26
const MOUSE_TRAPS := [Vector3(-30, 0, 67), Vector3(-20, 0, 85), Vector3(-48, 0, 37.5)]
const PLATE := 0.5  # half the width of the part that springs a mouse trap
const JAWS := Vector2(1.5, 1.3)  # half the area that the bar sweeps
const GLUE := Rect2(-6.3, 81, 3.5, 5)
const CABLE := Vector3(-6.75, 0, 83)
const FRAYED := Vector2(4.0, 5.6)  # from this height to that
const SPARK_EVERY := 5.5
const SPARK_FOR := 1.2
const CRACKLE := 0.9  # seconds of warning before it
const TOWER := Vector3(-50.5, 0, 74.6)
const BOOKS := 8
const BOOK := Vector3(3.8, 1.3, 2.8)
const WOBBLE := 1.4
const FALL := 0.75
const STRAIGHTENER := [Vector3(7.6, 15.3, 44.2), Vector3(7.6, 15.3, 47.6)]
const MIST := Vector3(-1, 0, 45)
const MIST_REACH := 13.0
const MIST_TIME := 16.0

var snaps: Array[Dictionary] = []  # each mouse trap: pos, state, wait, bar, bait
var tacks := PackedVector3Array()
var tower: AnimatableBody3D
var tower_time := -1.0  # seconds since it began to wobble, or -1
var mist := 0.0  # seconds of perfume left in the air
var hot := 0.0  # the straighteners: 1 just after she used them
var cable: StaticBody3D  # the bare stretch of it
var _head: Node3D
var _blades: Node3D
var _clock := 0.0
var _shocked := 0.0
var _cut := 0.0
var _cough := 0.0
var _glued_at := Vector3.INF
var _fell_at := 0.0
var _was_live := false
var _spark: MeshInstance3D
var _plates := Toon.room(Toon.Kind.METAL, Color("6a6f86")).duplicate() as ShaderMaterial
var _cloud := CPUParticles3D.new()
var _bubble_time := 0.0


func _ready() -> void:
	_build_fan()
	_build_tacks()
	for at: Vector3 in MOUSE_TRAPS:
		_build_mouse_trap(at)
	_build_glue()
	_build_cable()
	_build_tower()
	_build_vanity_things()


func settle() -> void:
	for t in snaps:
		t.state = SET
		t.bar.rotation.z = 0.0
	tower_time = -1.0
	tower.rotation.x = 0.0
	tower.collision_layer = Layers.WORLD | Layers.CLIMB
	mist = 0.0
	hot = 0.0
	_cloud.emitting = false
	_glued_at = Vector3.INF


## Puts fresh bait out. `add` makes an item of a kind at a place in the world.
func bait(add: Callable) -> void:
	for t in snaps:
		if t.state == SET:
			t.bait = add.call("cheese", t.pos * Kitchen.K + Vector3(0, 0.35, 0))
	if tower_time < 0.0:
		add.call("biscuit", (TOWER + Vector3(0, BOOK.y * BOOKS, 0)) * Kitchen.K + Vector3(0, 0.3, 0))


## What still changes while you are elsewhere in the house.
func idle(dt: float) -> void:
	_clock += dt
	mist = maxf(0.0, mist - dt)
	hot = maxf(0.0, hot - dt / 120.0)
	_cloud.emitting = mist > 5.0


func tick(dt: float, player: Player, friend: Friend, items: Array, sfx: Sfx) -> void:
	idle(dt)
	_cut -= dt
	_shocked -= dt
	_bubble_time -= dt
	var p := player.global_position / Kitchen.K
	_run_fan(dt, p, player, sfx)
	_prick(player, sfx)
	for t in snaps:
		_watch_trap(t, dt, p, player, items, sfx)
	_hold_in_glue(player, p)
	_spark_up(player, sfx)
	_lean(dt, p, player, friend, sfx)
	_breathe_mist(dt, player, friend)
	_plates.set_shader_parameter("color", Color("6a6f86").lerp(Color("ff6a3a"), hot))
	_fell_at = player.velocity.y


# --- The fan --------------------------------------------------------------

func fan_yaw() -> float:
	return FAN_YAW + 0.5 * sin(_clock * 0.45)


## Out of the front it throws you across the room, at the back it draws you in.
func wind(at: Vector3) -> Vector3:
	var p := at / Kitchen.K
	if p.y > 9.0 or (get_parent() as Bedroom).get_parent() is Kitchen and (get_parent().get_parent() as Kitchen).is_covered(at):
		return Vector3.ZERO
	var out := Vector3.FORWARD.rotated(Vector3.UP, fan_yaw())
	var d := (p - FAN) * Vector3(1, 0, 1)
	var ahead := d.dot(out)
	var aside := (d - out * ahead).length()
	if ahead > 0.0 and ahead < FAN_REACH and aside < FAN_RADIUS + ahead * 0.2:
		return out * 7.5 * (1.0 - ahead / FAN_REACH)
	if ahead <= 0.0 and d.length() < 9.0:
		return -d.normalized() * 6.0 * pow(1.0 - d.length() / 9.0, 1.5)
	return Vector3.ZERO


## Someone standing here is in the blades. Lying flat you fit below them.
func in_blades(p: Vector3, tall: float) -> bool:
	var out := Vector3.FORWARD.rotated(Vector3.UP, fan_yaw())
	var d := (p - FAN) * Vector3(1, 0, 1)
	var ahead := d.dot(out)
	var low := FAN_HUB - p.y - tall
	var half := sqrt(maxf(0.0, FAN_RADIUS * FAN_RADIUS - low * low)) if low > 0.0 else FAN_RADIUS
	return absf(ahead) < 0.45 and (d - out * ahead).length() < half and p.y < FAN_HUB + FAN_RADIUS


func _run_fan(dt: float, p: Vector3, player: Player, sfx: Sfx) -> void:
	_head.rotation.y = fan_yaw()
	_blades.rotate_z(dt * 21.0)
	var gap := (p - FAN).length()
	sfx.set_loop(sfx.fan, gap < 40.0, -6.0)
	sfx.fan.global_position = _head.global_position
	if in_blades(p, 0.12 if player.prone else 0.56):
		sfx.play("crack", player.head(), 6.0, 0.7)
		player.health.damage(BodyHealth.Part.THORAX, 999.0, "the fan")


func _build_fan() -> void:
	var k := Kitchen.K
	var white := Toon.room(Toon.Kind.PAINT, Color("f4f7fb"))
	var steel := Toon.room(Toon.Kind.METAL, Kitchen.STEEL)
	var stand := Node3D.new()
	stand.position = FAN * k
	stand.scale = Vector3.ONE * k
	add_child(stand)
	for side: float in [-1.0, 1.0]:
		_put(stand, Toon.bevel(Vector3(0.7, 0.4, 5.0), white), Vector3(side * 5.2, 0.2, 0))
		_put(stand, Toon.bevel(Vector3(0.4, 9.4, 0.6), white), Vector3(side * 5.2, 4.9, 0))
	_put(stand, Toon.bevel(Vector3(10.6, 0.3, 0.4), white), Vector3(0, 9.6, 0))
	_head = Node3D.new()
	_head.position.y = FAN_HUB
	stand.add_child(_head)
	for z: float in [-0.8, 0.8]:
		for r: float in [4.7, 3.2, 1.8]:
			var ring := TorusMesh.new()
			ring.inner_radius = r - 0.07
			ring.outer_radius = r + 0.07
			ring.rings = 28
			ring.ring_segments = 5
			var m := Toon.mesh(ring, steel)
			m.rotation.x = PI / 2.0
			_put(_head, m, Vector3(0, 0, z))
		for i in 10:
			# The wires at the bottom have been kicked out: that is the way in.
			if i in [7, 8]:
				continue
			var a := i * TAU / 10.0
			var wire := Toon.cylinder(0.05, 4.6, steel)
			wire.rotation.z = a - PI / 2.0
			_put(_head, wire, Vector3(cos(a) * 2.4, sin(a) * 2.4, z))
	_put(_head, Toon.ball(0.9, white), Vector3(0, 0, 0.9))
	_blades = Node3D.new()
	_head.add_child(_blades)
	var blue := Toon.room(Toon.Kind.METAL, Color("7fb4ff"))
	for i in 4:
		var arm := Node3D.new()
		arm.rotation.z = i * TAU / 4.0
		_blades.add_child(arm)
		var blade := Toon.bevel(Vector3(3.8, 1.9, 0.12), blue, 0.05)
		blade.rotation.x = 0.45
		_put(arm, blade, Vector3(2.2, 0, 0))
	Toon.fuse(_blades)
	Toon.fuse(_head, [_blades])
	Toon.fuse(stand, [_head])
	for side: float in [-1.0, 1.0]:
		_solid(Vector3(0.8, 6, 5), FAN + Vector3(side * 5.2, 3, 0), Layers.WORLD)


# --- Tacks ----------------------------------------------------------------

## Walk slowly between them. Running, being blown or falling onto one goes through the foot.
func _prick(player: Player, sfx: Sfx) -> void:
	var p := player.global_position
	if _cut > 0.0 or p.y > 1.0 or (p - TACKS * Kitchen.K).length() > (TACK_SPREAD + 1.0) * Kitchen.K:
		return
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	var fell := _fell_at < -5.0 and player.is_on_floor()
	if speed < (0.5 if player.prone else 1.3) and not fell:
		return
	for t in tacks:
		if Vector2(t.x - p.x, t.z - p.z).length() > 0.16 * Kitchen.K:
			continue
		_cut = 1.6
		sfx.play("crack", p, -4.0, 1.7)
		player.noise.emit(p, 0.35)
		var part: int = BodyHealth.LEGS[randi() % 2]
		if player.prone:
			part = BodyHealth.ARMS[randi() % 2]
		if fell:
			player.health.damage(BodyHealth.Part.STOMACH, 45.0, "a drawing pin")
			player.knock_down()
		player.health.damage(part, 22.0, "a drawing pin")
		player.health._set_bleed(part, BodyHealth.Bleed.HEAVY if speed > Player.WALK * 1.3 else BodyHealth.Bleed.LIGHT, false)
		player.hinted.emit("A tack, right through your %s! Slow down." % BodyHealth.PART_NAMES[part])
		return


func _build_tacks() -> void:
	var k := Kitchen.K
	var st := SurfaceTool.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.34
	disc.bottom_radius = 0.38
	disc.height = 0.05
	disc.radial_segments = 12
	disc.rings = 1
	st.append_from(disc, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.025, 0)))
	var spike := CylinderMesh.new()
	spike.top_radius = 0.005
	spike.bottom_radius = 0.05
	spike.height = 0.62
	spike.radial_segments = 6
	spike.rings = 1
	st.append_from(spike, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.34, 0)))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = st.commit()
	many.instance_count = TACK_COUNT
	for i in TACK_COUNT:
		var a := i * 2.399
		var at := TACKS + Vector3(cos(a), 0, sin(a) * 0.62) * TACK_SPREAD * sqrt((i + 0.5) / TACK_COUNT)
		tacks.append(at * k)
		var lean := Basis.from_euler(Vector3(0.12 * sin(i * 3.1), a, 0.12 * cos(i * 1.7)))
		many.set_instance_transform(i, Transform3D(lean.scaled(Vector3.ONE * k), at * k))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = Toon.room(Toon.Kind.METAL, Color("f0c25a"))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


# --- Mouse traps ----------------------------------------------------------

## The plate gives under your weight, or a moment after the cheese has gone.
## Throw something at it from a distance and the cheese is free.
func _watch_trap(t: Dictionary, dt: float, p: Vector3, player: Player, items: Array, sfx: Sfx) -> void:
	if t.state == SPRUNG:
		return
	var at: Vector3 = t.pos
	var d := (p - at).abs()
	if t.state == SET:
		var stolen: bool = t.bait != null and is_instance_valid(t.bait) and t.bait.holder != null
		var trodden := d.x < PLATE and d.z < PLATE and d.y < 0.4
		var thrown := false
		for i: Variant in items:
			if not is_instance_valid(i) or i == t.bait or i.holder != null or i.linear_velocity.length() < 0.8:
				continue
			var off: Vector3 = (i.global_position / Kitchen.K - at).abs()
			thrown = thrown or off.x < PLATE and off.z < PLATE and off.y < 0.5
		if not (stolen or trodden or thrown):
			return
		t.state = BITING
		t.wait = 0.45 if stolen else (0.12 if trodden else 0.0)
		sfx.play("pop", at * Kitchen.K, 0.0, 2.2)
	t.wait -= dt
	if t.wait > 0.0:
		return
	t.state = SPRUNG
	t.bar.rotation.z = -PI + 0.05
	sfx.play("crack", at * Kitchen.K, 8.0, 0.6)
	player.noise.emit(at * Kitchen.K, 0.9)
	if d.x > JAWS.x or d.z > JAWS.y or d.y > 0.5:
		if d.length() < 5.0:
			player.hinted.emit("SNAP! That was meant for you.")
		return
	for h in player.hands:
		h.buzz(1.0, 0.6)
	if player.prone:
		player.health.damage(BodyHealth.Part.THORAX, 999.0, "a mouse trap", true)
		return
	for leg: int in BodyHealth.LEGS:
		player.health.damage(leg, 90.0, "a mouse trap")
	player.health.damage(BodyHealth.Part.STOMACH, 25.0, "a mouse trap")
	if not player.health.dead:
		player.knock_down()


func _build_mouse_trap(at: Vector3) -> void:
	var k := Kitchen.K
	var root := Node3D.new()
	root.position = at * k
	root.scale = Vector3.ONE * k
	add_child(root)
	var steel := Toon.room(Toon.Kind.METAL, Kitchen.STEEL)
	_put(root, Toon.bevel(Vector3(5.2, 0.05, 2.9), Toon.room(Toon.Kind.WOOD, Color("e2bd8a"), Color("b98a55")), 0.01), Vector3(1.2, 0.02, 0))
	_put(root, Toon.bevel(Vector3(1.0, 0.04, 1.0), Toon.room(Toon.Kind.METAL, Color("e8b45a")), 0.01), Vector3(0, 0.06, 0))
	var coil := Toon.cylinder(0.16, 2.6, steel)
	coil.rotation.x = PI / 2.0
	_put(root, coil, Vector3(1.5, 0.2, 0))
	# Cocked, the bar lies back over the far end.
	var bar := Node3D.new()
	bar.position = Vector3(1.5, 0.16, 0)
	root.add_child(bar)
	for side: float in [-1.0, 1.0]:
		_put(bar, Toon.bevel(Vector3(2.0, 0.12, 0.12), steel, 0.03), Vector3(1.0, 0, side * 1.2))
	_put(bar, Toon.bevel(Vector3(0.14, 0.14, 2.5), steel, 0.03), Vector3(2.0, 0, 0))
	Toon.fuse(bar)
	Toon.fuse(root, [bar])
	snaps.append({pos = at, state = SET, wait = 0.0, bar = bar, bait = null})


# --- The glue board -------------------------------------------------------

func on_glue(at: Vector3) -> bool:
	return at.y < 0.6 and GLUE.has_point(Vector2(at.x, at.z) / Kitchen.K)


## It lets go of you after some work, for exactly one step.
func _hold_in_glue(player: Player, p: Vector3) -> void:
	if not on_glue(player.global_position) or player.riding or player.glued:
		_glued_at = Vector3.INF
		return
	if _glued_at != Vector3.INF and _glued_at.distance_to(p * Kitchen.K) < 1.6:
		return
	_glued_at = player.global_position
	player.stuck = 1.0
	player.hinted.emit("Glue! Yank your arms to tear loose. She can hear that.")


func _build_glue() -> void:
	var k := Kitchen.K
	var mid := GLUE.get_center()
	var root := Node3D.new()
	root.position = Vector3(mid.x, 0, mid.y) * k
	root.scale = Vector3.ONE * k
	add_child(root)
	_put(root, Toon.bevel(Vector3(GLUE.size.x + 0.5, 0.03, GLUE.size.y + 0.5), Toon.room(Toon.Kind.PAPER, Color("4f9e6a"), Color("f4f0e6"), 1.2), 0.01), Vector3(0, 0.015, 0))
	_put(root, Toon.bevel(Vector3(GLUE.size.x, 0.02, GLUE.size.y), Toon.room(Toon.Kind.METAL, Color("e9d48a")), 0.01), Vector3(0, 0.035, 0))
	# The last ones who came this way.
	var dark := Toon.mat(Color("2b2430"))
	for i in 3:
		var fly := Toon.ball(0.22, dark)
		fly.scale = Vector3(1.0, 0.6, 1.7)
		fly.rotation.y = i * 1.9
		_put(root, fly, Vector3(-1.0 + 1.0 * i, 0.12, -1.6 + 1.5 * (i % 2)))
		for side: float in [-1.0, 1.0]:
			var wing := Toon.bevel(Vector3(0.18, 0.01, 0.5), Toon.mat(Color("cfd8e6")), 0.002)
			wing.rotation.y = i * 1.9 + side * 0.6
			_put(root, wing, Vector3(-1.0 + 1.0 * i, 0.25, -1.6 + 1.5 * (i % 2)))
	Toon.fuse(root)


# --- The cable ------------------------------------------------------------

func live() -> bool:
	return fmod(_clock, SPARK_EVERY) > SPARK_EVERY - SPARK_FOR


## The quick way up to the nightstand. Wait below the bare wire until it has sparked.
func _spark_up(player: Player, sfx: Sfx) -> void:
	var into := fmod(_clock, SPARK_EVERY)
	var crackling := into > SPARK_EVERY - SPARK_FOR - CRACKLE
	var on := live()
	_spark.visible = on and randf() < 0.7 or crackling and randf() < 0.15
	if _spark.visible:
		_spark.rotation = Vector3(randf(), randf(), randf()) * TAU
		_spark.scale = Vector3.ONE * randf_range(0.6, 1.5)
	if crackling and not _was_live:
		sfx.play("zap", cable.global_position, -8.0, 1.4)
	_was_live = crackling
	if not on or _shocked > 0.0:
		return
	for h in player.hands:
		var y := h.global_position.y / Kitchen.K
		var near := Vector2(h.global_position.x, h.global_position.z).distance_to(Vector2(CABLE.x, CABLE.z) * Kitchen.K) < 0.6
		if h.climbing != cable and not (near and y > FRAYED.x and y < FRAYED.y):
			continue
		_shocked = 2.0
		sfx.play("zap", h.global_position, 4.0, 0.8)
		player.health.damage(BodyHealth.Part.L_ARM + h.index, 20.0, "a frayed cable")
		player.health.damage(BodyHealth.Part.THORAX, 22.0, "a frayed cable")
		player.noise.emit(player.global_position, 0.3)
		for other in player.hands:
			other.let_go()
			other.buzz(1.0, 0.5)
		player.hinted.emit("The bare wire! Wait until it has sparked.")
		return


func _build_cable() -> void:
	var k := Kitchen.K
	var rubber := Toon.room(Toon.Kind.PAINT, Color("f7f3ff"))
	var copper := Toon.room(Toon.Kind.METAL, Color("e88a4a"))
	for part: Array in [[0.15, FRAYED.x, 0.16, rubber], [FRAYED.x, FRAYED.y, 0.09, copper], [FRAYED.y, Bed.STAND_TOP + 0.1, 0.16, rubber]]:
		var tall: float = part[1] - part[0]
		var body := _solid(Vector3(0.36, tall, 0.36), CABLE + Vector3(0, part[0] + tall / 2.0, 0), Layers.CLIMB)
		var m := Toon.cylinder(part[2] * k, tall * k, part[3])
		body.add_child(m)
		if part[3] == copper:
			cable = body
		elif part[0] > 1.0:
			body.set_meta("mantle", Bed.STAND_TOP * k)
			body.set_meta("inward", Vector3(-1.5, 0, 0))
	# Along the floor to the socket, and over the top to her phone.
	_put(self, Toon.bevel(Vector3(0.3, 0.3, 8.6) * k, rubber), Vector3(-6.75, 0.15, 87.3) * k)
	_put(self, Toon.bevel(Vector3(0.3, 3.2, 0.3) * k, rubber), Vector3(-6.75, 1.6, 91.4) * k)
	_put(self, Toon.bevel(Vector3(3, 3, 0.4) * k, rubber), Vector3(-6.75, 4.2, 91.8) * k)
	_put(self, Toon.bevel(Vector3(3.2, 0.3, 0.3) * k, rubber), Vector3(-8.3, 10.15, 83) * k)
	var flash := StandardMaterial3D.new()
	flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.albedo_color = Color("d8f4ff")
	_spark = Toon.bevel(Vector3(1.5, 0.1, 0.1) * k, flash, 0.01)
	var cross := Toon.bevel(Vector3(0.1, 1.2, 0.1) * k, flash, 0.01)
	cross.rotation.z = 0.5
	_spark.add_child(cross)
	_spark.visible = false
	_put(self, _spark, (CABLE + Vector3(0, (FRAYED.x + FRAYED.y) / 2.0, 0)) * k)


# --- The tower of comics --------------------------------------------------

func topple() -> void:
	if tower_time < 0.0:
		tower_time = 0.0


## Where it comes down.
func in_its_path(p: Vector3) -> bool:
	var foot := TOWER.z - BOOK.z / 2.0
	return absf(p.x - TOWER.x) < BOOK.x / 2.0 + 0.3 and p.z < foot and p.z > foot - BOOK.y * BOOKS - 0.3 and p.y < 3.0


func _lean(dt: float, p: Vector3, player: Player, friend: Friend, sfx: Sfx) -> void:
	if tower_time > WOBBLE + FALL:
		return
	if tower_time < 0.0:
		var climbing := player.hands.any(func(h: Hand) -> bool: return h.climbing == tower) and p.y > 4.5
		var heavy := friend.state == Friend.State.BED and friend.kitchen.bedroom.bed.phase == Bed.Phase.DOWN
		if climbing or heavy and in_its_path(p + Vector3(0, 0, -1)):
			topple()
			sfx.play("thud", tower.global_position, -6.0, 1.8)
			player.hinted.emit("The books are swaying!")
		return
	tower_time += dt
	if tower_time < WOBBLE:
		tower.rotation.x = -0.05 * sin(tower_time * 9.0) * tower_time / WOBBLE
		return
	if tower.collision_layer != 0:
		tower.collision_layer = 0
		for h in player.hands:
			if h.climbing == tower:
				h.let_go()
	var t := minf(1.0, (tower_time - WOBBLE) / FALL)
	tower.rotation.x = -PI / 2.0 * t * t
	if t < 1.0:
		return
	tower.collision_layer = Layers.WORLD
	sfx.play("thud", player.global_position, 8.0, 0.8)
	player.noise.emit(TOWER * Kitchen.K, 1.0)
	if in_its_path(p) and not (friend.kitchen.is_covered(player.global_position)):
		player.health.damage(BodyHealth.Part.THORAX, 999.0, "eight volumes of a love story", true)


func _build_tower() -> void:
	var k := Kitchen.K
	tower = AnimatableBody3D.new()
	tower.sync_to_physics = false
	tower.collision_layer = Layers.WORLD | Layers.CLIMB
	tower.collision_mask = 0
	# It turns over its near edge.
	tower.position = (TOWER - Vector3(0, 0, BOOK.z / 2.0)) * k
	add_child(tower)
	var colors := [Color("ff8fab"), Color("8fb7ff"), Color("ffd36a"), Color("9fe0b0"), Color("c9a8ea"), Color("ff9a6b"), Color("7cc6b8"), Color("f06f8f")]
	var pages := Toon.room(Toon.Kind.PAPER, Color("fff6e2"))
	for i in BOOKS:
		var at := Vector3(0.22 * sin(i * 2.1), BOOK.y * (i + 0.5), BOOK.z / 2.0 + 0.16 * cos(i * 1.7)) * k
		var cover := Toon.room(Toon.Kind.PAINT, colors[i])
		_put(tower, Toon.bevel((BOOK - Vector3(0.15, 0.24, 0.15)) * k, pages, 0.02 * k), at)
		for side: float in [-1.0, 1.0]:
			_put(tower, Toon.bevel(Vector3(BOOK.x, 0.11, BOOK.z) * k, cover, 0.02 * k), at + Vector3(0, side * (BOOK.y / 2.0 - 0.06), 0) * k)
		_put(tower, Toon.bevel(Vector3(BOOK.x, BOOK.y - 0.1, 0.1) * k, cover, 0.02 * k), at - Vector3(0, 0, BOOK.z / 2.0 - 0.06) * k)
	Toon.fuse(tower)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(BOOK.x, BOOK.y * BOOKS, BOOK.z) * k
	shape.shape = box
	shape.position = Vector3(0, BOOK.y * BOOKS / 2.0, BOOK.z / 2.0) * k
	tower.add_child(shape)
	tower.set_meta("mantle", BOOK.y * BOOKS * k)
	tower.set_meta("inward", Vector3(0, 0, 1.4))


# --- What she uses at the mirror ------------------------------------------

func spray() -> void:
	mist = MIST_TIME
	hot = 1.0
	_cloud.emitting = true


## 0 to 1 on the plates of the straighteners.
func heat_at(at: Vector3) -> float:
	if hot <= 0.1:
		return 0.0
	var p := at / Kitchen.K
	return hot if p.distance_to(Geometry3D.get_closest_point_to_segment(p, STRAIGHTENER[0], STRAIGHTENER[1])) < 0.9 else 0.0


## It sinks to the floor, where you are. Cover your mouth, or get out of it.
func _breathe_mist(dt: float, player: Player, friend: Friend) -> void:
	var gap := (player.global_position / Kitchen.K - MIST).length()
	var thick := clampf(mist / 6.0, 0.0, 1.0) * clampf(1.6 - 1.6 * gap / MIST_REACH, 0.0, 1.0)
	player.fx.set_layer("mist", thick * 0.45, Color(0.75, 0.45, 0.7))
	if thick <= 0.0 or player.mouth_covered or friend.kitchen.is_covered(player.global_position):
		return
	player.health.use_stamina(14.0 * thick * dt)
	player.health.damage(BodyHealth.Part.THORAX, 1.6 * thick * dt, "perfume")
	_cough -= dt
	if _cough <= 0.0:
		_cough = 2.2
		player.noise.emit(player.global_position, 0.45 * thick)
		player.sfx.play("slap", player.head(), -6.0, 1.9)
		if _bubble_time <= 0.0:
			_bubble_time = 12.0
			player.hinted.emit("Perfume! It burns. Cover your mouth and get out.")


func _build_vanity_things() -> void:
	var k := Kitchen.K
	var shell := Toon.room(Toon.Kind.PAINT, Color("3a3148"))
	for side: float in [0.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(7.6, 15.2 + 0.35 * side, 52.0) * k
		arm.rotation.x = 0.07 * side
		add_child(arm)
		_put(arm, Toon.bevel(Vector3(0.9, 0.35, 4.2) * k, shell, 0.06 * k), Vector3(0, 0, -2.1) * k)
		_put(arm, Toon.bevel(Vector3(0.8, 0.3, 4.0) * k, _plates, 0.04 * k), Vector3(0, 0, -6.1) * k)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.6 * k
	var haze := StandardMaterial3D.new()
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	haze.albedo_color = Color(1.0, 0.75, 0.92, 0.12)
	var blob := GradientTexture2D.new()
	blob.width = 32
	blob.height = 32
	blob.fill = GradientTexture2D.FILL_RADIAL
	blob.fill_from = Vector2(0.5, 0.5)
	blob.fill_to = Vector2(1.0, 0.5)
	blob.gradient = Gradient.new()
	blob.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	haze.albedo_texture = blob
	quad.material = haze
	_cloud.mesh = quad
	_cloud.emitting = false
	_cloud.amount = 26
	_cloud.lifetime = 5.0
	_cloud.position = (MIST + Vector3(0, 14, 0)) * k
	_cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_cloud.emission_sphere_radius = 3.0 * k
	_cloud.direction = Vector3.DOWN
	_cloud.spread = 50.0
	_cloud.gravity = Vector3(0, -0.5 * k, 0)
	_cloud.initial_velocity_min = 0.8 * k
	_cloud.initial_velocity_max = 2.2 * k
	_cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cloud)


func _put(parent: Node3D, m: MeshInstance3D, at: Vector3) -> void:
	m.position = at
	parent.add_child(m)


## Something to bump into or hold, without a look of its own.
func _solid(size: Vector3, at: Vector3, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size * Kitchen.K
	shape.shape = box
	body.add_child(shape)
	body.position = at * Kitchen.K
	add_child(body)
	return body
