class_name Hall
extends Node3D
## The hallway behind the kitchen's wide door, with the front door at its far end. In layout
## units: x from 16 to 39, z from 32 to 92. What stands still is merged with the house.
## Its dangers are the post, her keys, a loaded umbrella, the doormat and the draught.

const LEFT := 16.0
const RIGHT := 39.0
const TOP := 32.0
const BOTTOM := 92.0
const AREA := Rect2(LEFT, TOP, RIGHT - LEFT, BOTTOM - TOP)
const CONSOLE := 15.0  # height of its top
const RACK := 2.2  # clearance under the shoe rack
## Where she stops in here, in Kitchen.SPOTS.
const AT_MIRROR := 11
const AT_SHOES := 12

const FLAP := Vector3(27.5, 17, 91.2)
const MAT := Rect2(21, 83.5, 13, 7.5)
const BRISTLE := 0.42
const POST_WARNING := 1.3  # seconds between the flap and the first thing through it
const POST_FALLS := 0.55
const BOWL := Vector3(19, CONSOLE, 70)
const KEYS_FALL := 0.5
const KEYS_REACH := 2.1
const UMBRELLA := Vector3(34.6, 0, 47)
const BUTTON := Vector3(34.6, 0, 40.4)
const PRESS := 0.55  # half the width of what sets it off
const CLICK := 0.5  # seconds between the click and the bang
const SPREAD := 6.0
const STINK := 0.75  # of the shoe rack

enum { LOADED, CLICKED, OPEN }

const WALLS := Color("bfd6c4")
const PANEL := Color("7fa592")
const CREAM := Color("fff8ea")
const OAK := Color("c98f56")
const OAK_DARK := Color("8d5a30")
const RED := Color("b8414f")

var door := SwingDoor.new(Vector3(18.3, 0.3, 31), -PI / 2.0, 12.4, 39.6, Color("fdf3e4"))
var front := SwingDoor.new(Vector3(33.7, 0.3, 93), PI / 2.0, 12.4, 39.6, RED)
var floor_paint: ShaderMaterial
var post := -1.0  # seconds since the flap opened, or -1
var keys_time := -1.0  # seconds since she let go of them, or -1
var umbrella := LOADED
var bait: Variant = null
var _wait := 0.0
var _scratch := 0.0
var _told := 0.0
var _flap: Node3D
var _letters: Array[Node3D] = []
var _pile: StaticBody3D
var _keys: Node3D
var _canopy: Node3D
var _lamp: StandardMaterial3D
var _glass: StandardMaterial3D


func _ready() -> void:
	add_child(door)
	add_child(front)
	_build_post()
	_build_keys()
	_build_umbrella()
	_build_mat()
	settle()


static func holds(p: Vector3) -> bool:
	return Kitchen.room_of(p) == Kitchen.HALL


static func supplies() -> Array:
	var s := Kitchen.K
	var up := Vector3(0, 0.4, 0)
	return [
		["thread", Vector3(19, RACK + 0.4, 57.4) * s + up],
		["nail", Vector3(17.2, 0, 53) * s + up],
		["match", Vector3(37.8, 0, 74) * s + up],
		["tissue", Vector3(17.6, CONSOLE, 74.6) * s + up],
	]


## What a new day brings. The mints beside the bowl are the prize.
static func food() -> Array:
	var s := Kitchen.K
	var up := Vector3(0, 0.4, 0)
	return [
		["crumb", Vector3(23.5, 0, 87) * s + up],
		["stale", Vector3(18, 0, 50) * s + up],
		["sugar", Vector3(20.4, CONSOLE, 71.6) * s + up],
		["sugar", Vector3(20.8, CONSOLE, 68.4) * s + up],
		["water", Vector3(20.5, 0, 85.5) * s + up],
	]


## Everything back in its place, for a new morning.
func settle() -> void:
	post = -1.0
	keys_time = -1.0
	umbrella = LOADED
	_wait = 0.0
	door.goal = 0.0
	front.goal = 0.0
	_flap.rotation.x = 0.0
	for l in _letters:
		l.visible = false
	_pile.collision_layer = 0
	_keys.position = _keys_at(1.0)
	_open_canopy(0.0)


## Puts the sweet back on the umbrella's button.
func lay_bait(add: Callable) -> void:
	bait = add.call("chocolate", (BUTTON + Vector3(0, 0.35, 0)) * Kitchen.K + Vector3(0, 0.3, 0))


func tick(dt: float, player: Player, items: Array, sfx: Sfx) -> void:
	_told -= dt
	door.swing(dt, player, sfx)
	front.swing(dt, player, sfx)
	_deliver(dt, player, sfx)
	_drop_keys(dt, player, sfx)
	_watch_umbrella(dt, player, items, sfx)
	_tread_mat(dt, player)


func set_sun(amount: float) -> void:
	floor_paint.set_shader_parameter("sun", amount)
	_glass.albedo_color = (Color("e04aa8") if HouseLight.on else Color("2c3468")).lerp(Color("e6f4ff"), amount)
	if not HouseLight.on:
		_lamp.albedo_color = Color("ffe2a6").lerp(Color("f1e6d2"), amount)


## The draught that comes in with her, from the front door to the kitchen.
func wind(p: Vector3) -> Vector3:
	if front.angle <= 0.05 or not holds(p) or p.y > 12.0 * Kitchen.K:
		return Vector3.ZERO
	var far := (BOTTOM - p.z / Kitchen.K) / (BOTTOM - TOP)
	return Vector3(0, 0, -6.5 * minf(front.angle, 1.0) * lerpf(1.0, 0.25, far))


## Every shoe she owns, one shelf above you.
func smell(p: Vector3) -> Dictionary:
	var at := p / Kitchen.K
	var near := Vector3(clampf(at.x, 16.5, 21.0), clampf(at.y, 0.0, 9.0), clampf(at.z, 46.5, 59.5))
	return {strength = Mind.fade(STINK, at.distance_to(near) * Kitchen.K, 5.0 * Kitchen.K), from = Vector3(18.5, 1.0, 53) * Kitchen.K}


# --- The post -------------------------------------------------------------

func deliver() -> void:
	if post < 0.0:
		post = 0.0


## In the shadow of the letter flap.
static func under_flap(at: Vector3) -> bool:
	return absf(at.x - FLAP.x) < 4.3 and at.z > 84.4 and at.z < 91.0 and at.y < 6.0


func _deliver(dt: float, player: Player, sfx: Sfx) -> void:
	if post < 0.0 or post > 60.0:
		return
	var before := post
	post += dt
	var k := Kitchen.K
	_flap.rotation.x = -1.1 * clampf(minf(post * 4.0, (POST_WARNING + 2.6 - post) * 5.0), 0.0, 1.0)
	if before == 0.0:
		sfx.play("pop", FLAP * k, 6.0, 0.5)
		if player.global_position.distance_to(FLAP * Vector3(1, 0, 1) * k) < 20.0 * k:
			player.hinted.emit("The letter flap! Get off the mat!")
	for i in _letters.size():
		var from := POST_WARNING + 0.45 * i
		var t := clampf((post - from) / POST_FALLS, 0.0, 1.0)
		var l := _letters[i]
		l.visible = post > from
		var goal: Vector3 = [Vector3(25.2, 0.55, 87.6), Vector3(29.6, 0.6, 88.0), Vector3(27.5, 0.95, 87.4)][i]
		l.position = (FLAP + Vector3(0, 0, -1.4)).lerp(goal, t) * k
		l.position.y = lerpf(FLAP.y, goal.y, t * t) * k
		l.rotation = Vector3(lerpf(1.4, 0.0, t), [0.35, -0.25, 0.08][i], 0)
		if before - from < POST_FALLS and post - from >= POST_FALLS:
			_land(i, player, sfx)


## Letters cut and bruise. The catalogue comes last, and it is as thick as you are tall.
func _land(i: int, player: Player, sfx: Sfx) -> void:
	var k := Kitchen.K
	var last := i == _letters.size() - 1
	sfx.play("thud" if last else "slap", _letters[i].global_position, 8.0 if last else 0.0, 1.0)
	player.noise.emit(FLAP * Vector3(1, 0, 1) * k, 0.8 if last else 0.3)
	if last:
		_pile.collision_layer = Layers.WORLD
	if not player.active or player.health.dead or not under_flap(player.global_position / k):
		return
	if last:
		player.health.damage(BodyHealth.Part.THORAX, 999.0, "a mail order catalogue", true)
		return
	player.health.damage(BodyHealth.Part.HEAD, 9.0, "a letter")
	player.health.damage(BodyHealth.ARMS[i], 22.0, "a letter")
	player.health._set_bleed(BodyHealth.ARMS[i], BodyHealth.Bleed.LIGHT, false)
	player.knock_down()


func _build_post() -> void:
	var k := Kitchen.K
	var brass := Toon.room(Toon.Kind.METAL, Color("e8b45a"))
	_flap = Node3D.new()
	_flap.position = (FLAP + Vector3(0, 0.8, 0.9)) * k
	add_child(_flap)
	var plate := Toon.bevel(Vector3(5.2, 1.6, 0.2) * k, brass, 0.05 * k)
	plate.position.y = -0.8 * k
	_flap.add_child(plate)
	for i in 3:
		var l := Node3D.new()
		add_child(l)
		_letters.append(l)
		if i < 2:
			_put(l, Toon.bevel(Vector3(4.4, 0.08, 2.4) * k, Toon.room(Toon.Kind.PAPER, [Color("fffdf2"), Color("d9ecff")][i]), 0.01), Vector3.ZERO)
			_put(l, Toon.bevel(Vector3(0.6, 0.02, 0.7) * k, Toon.room(Toon.Kind.PAPER, RED), 0.01), Vector3(1.6, 0.05, -0.7) * k)
			_put(l, Toon.bevel(Vector3(1.8, 0.02, 0.12) * k, Toon.room(Toon.Kind.PAINT, Color("3a3d4e")), 0.01), Vector3(-0.3, 0.05, 0.2) * k)
		else:
			_put(l, Toon.bevel(Vector3(5.8, 0.7, 4.2) * k, Toon.room(Toon.Kind.PAPER, Color("fff6e2")), 0.02 * k), Vector3.ZERO)
			_put(l, Toon.bevel(Vector3(6.0, 0.08, 4.4) * k, Toon.room(Toon.Kind.PAINT, Color("ff9a4a")), 0.02 * k), Vector3(0, 0.38, 0) * k)
			_put(l, Toon.bevel(Vector3(4.6, 0.02, 1.0) * k, Toon.room(Toon.Kind.PAINT, CREAM), 0.01), Vector3(0, 0.43, -1.2) * k)
			_put(l, Toon.bevel(Vector3(2.4, 0.02, 1.6) * k, Toon.room(Toon.Kind.PAINT, Color("5a78c8")), 0.01), Vector3(0.6, 0.43, 0.8) * k)
		Toon.fuse(l)
	_pile = _solid(Vector3(6.0, 1.3, 4.4), Vector3(27.5, 0.65, 87.4), Layers.WORLD)


# --- Her keys -------------------------------------------------------------

## She lets go of them above the bowl without looking.
func toss_keys() -> void:
	keys_time = 0.0


func _keys_at(t: float) -> Vector3:
	return (BOWL + Vector3(0, lerpf(9.0, 0.75, t * t), 0)) * Kitchen.K


func _drop_keys(dt: float, player: Player, sfx: Sfx) -> void:
	if keys_time < 0.0:
		return
	keys_time += dt
	var t := minf(1.0, keys_time / KEYS_FALL)
	_keys.position = _keys_at(t)
	_keys.rotation.y = 6.0 * (1.0 - t)
	if t < 1.0:
		return
	keys_time = -1.0
	var k := Kitchen.K
	sfx.play("bell", BOWL * k, 6.0, 0.6)
	sfx.play("crack", BOWL * k, 0.0, 1.8)
	var d := player.global_position / k - BOWL
	if not player.active or absf(d.y) > 2.5 or Vector2(d.x, d.z).length() > KEYS_REACH:
		return
	player.health.damage(BodyHealth.Part.THORAX, 999.0, "her keys", true)


func _build_keys() -> void:
	var k := Kitchen.K
	_keys = Node3D.new()
	add_child(_keys)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.62 * k
	ring.outer_radius = 0.74 * k
	ring.rings = 16
	ring.ring_segments = 5
	_put(_keys, Toon.mesh(ring, Toon.room(Toon.Kind.METAL, Kitchen.STEEL)), Vector3.ZERO)
	for i in 3:
		var arm := Node3D.new()
		arm.rotation = Vector3(0, 0.5 + i * 0.9, -0.12)
		_keys.add_child(arm)
		var tint := Toon.room(Toon.Kind.METAL, [Color("e8b45a"), Kitchen.STEEL, Color("d98a5a")][i])
		_put(arm, Toon.cylinder(0.45 * k, 0.12 * k, tint), Vector3(1.0, 0, 0) * k)
		_put(arm, Toon.bevel(Vector3(1.7, 0.12, 0.28) * k, tint, 0.02 * k), Vector3(2.0, 0, 0) * k)
		for n in 3:
			_put(arm, Toon.bevel(Vector3(0.16, 0.12, 0.3) * k, tint, 0.02 * k), Vector3(2.0 + 0.3 * n, 0, 0.24) * k)
	_put(_keys, Toon.ball(0.55 * k, Toon.room(Toon.Kind.CLOTH, Color("ff9ec4"))), Vector3(-1.1, 0.2, 0.2) * k)
	Toon.fuse(_keys)


# --- The umbrella ---------------------------------------------------------

## A push-button umbrella that never quite closed. Weight on the button sets it off, or a sweet
## taken from it. So does something thrown from a distance.
func _watch_umbrella(dt: float, player: Player, items: Array, sfx: Sfx) -> void:
	var k := Kitchen.K
	var p := player.global_position / k
	if umbrella == LOADED:
		var d := (p - BUTTON).abs()
		var trodden := d.x < PRESS and d.z < PRESS and d.y < 1.0
		var stolen: bool = is_instance_valid(bait) and bait.holder != null and bait.holder is Node3D
		var thrown := false
		if holds(player.global_position):
			for i: Variant in items:
				if not is_instance_valid(i) or i == bait or i.holder != null or i.linear_velocity.length() < 0.8:
					continue
				var off: Vector3 = (i.global_position / k - BUTTON).abs()
				thrown = thrown or off.x < PRESS and off.z < PRESS and off.y < 1.0
		if not (trodden or stolen or thrown):
			return
		umbrella = CLICKED
		_wait = 0.0
		sfx.play("pop", BUTTON * k, 4.0, 1.6)
		return
	if umbrella == OPEN:
		if _wait < 1.0:
			_wait += dt / 0.12
			_open_canopy(minf(1.0, _wait))
		return
	_wait += dt
	if _wait < CLICK:
		return
	umbrella = OPEN
	_wait = 0.0
	bait = null
	sfx.play("crack", UMBRELLA * k, 8.0, 0.5)
	sfx.play("thud", UMBRELLA * k, 6.0, 1.4)
	player.noise.emit(UMBRELLA * k, 1.0)
	var out := (p - UMBRELLA) * Vector3(1, 0, 1)
	if absf(out.x) > SPREAD + 0.4 or absf(out.z) > 4.6 or p.y > 6.0 or player.health.dead:
		if out.length() < 14.0:
			player.hinted.emit("WHOOMP! The umbrella!")
		return
	# A steel rib comes round like a mast.
	for h in player.hands:
		h.buzz(1.0, 0.6)
	player.health.damage(BodyHealth.Part.THORAX, 48.0 if not player.prone else 24.0, "an umbrella")
	player.health.damage(BodyHealth.Part.R_ARM if out.x > 0.0 else BodyHealth.Part.L_ARM, 40.0, "an umbrella")
	if not player.health.dead:
		player.knock_down()
		var way := Vector3(-1, 0, signf(out.z) * 0.5).normalized()
		player.velocity = way * 9.0 + Vector3(0, 4.0, 0)


## 0 folded on the floor, 1 open and lying on its rim.
func _open_canopy(t: float) -> void:
	var k := Kitchen.K
	_canopy.scale = Vector3(lerpf(0.13, 1.0, t), lerpf(0.13, 1.0, t), lerpf(1.5, 0.75, t)) * k
	_canopy.position = Vector3(UMBRELLA.x - 1.6 * t, lerpf(0.85, 5.6, t), UMBRELLA.z) * k


func _build_umbrella() -> void:
	var k := Kitchen.K
	var steel := Toon.room(Toon.Kind.METAL, Kitchen.STEEL)
	var dark := Toon.room(Toon.Kind.PAINT, Color("3a3148"))
	_canopy = Node3D.new()
	add_child(_canopy)
	# Eight panels between their ribs, seen from both sides. The tip points south.
	for color in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 8:
			if i % 2 != color:
				continue
			var a := i * TAU / 8.0
			var b := (i + 1) * TAU / 8.0
			var tip := Vector3(0, 0, 2.6)
			var mid := [Vector3(cos(a) * 3.6, sin(a) * 3.6, 1.5), Vector3(cos(b) * 3.6, sin(b) * 3.6, 1.5)]
			var rim := [Vector3(cos(a) * SPREAD, sin(a) * SPREAD, -1.6), Vector3(cos(b) * SPREAD, sin(b) * SPREAD, -1.6)]
			for tri: Array in [[tip, mid[0], mid[1]], [mid[0], rim[0], rim[1]], [mid[0], rim[1], mid[1]]]:
				for side: float in [1.0, -1.0]:
					var normal: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0]).normalized() * side
					for n: int in ([0, 2, 1] if side > 0.0 else [0, 1, 2]):
						st.set_normal(normal)
						st.add_vertex(tri[n])
		st.index()
		_canopy.add_child(Toon.mesh(st.commit(), _cloth(RED if color == 0 else Color("ffd9a0"))))
	for i in 8:
		var a := i * TAU / 8.0
		var rib := Toon.cylinder(0.05, SPREAD, steel)
		rib.basis = Basis(Quaternion(Vector3.UP, Vector3(cos(a), sin(a), -0.45).normalized()))
		_put(_canopy, rib, Vector3(cos(a) * SPREAD / 2.0, sin(a) * SPREAD / 2.0, 0.4))
	Toon.fuse(_canopy)
	var stick := Node3D.new()
	stick.position = Vector3(UMBRELLA.x, 0.35, UMBRELLA.z) * k
	stick.scale = Vector3.ONE * k
	add_child(stick)
	var shaft := Toon.cylinder(0.16, 11, steel)
	shaft.rotation.x = PI / 2.0
	_put(stick, shaft, Vector3(0, 0, -0.5))
	var grip := Toon.cylinder(0.34, 3.4, dark)
	grip.rotation.x = PI / 2.0
	_put(stick, grip, Vector3(0, 0, -6.6))
	_put(stick, Toon.bevel(Vector3(0.8, 0.16, 0.8), Toon.room(Toon.Kind.PAINT, Color("ff5a5a")), 0.05), Vector3(0, 0.3, -6.6))
	Toon.fuse(stick)
	_solid(Vector3(0.68, 0.35, 3.4), Vector3(UMBRELLA.x, 0.17, UMBRELLA.z - 6.6), Layers.WORLD)


# --- The doormat ----------------------------------------------------------

## Coconut fibre up to your waist. Walk, and it only tickles.
func _tread_mat(dt: float, player: Player) -> void:
	_scratch -= dt
	var p := player.global_position / Kitchen.K
	if _scratch > 0.0 or p.y > 0.3 or not MAT.has_point(Vector2(p.x, p.z)):
		return
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	if speed < (1.0 if player.prone else Player.WALK * 1.25):
		return
	_scratch = 0.7
	var part: int = (BodyHealth.ARMS if player.prone else BodyHealth.LEGS)[randi() % 2]
	player.health.damage(part, 5.0, "a doormat")
	player.sfx.play("slap", player.global_position, -10.0, 2.0)
	player.noise.emit(player.global_position, 0.25)
	if randf() < 0.35:
		player.health._set_bleed(part, maxi(player.health.bleed[part], BodyHealth.Bleed.LIGHT), false)
	if _told <= 0.0:
		_told = 20.0
		player.hinted.emit("The bristles tear at you. Go slowly.")


func _build_mat() -> void:
	var k := Kitchen.K
	var blade := CylinderMesh.new()
	blade.bottom_radius = 0.05
	blade.top_radius = 0.012
	blade.height = BRISTLE
	blade.radial_segments = 4
	blade.rings = 0
	blade.cap_bottom = false
	blade.cap_top = false
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = blade
	many.instance_count = 1100
	for i in many.instance_count:
		var at := Vector3(MAT.position.x + MAT.size.x * fposmod(i * 0.618034, 1.0), BRISTLE * 0.4, MAT.position.y + MAT.size.y * (i + 0.5) / many.instance_count)
		var lean := Basis.from_euler(Vector3(0.3 * sin(i * 3.1), i * 1.7, 0.3 * cos(i * 2.3)))
		many.set_instance_transform(i, Transform3D(lean.scaled(Vector3.ONE * k), at * k))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = _cloth(Color("b07a45"))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


# --- Building -------------------------------------------------------------

static func _paint(color: Color) -> ShaderMaterial:
	return Toon.room(Toon.Kind.PAINT, color)


static func _cloth(color: Color, second := Color.WHITE, size := 0.0) -> ShaderMaterial:
	return Toon.room(Toon.Kind.CLOTH, color, second, size)


static func _oak() -> ShaderMaterial:
	return Toon.room(Toon.Kind.WOOD, OAK, OAK_DARK)


func build(k: Kitchen) -> void:
	_lamp = k.light.bulb if HouseLight.on else Bedroom._glow(Color("ffe2a6"))
	_glass = Bedroom._glow(Color("e6f4ff"))
	_shell(k)
	_landing(k)
	_shoe_rack(k)
	_console(k)
	_east_side(k)
	_little_things(k)


func _shell(k: Kitchen) -> void:
	floor_paint = Toon.room(Toon.Kind.TILES, Color("f3ead8"), Color("8fa9a0"), 3.0).duplicate()
	floor_paint.set_shader_parameter("grounded", 1.0)
	floor_paint.set_shader_parameter("half_room", AREA.size / 2.0)
	floor_paint.set_shader_parameter("room_middle", AREA.get_center())
	k.big(Vector3(27.5, -2, 62), Vector3(25, 2, 62), floor_paint)  # as far as the kitchen floor, under the door too
	var wall := _paint(WALLS)
	# Its west wall is the bedroom's. The east wall has the way to the living room in it.
	k.big(Vector3(40, 0, 44), Vector3(2, 50, 24), wall)
	k.big(Vector3(40, 0, 81), Vector3(2, 50, 24), wall)
	k.big(Vector3(40, 40, 62.5), Vector3(2, 10, 13), wall)
	k.big(Vector3(18.5, 0, 93), Vector3(5, 50, 2), wall)
	k.big(Vector3(36.5, 0, 93), Vector3(5, 50, 2), wall)
	k.big(Vector3(27.5, 40, 93), Vector3(13, 10, 2), wall)
	k.big(Vector3(27.5, 50, 62), Vector3(25, 1, 62), _paint(Color("fbf7ec")))
	k.deco(Toon.box(Vector3(0.1, 50, 60), wall), Vector3(16.05, 25, 62))
	k.deco(Toon.box(Vector3(2, 50, 0.1), wall), Vector3(17, 25, 32.05))
	k.deco(Toon.box(Vector3(8, 50, 0.1), wall), Vector3(35, 25, 32.05))
	k.deco(Toon.box(Vector3(13, 10, 0.1), wall), Vector3(24.5, 45, 32.05))
	var trim := _paint(CREAM)
	var low := _paint(PANEL)
	# Frames around the three doors.
	for x: float in [17.4, 31.6]:
		k.deco(Toon.bevel(Vector3(1.4, 41, 0.5), trim), Vector3(x, 20.5, 32.3))
	k.deco(Toon.bevel(Vector3(15.6, 1.6, 0.5), trim), Vector3(24.5, 41.2, 32.3))
	for z: float in [55.4, 69.6]:
		k.deco(Toon.bevel(Vector3(0.5, 41, 1.4), trim), Vector3(38.8, 20.5, z))
	k.deco(Toon.bevel(Vector3(0.5, 1.6, 15.6), trim), Vector3(38.8, 41.2, 62.5))
	for x: float in [20.4, 34.6]:
		k.deco(Toon.bevel(Vector3(1.4, 41, 0.5), trim), Vector3(x, 20.5, 91.8))
	k.deco(Toon.bevel(Vector3(15.6, 1.6, 0.5), trim), Vector3(27.5, 41.2, 91.8))
	# A narrow window over the front door lets in light from the stairs.
	k.deco(Toon.box(Vector3(12, 4.2, 0.1), _glass), Vector3(27.5, 45.6, 91.93))
	for y: float in [43.3, 47.9]:
		k.deco(Toon.bevel(Vector3(13.2, 0.6, 0.4), trim), Vector3(27.5, y, 91.85))
	for x: float in [21.2, 27.5, 33.8]:
		k.deco(Toon.bevel(Vector3(0.6, 4.6, 0.4), trim), Vector3(x, 45.6, 91.85))
	# Panelling up to her waist, with upright boards, and a rail on top.
	for run: Array in [[16.12, 33.0, 92.0], [38.88, 32.0, 54.7], [38.88, 70.3, 92.0]]:
		var x: float = run[0]
		var from: float = run[1]
		var long: float = run[2] - from
		var inward := 1.0 if x < 20.0 else -1.0
		k.deco(Toon.box(Vector3(0.1, 17, long), low), Vector3(x, 8.5, from + long / 2.0))
		k.deco(Toon.bevel(Vector3(0.7, 0.8, long), trim), Vector3(x + inward * 0.2, 17.2, from + long / 2.0))
		for i in int(long / 3.5):
			k.deco(Toon.bevel(Vector3(0.24, 16, 0.5), low), Vector3(x + inward * 0.1, 8.6, from + 1.6 + 3.5 * i))
	# Loose skirting boards.
	var g := Kitchen.GAP / Kitchen.K
	for run: Array in [[Vector3(16.7, g, 78.5), Vector3(1.4, 4.0, 11), Vector3(1, 0, 0)], [Vector3(38.3, g, 44), Vector3(1.4, 4.0, 22), Vector3(-1, 0, 0)],
			[Vector3(38.3, g, 80.5), Vector3(1.4, 4.0, 19), Vector3(-1, 0, 0)]]:
		_ledge(k, run[0], run[1], run[2], trim)
	k._keep_off(14, 31, 2.5, 62)
	k._keep_off(38.5, 31, 3, 25)
	k._keep_off(38.5, 69, 3, 24)
	k._keep_off(15, 91.5, 100, 3)


static func _ledge(k: Kitchen, at: Vector3, size: Vector3, front_: Vector3, mat: Material) -> void:
	k.big(at, size, mat)
	k._cover(Rect2(Vector2(at.x - size.x / 2.0, at.z - size.z / 2.0) * Kitchen.K, Vector2(size.x, size.z) * Kitchen.K), Kitchen.GAP, front_)


## What you see past the front door: the stairs of the house. A brush under the door and a
## step as high as a cliff keep you in.
func _landing(k: Kitchen) -> void:
	var stone := Toon.room(Toon.Kind.TILES, Color("c9ccd6"), Color("b4b8c6"), 6.0)
	k.big(Vector3(27.5, -2, 100.5), Vector3(25, 2, 15), stone)
	var grey := _paint(Color("d8dbe6"))
	k.deco(Toon.box(Vector3(25, 50, 0.2), grey), Vector3(27.5, 25, 108))
	for x: float in [15.2, 39.8]:
		k.deco(Toon.box(Vector3(0.2, 50, 14), grey), Vector3(x, 25, 101))
	k.deco(Toon.box(Vector3(25, 0.2, 14), grey), Vector3(27.5, 50, 101))
	k.deco(Toon.box(Vector3(9, 14, 0.2), _glass), Vector3(27.5, 30, 107.8))
	k.deco(Toon.bevel(Vector3(0.5, 14, 0.4), _paint(CREAM)), Vector3(27.5, 30, 107.6))
	for i in 5:
		k.deco(Toon.bevel(Vector3(7, 3.4, 3), stone), Vector3(36, 1.7 + 3.4 * i, 97 + 2.2 * i))
	k.deco(Toon.bevel(Vector3(13, 0.5, 0.5), Toon.room(Toon.Kind.CLOTH, Color("4a4152"))), Vector3(27.5, 0.25, 92.4))
	# Only you bump into this one.
	k.block(Vector3(27.5, 0, 93.0) * Kitchen.K, Vector3(13, 40, 0.8) * Kitchen.K, null)


func _shoe_rack(k: Kitchen) -> void:
	var s := Kitchen.K
	var oak := _oak()
	for z: float in [46.3, 59.7]:
		k.big(Vector3(18.7, 0, z), Vector3(5, 13, 0.6), oak)
	for y: float in [RACK, 7.0, 12.0]:
		k.big(Vector3(18.7, y, 53), Vector3(5, 0.4, 13), oak)
	k._cover(Rect2(16.2 * s, 46.0 * s, 5.0 * s, 14.0 * s), RACK * s, Vector3(1, 0, 0))
	k._keep_off(16, 46, 5.2, 14)
	var y := RACK + 0.4
	for i in 2:
		_trainer(k, Vector3(18.8, y, 48.4 + 2.6 * i), Color("f4f6ff"), Color("5a78c8"))
	for i in 2:
		_trainer(k, Vector3(18.8, y, 54.2 + 2.6 * i), Color("3a3d4e"), Color("ff8a5c"))
	for i in 2:
		for n in 2:
			var name_: String = [["heel_red", "heel_black"], ["heel_beige", "heel_red"]][i][n]
			var shoe := Toon.prop(name_)
			shoe.rotation.y = PI / 2.0
			k.deco(shoe, Vector3(18.8, 7.4, 48.4 + 5.6 * i + 2.4 * n))
			k.big(Vector3(18.4, 7.4, 48.4 + 5.6 * i + 2.4 * n), Vector3(2.6, 0.9, 1.8), null)
	# A lace hangs down from the first shelf, and a longer one from the next.
	var lace := _cloth(Color("f4f6ff"), Color("5a78c8"), 0.2)
	k.climb(Vector3(21.4, 0, 52.6) * s + Vector3(0, 0.3, 0), Vector3(0.2, (RACK + 0.4) * s - 0.3, 0.7 * s), lace, (RACK + 0.4) * s, Vector3(-1.4, 0, 0))
	# On top: a basket of gloves, a hat, and a spray that is meant for shoes.
	k.big(Vector3(18.7, 12.4, 49.5), Vector3(4, 2.4, 5), _cloth(Color("d9a066"), Color("b97a45"), 0.7))
	for i in 4:
		var glove := Toon.ball(1.0, _cloth([Color("ff8fab"), Color("5a78c8"), Color("7cc6b8"), Color("ffd36a")][i]))
		glove.scale = Vector3(1.2, 0.6, 0.9)
		k.deco(glove, Vector3(18.2 + 0.5 * (i % 2), 14.9, 47.8 + 1.1 * i))
	var brim := Toon.cylinder(2.6, 0.25, _cloth(Color("6b4a6e")))
	k.deco(brim, Vector3(18.7, 12.6, 56.4))
	k.deco(Toon.cylinder(1.6, 1.6, _cloth(Color("6b4a6e")), 1.3), Vector3(18.7, 13.4, 56.4))
	k.deco(Toon.cylinder(1.65, 0.4, _paint(RED)), Vector3(18.7, 12.9, 56.4))


## A shoe with its toe toward the room.
static func _trainer(k: Kitchen, at: Vector3, color: Color, stripe: Color) -> void:
	k.deco(Toon.bevel(Vector3(4.6, 0.5, 1.9), _paint(CREAM)), at + Vector3(0, 0.25, 0))
	var body := _cloth(color)
	var toe := Toon.ball(1.0, body)
	toe.scale = Vector3(1.4, 0.75, 0.9)
	k.deco(toe, at + Vector3(1.0, 0.7, 0))
	k.deco(Toon.bevel(Vector3(2.4, 1.7, 1.7), body, 0.3), at + Vector3(-1.0, 1.2, 0))
	k.deco(Toon.bevel(Vector3(1.5, 0.1, 1.2), _paint(Color("241f2c"))), at + Vector3(-1.2, 2.05, 0))
	for side: float in [-1.0, 1.0]:
		var swoosh := Toon.bevel(Vector3(1.8, 0.35, 0.1), _paint(stripe))
		swoosh.rotation.z = 0.4
		k.deco(swoosh, at + Vector3(-0.5, 1.0, side * 0.9))
	for i in 3:
		k.deco(Toon.bevel(Vector3(0.18, 0.1, 1.0), _paint(CREAM)), at + Vector3(0.1 + 0.4 * i, 1.75 - 0.2 * i, 0))
	k.big(at, Vector3(4.6, 1.3, 1.9), null)


## A narrow table under a mirror. The bowl on it is where her keys go.
func _console(k: Kitchen) -> void:
	var s := Kitchen.K
	var oak := _oak()
	var trim := _paint(CREAM)
	k.big(Vector3(19, CONSOLE - 0.8, 70), Vector3(6, 0.8, 14), oak)
	k.big(Vector3(18.6, CONSOLE - 3.8, 70), Vector3(4.6, 3, 12.6), trim)
	for z: float in [66.9, 73.1]:
		k.deco(Toon.bevel(Vector3(0.2, 2.3, 5.4), _paint(Color("f1e6d2"))), Vector3(21.0, CONSOLE - 2.3, z))
		k.deco(Toon.ball(0.35, Toon.room(Toon.Kind.METAL, Color("e8b45a"))), Vector3(21.3, CONSOLE - 2.3, z))
	for x: float in [16.8, 21.2]:
		for z: float in [63.8, 76.2]:
			k.big(Vector3(x, 0, z), Vector3(0.7, CONSOLE - 0.8, 0.7), oak)
	k.big(Vector3(19, 3.0, 70), Vector3(5, 0.4, 13), oak)
	k._cover(Rect2(16.0 * s, 63.0 * s, 6.0 * s, 14.0 * s), 3.0 * s, Vector3(1, 0, 0))
	k._keep_off(16, 63, 6, 14)
	# Boxes on the lower shelf, and a dog lead she keeps for no dog: the way up.
	for i in 2:
		k.big(Vector3(18.8, 3.4, 66.4 + 6.4 * i), Vector3(3.8, 3.4, 4.8), _cloth([Color("e8d3ae"), Color("9fc0b0")][i], CREAM, 0.6))
	k.climb(Vector3(22.15, 0, 75) * s + Vector3(0, 0.3, 0), Vector3(0.24, CONSOLE * s - 0.3, 1.1 * s), _cloth(RED, Color("ffd9a0"), 0.5), CONSOLE * s, Vector3(-1.5, 0, 0))
	# The bowl is shallow. Its rim keeps you on the table, not out of the way.
	var bowl := _paint(Color("5fa6b8"))
	k.deco(Toon.cylinder(1.1, 0.5, bowl, 1.9), BOWL + Vector3(0, 0.25, 0))
	k.deco(Toon.cylinder(1.7, 0.06, _paint(Color("cfeaf0"))), BOWL + Vector3(0, 0.5, 0))
	k.big(BOWL, Vector3(2.4, 0.5, 2.4), null)
	# A vase with branches, a framed picture, a lamp.
	k.big(Vector3(17.8, CONSOLE, 65), Vector3(1.6, 3.4, 1.6), _paint(Color("ffb3a0")))
	for i in 7:
		var twig := Toon.cylinder(0.08, 7, _paint(Color("6b4a3a")), 0.03)
		twig.rotation = Vector3(0.35 * sin(i * 2.1), 0, 0.3 * cos(i * 1.3) - 0.12)
		k.deco(twig, Vector3(17.9 + 1.0 * sin(i * 1.3) * 0.5, CONSOLE + 6.4, 65 + sin(i * 2.1)))
		for n in 3:
			k.deco(Toon.ball(0.3, _paint(Color("ffc7d6"))), Vector3(17.9 + 0.8 * sin(i * 1.3 + n), CONSOLE + 6.0 + 1.3 * n, 65 + (0.9 + 0.3 * n) * sin(i * 2.1)))
	k.big(Vector3(17.4, CONSOLE, 74.8), Vector3(1.2, 0.4, 1.2), Toon.room(Toon.Kind.METAL, Color("e8b45a")))
	k.deco(Toon.cylinder(0.14, 5, Toon.room(Toon.Kind.METAL, Color("e8b45a"))), Vector3(17.4, CONSOLE + 2.6, 74.8))
	k.deco(Toon.cylinder(1.5, 2.6, _lamp, 1.0), Vector3(17.4, CONSOLE + 6, 74.8))
	# Round mirror in a wooden frame.
	for part: Array in [[6.0, 0.6, oak, 16.4], [5.3, 0.7, Toon.room(Toon.Kind.METAL, Color("cfe6f5")), 16.45]]:
		var disc := Toon.cylinder(part[0], part[1], part[2])
		disc.rotation.z = PI / 2.0
		k.deco(disc, Vector3(part[3], 30, 70))


func _east_side(k: Kitchen) -> void:
	var oak := _oak()
	var brass := Toon.room(Toon.Kind.METAL, Color("e8b45a"))
	# Coats on their hooks, behind the front door when it opens.
	k.deco(Toon.bevel(Vector3(0.6, 2, 16), oak), Vector3(38.6, 34, 80))
	var colors := [Color("d9a066"), Color("3f4a66"), Color("c84b5f"), Color("8fb09a")]
	for i in 4:
		var z := 74.6 + 3.6 * i
		k.deco(Toon.bevel(Vector3(1.4, 0.4, 0.4), brass), Vector3(37.9, 34, z))
		var long := [19.0, 24.0, 16.0, 21.0][i] as float
		var cloth := _cloth(colors[i], colors[i].lightened(0.25), 1.1 if i == 0 else 0.0)
		k.deco(Toon.bevel(Vector3(1.8, long, 3.1), cloth, 0.4), Vector3(37.6, 33.6 - long / 2.0, z))
		k.deco(Toon.bevel(Vector3(1.2, long * 0.7, 0.9), cloth, 0.3), Vector3(36.8, 32.4 - long * 0.36, z - 1.0))
		for n in 3:
			k.deco(Toon.ball(0.2, _paint(CREAM)), Vector3(36.65, 29.0 - 3.0 * n, z + 0.6))
	# Umbrella stand by the door, with what drips from it.
	k.deco(Toon.cylinder(1.6, 6, Toon.room(Toon.Kind.METAL, Color("4b6a78")), 2.0), Vector3(18.6, 3, 85.6))
	k.big(Vector3(18.6, 0, 85.6), Vector3(3.2, 6, 3.2), null)
	k._keep_off(16, 83.6, 4.6, 4.2)
	for i in 2:
		var closed := Toon.cylinder(0.3, 9, _cloth([Color("4f6fb8"), Color("ffd36a")][i]), 0.9)
		closed.rotation = Vector3(0.12 - 0.24 * i, 0, 0.1)
		k.deco(closed, Vector3(18.5, 8, 85.2 + 0.8 * i))
		k.deco(Toon.cylinder(0.3, 2.4, _paint(Color("3a2f3c"))), Vector3(17.9, 13.4, 84.7 + 1.9 * i))
	# She walks around where the umbrella lies.
	k._keep_off(31.8, 38.5, 8, 13)
	# Meter cupboard, pictures and a coat of dust.
	k.deco(Toon.bevel(Vector3(0.6, 12, 9), _paint(CREAM)), Vector3(38.7, 28, 46))
	k.deco(Toon.ball(0.4, brass), Vector3(38.2, 28, 42.6))
	for i in 3:
		var z := 37.5 + 7.5 * i
		k.deco(Toon.bevel(Vector3(0.4, 7, 5.4), oak), Vector3(16.4, 28 + 1.5 * (i % 2), z))
		k.deco(Toon.box(Vector3(0.1, 5.8, 4.2), Toon.room(Toon.Kind.PAPER, [Color("ffd3a0"), Color("9fd0e8"), Color("f2a7b8")][i], CREAM, 2.0)), Vector3(16.66, 28 + 1.5 * (i % 2), z))
		k.deco(Toon.ball(0.9, _paint([Color("e0705a"), Color("fff1c4"), Color("6b4a8a")][i])), Vector3(16.3, 28.4 + 1.5 * (i % 2), z + 0.5))


func _little_things(k: Kitchen) -> void:
	# The runner, and the mat under its bristles.
	k.deco(Toon.bevel(Vector3(8.6, 0.06, 33), _cloth(Color("a8505e"), Color("e3b27a"), 2.0), 0.03), Vector3(27, 0.04, 62.5))
	k.deco(Toon.bevel(Vector3(7.0, 0.06, 31), _cloth(Color("7a3f55"), Color("a8505e"), 0.9), 0.03), Vector3(27, 0.07, 62.5))
	for i in 14:
		for side: float in [-1.0, 1.0]:
			k.deco(Toon.bevel(Vector3(0.14, 0.05, 0.9), _paint(CREAM), 0.02), Vector3(23.0 + 0.62 * i, 0.04, 62.5 + side * 16.9))
	k.deco(Toon.bevel(Vector3(MAT.size.x, 0.08, MAT.size.y), _cloth(Color("6e4a2c")), 0.03), Vector3(MAT.get_center().x, 0.05, MAT.get_center().y))
	# Things to run to.
	k._tunnel(Vector3(34.2, 0, 60), Vector2(8, 10), Color("ffe08a"), false)  # a flyer
	k._tunnel(Vector3(33.6, 0, 76), Vector2(9, 8), Color("9fd0e8"), true)  # an envelope
	# Two lamps on the ceiling, and the peephole and chain of the front door are on the door.
	for z: float in [46.0, 74.0]:
		k.deco(Toon.cylinder(3.2, 1.2, _lamp, 3.8), Vector3(27.5, 49.2, z))
		k.deco(Toon.cylinder(4.0, 0.4, Toon.room(Toon.Kind.METAL, Color("e8b45a"))), Vector3(27.5, 49.9, z))
	# The bell box with its curled cord.
	k.deco(Toon.bevel(Vector3(3.4, 5, 0.8), _paint(CREAM)), Vector3(36.8, 27, 91.6))
	k.deco(Toon.bevel(Vector3(1.2, 4.6, 0.8), _paint(Color("e6dcc8"))), Vector3(36.0, 27, 91.0))


func _put(parent: Node3D, m: MeshInstance3D, at: Vector3) -> void:
	m.position = at
	parent.add_child(m)


## Something to bump into, without a look of its own.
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
