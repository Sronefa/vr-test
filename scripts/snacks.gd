class_name Snacks
extends Node3D
## What she leaves on the table in the living room. The popcorn is food, as large as your
## chest, and loud to walk on. Her coffee burns in the morning. Later it gives you strength,
## and its smell drives away every other one. In layout units.

const BUCKET := Vector3(71.4, Living.TABLE, 63.2)  # the middle of its bottom. It fell over.
const MOUTH := 1.6  # radius
const LONG := 3.8
const MUG := Vector3(66.6, Living.TABLE, 62.4)
const RIM := 2.0
const WIDE := 0.92
const COFFEE := 1.42
const DEEP := 1.15  # metres: you tread water, and only your chest and head are out
const HANDLE := 1.45  # from the middle to the outside of it
const CHIP := 0.75  # which way the chip in the rim faces
const SMELLS := 2.6
const HOT_UNTIL := 0.22  # of the day
const SIPS := 3  # a day
const NEAR := 0.55  # metres from a hand to the middle of a piece
const STEP := 0.55

var add := Callable()  # puts an item into the world, set by the game
var hot := 0.0
var sips := SIPS
var flakes: Array[Dictionary] = []  # pos, size, turn, and which picture of which group it is
var _table: Node3D
var _groups := {}
var _walked := 0.0
var _last := Vector3.INF
var _sip := 0.0
var _swims := false
var _clock := 0.0
var _told := {}
var _coffee := Node3D.new()
var _steam: Array[MeshInstance3D] = []


## Whatever you took is back the next day.
func settle() -> void:
	sips = SIPS
	_told.clear()
	for f in flakes:
		f.gone = false
		_place(f)


func cleared() -> bool:
	return not _table.visible


## Your feet are below the surface of the coffee.
func in_coffee(p: Vector3) -> bool:
	var at := p / Kitchen.K - MUG
	return not cleared() and Vector2(at.x, at.z).length() < WIDE and at.y > 0.0 and at.y < COFFEE


func heat_at(p: Vector3) -> float:
	return hot if in_coffee(p) else 0.0


## How much is left of any other smell, close to the coffee.
func clears(p: Vector3) -> float:
	if cleared():
		return 1.0
	return lerpf(0.25, 1.0, smoothstep(SMELLS * 0.5, SMELLS, (p / Kitchen.K).distance_to(MUG + Vector3(0, COFFEE, 0))))


## `day` is how much of it has passed, 0 to 1.
func tick(dt: float, day: float, player: Player, sfx: Sfx) -> void:
	_clock += dt
	hot = clampf((HOT_UNTIL - day) / HOT_UNTIL * 1.6, 0.0, 1.0)
	if is_visible_in_tree():
		_show()
	if not Living.holds(player.global_position) or player.held or player.health.dead:
		_leave(player)
		return
	_grab_flakes(player)
	_crunch(player, sfx)
	_mug(dt, player, sfx)


func _tell(player: Player, what: String, text: String) -> void:
	if not _told.has(what):
		_told[what] = true
		player.hinted.emit(text)


# --- Popcorn --------------------------------------------------------------

## A piece you reach for becomes something you can carry.
func _grab_flakes(player: Player) -> void:
	for h in player.hands:
		if not h.gripping or h.item != null or h.climbing != null:
			continue
		var best := {}
		var near := NEAR
		for f in flakes:
			if f.gone or f.table and cleared():
				continue
			var gap: float = h.global_position.distance_to(f.pos + Vector3(0, 0.4, 0) * f.size)
			if gap < near:
				near = gap
				best = f
		if not best.is_empty():
			best.gone = true
			_place(best)
			add.call("popcorn", h.global_position)


func _crunch(player: Player, sfx: Sfx) -> void:
	var p := player.global_position
	if _last == Vector3.INF or not player.is_on_floor():
		_last = p
		return
	_walked += Vector2(p.x - _last.x, p.z - _last.z).length()
	_last = p
	if _walked < STEP:
		return
	_walked = 0.0
	for f in flakes:
		if f.gone or f.table and cleared() or p.distance_to(f.pos) > 0.75:
			continue
		sfx.play("crack", p, -9.0, randf_range(1.5, 2.0))
		player.sound("cereal, crawling" if player.prone else "cereal", p, 0.25 if player.prone else 0.75)
		_tell(player, "crunch", "Popcorn. Every step can be heard across the room.")
		return


func _place(f: Dictionary) -> void:
	var where := Transform3D(f.turn * Basis.from_scale(Vector3.ONE * (0.001 if f.gone else f.size)), f.pos)
	(f.many as MultiMesh).set_instance_transform(f.index, where)


func _scatter(spots: Array, on_table: bool, under: Node3D) -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = 6 if on_table else 7
	var kinds := Held.versions("popcorn") if on_table else 2  # each kind costs a draw
	for version in kinds:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = Held.get_mesh("popcorn", version)
		var mine := []
		for i in range(version, spots.size(), kinds):
			mine.append(spots[i])
		many.instance_count = mine.size()
		for i in mine.size():
			var f := {pos = mine[i] * Kitchen.K, size = luck.randf_range(0.72, 1.0), many = many, index = i, gone = false, table = on_table,
				turn = Basis(Vector3.UP, luck.randf() * TAU) * Basis(Vector3.RIGHT, luck.randf_range(-0.9, 0.9))}
			f.pos += Vector3(0, 0.12, 0)
			flakes.append(f)
			_place(f)
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = Held.paint()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		under.add_child(node)


func _bucket(k: Kitchen) -> void:
	var red := Living._paint(Color("e8485f"))
	var white := Living._paint(Color("fff8ea"))
	var inside := Living._paint(Color("fff8ea"))
	var gold := Living._paint(Color("ffc94a"))
	const BASE := 1.15
	const SIDES := 16
	var lean := asin((MOUTH - BASE) / LONG)
	# Along its own height it points to +X, a little upward because the mouth is wider.
	var turn := Basis(Vector3.BACK, lean - PI / 2.0)
	var at := BUCKET + Vector3(0, BASE / cos(lean), 0)
	for part in SIDES:
		var rings: Array[PackedVector3Array] = []
		for step: Array in [[BASE, 0.0], [MOUTH, LONG]]:
			var ring := PackedVector3Array()
			for s in 3:
				var a := -TAU * (part + s / 2.0) / SIDES
				ring.append(Vector3(cos(a) * step[0], step[1], sin(a) * step[0]))
			rings.append(ring)
		_put(k, Toon.loft(rings, red if part % 2 else white, true), at, turn)
	_put(k, Toon.lathe(PackedVector2Array([Vector2(0.01, 0.0), Vector2(BASE, 0.0)]), white, 32), at, turn)
	var lining := Toon.lathe(PackedVector2Array([Vector2(MOUTH - 0.03, LONG), Vector2(BASE - 0.03, 0.05), Vector2(0.01, 0.05)]), inside, 32)
	_put(k, lining, at, turn)
	var hull := k.shell(lining)
	hull.reparent(_table, false)
	_put(k, Toon.lathe(PackedVector2Array([Vector2(MOUTH - 0.02, LONG - 0.08), Vector2(MOUTH + 0.05, LONG - 0.05), Vector2(MOUTH + 0.06, LONG + 0.03), Vector2(MOUTH - 0.05, LONG + 0.05), Vector2(MOUTH - 0.05, LONG - 0.05)]), gold, 32), at, turn)
	# Heaped inside, and spilled out in front.
	var luck := RandomNumberGenerator.new()
	luck.seed = 12
	var spots := []
	for i in 24:
		var x := luck.randf_range(0.5, LONG - 0.4)
		var wide := lerpf(BASE, MOUTH, x / LONG) * 0.62
		var z := luck.randf_range(-wide, wide)
		spots.append(BUCKET + Vector3(x, 0.03 + 0.34 * z * z + 0.24 * (i % 4) * (1.0 - x / LONG), z))
	for i in 11:
		var out := luck.randf_range(0.25, 2.6)
		spots.append(BUCKET + Vector3(LONG + out, 0.0, luck.randf_range(-0.6, 0.6) * (0.8 + out * 0.75)))
	_scatter(spots, true, _table)


# --- Coffee ---------------------------------------------------------------

func _leave(player: Player) -> void:
	if _swims:
		_swims = false
		player.mire = 0.0


func _mug(dt: float, player: Player, sfx: Sfx) -> void:
	if cleared():
		_leave(player)
		return
	var k := Kitchen.K
	for h in player.hands:
		if h.climbing == null or not h.climbing.has_meta("mug") or player.head().y < (MUG.y + RIM) * k + 0.25:
			continue
		if h.climbing.get_meta("mug") == "handle":
			if player._hop((MUG + Vector3(0.1, COFFEE + 0.03, 0)) * k - Vector3(0, minf(DEEP, 1.2 * k), 0)):
				sfx.play("squelch", player.global_position, 2.0, 0.7)
				player.sound("splash", player.global_position, 0.4)
				_tell(player, "in" if hot < 0.05 else "hot", "Over the rim, into cold coffee. Cup a hand to your mouth to drink. The spoon leads out." if hot < 0.05
					else "It is still HOT! Get to the spoon!")
			return
		player._hop((MUG + Vector3(0, 0.02, 1.75)) * k)
		return
	var p := player.global_position
	if not in_coffee(p):
		_leave(player)
		var gap := (p / k - MUG) * Vector3(1, 0, 1)
		if gap.length() < 2.4 and p.y > (MUG.y - 0.2) * k:
			_tell(player, "smell", "Coffee. It clears your head. You could climb the handle.")
		return
	_swims = true
	player.mire = maxf(player.mire, 0.55)
	player.velocity.y = maxf(player.velocity.y, -3.0)
	var drinks := Input.is_key_pressed(KEY_E) if player.flat else player.hands.any(func(h: Hand) -> bool:
		return h.item == null and h.climbing == null and h.global_position.distance_to(player.head() - Vector3(0, 0.08, 0)) < 0.17)
	_sip = _sip + dt if drinks else 0.0
	if _sip < 0.7:
		return
	_sip = -2.5
	if hot > 0.05:
		player.health.damage(BodyHealth.Part.HEAD, 6.0, "hot coffee")
		player.hinted.emit("It burns all the way down!")
		return
	if sips <= 0:
		player.hinted.emit("No more. Your heart is racing already.")
		return
	sips -= 1
	sfx.play("pop", player.head(), -4.0, 0.6)
	player.health.stamina = minf(player.health.max_stamina(), player.health.stamina + 60.0)
	player.needs.level.energy = minf(100.0, player.needs.level.energy + 15.0)
	player.needs.level.water = minf(100.0, player.needs.level.water + 6.0)
	player.hinted.emit("Cold and bitter. You are wide awake.")


func _show() -> void:
	for i in _steam.size():
		var up := fmod(_clock * 0.16 + i / float(_steam.size()), 1.0)
		var m := _steam[i]
		m.visible = hot > 0.05
		m.position = MUG * Kitchen.K + Vector3(0.35 * sin(_clock * 0.7 + i * 2.0) + 0.7 * (i - 1), COFFEE + 0.2 + up * 2.4, 0.3 * cos(i * 2.0)) * Vector3(1, Kitchen.K, 1)
		m.rotation.y = i * 1.1 + _clock * 0.2
		m.scale = Vector3.ONE * Kitchen.K * sin(up * PI) * maxf(hot, 0.3) + Vector3.ONE * 0.001


func _build_mug(k: Kitchen) -> void:
	var glaze := Living._paint(Color("7cc6b8"))
	var cream := Living._paint(Color("fff8ea"))
	var clay := Living._paint(Color("d9b48c"))
	var dark := Living._paint(Color("4a2a35"))
	var pink := Living._paint(Color("ff9eb5"))
	var dark_brown := Living._paint(Color("5a2f22"))
	var body := _turned(PackedVector2Array([Vector2(0.01, 0.05), Vector2(0.62, 0.05), Vector2(0.68, 0.0), Vector2(0.76, 0.04), Vector2(0.86, 0.2), Vector2(WIDE, 0.6),
		Vector2(WIDE, RIM - 0.06), Vector2(WIDE - 0.03, RIM), Vector2(WIDE - 0.09, RIM), Vector2(WIDE - 0.12, RIM - 0.06), Vector2(WIDE - 0.12, 0.6), Vector2(0.6, 0.18), Vector2(0.01, 0.16)]), glaze)
	_put(k, body, MUG)
	k.shell(body).reparent(_table, false)
	_put(k, _turned(PackedVector2Array([Vector2(WIDE + 0.004, RIM - 0.2), Vector2(WIDE + 0.012, RIM - 0.17), Vector2(WIDE + 0.012, RIM - 0.08), Vector2(WIDE - 0.02, RIM + 0.012), Vector2(WIDE - 0.1, RIM + 0.012), Vector2(WIDE - 0.125, RIM - 0.05)]), cream), MUG)
	# A handle like an ear.
	var ear := PackedVector3Array()
	for i in 11:
		var a := lerpf(1.35, -1.35, i / 10.0)
		ear.append(Vector3(WIDE - 0.12 + 0.62 * cos(a), 1.02 + 0.58 * sin(a), 0))
	_put(k, Toon.cord(ear, 0.13, glaze, 12), MUG)
	# Bare clay shows where the rim is chipped, and a crack runs down from there.
	var way := Vector3(sin(CHIP), 0, cos(CHIP))
	var clay_bit := Toon.ball(0.1, clay)
	clay_bit.basis = Basis(Vector3.UP, CHIP) * Basis.from_scale(Vector3(1.9, 0.35, 0.62))
	_put(k, clay_bit, MUG + way * (WIDE - 0.06) + Vector3(0, RIM - 0.17, 0))
	var crack := PackedVector3Array()
	for i in 5:
		crack.append(way.rotated(Vector3.UP, 0.05 * (i % 2)) * (WIDE + 0.004) + Vector3(0, 1.82 - 0.12 * i, 0))
	_put(k, Toon.cord(crack, 0.012, dark, 4), MUG)
	# A sleepy cat is printed on it.
	var layer := [0]  # each lies on top of the last one
	var on := func(angle: float, y: float, size: Vector2, paint: Material, tilt := 0.0) -> void:
		_put(k, _printed(angle, y, size, tilt, paint, 0.004 + 0.006 * layer[0]), MUG)
		layer[0] += 1
	on.call(-0.35, 0.98, Vector2(0.36, 0.3), cream)
	for side: float in [-1.0, 1.0]:
		on.call(-0.35 + side * 0.27, 1.26, Vector2(0.1, 0.15), cream, -side * 0.35)
		on.call(-0.35 + side * 0.17, 1.02, Vector2(0.075, 0.018), dark, -side * 0.25)
		on.call(-0.35 + side * 0.25, 0.9, Vector2(0.06, 0.04), pink)
	on.call(-0.35, 0.93, Vector2(0.028, 0.02), dark)
	# What it held yesterday left a ring on the table, and one drop ran down.
	_put(k, Toon.lathe(PackedVector2Array([Vector2(0.86, 0.012), Vector2(0.72, 0.012)]), dark_brown, 32), MUG + Vector3(1.0, 0.0, 1.35))
	on.call(0.25, 1.5, Vector2(0.03, 0.34), dark)
	on.call(0.25, 1.17, Vector2(0.045, 0.06), dark)
	# Coffee with a ring of foam, and a spoon.
	_put(k, Toon.cylinder(WIDE - 0.13, 0.02, dark_brown), MUG + Vector3(0, COFFEE, 0))
	_put(k, Toon.lathe(PackedVector2Array([Vector2(WIDE - 0.12, COFFEE + 0.013), Vector2(WIDE - 0.2, COFFEE + 0.013)]), clay, 32), MUG)
	for i in 5:
		var bubble := Toon.ball(0.05 + 0.02 * (i % 3), clay)
		bubble.scale.y = 0.5
		_put(k, bubble, MUG + Vector3(0.5 * cos(i * 1.1 + 2.0), COFFEE + 0.01, 0.5 * sin(i * 1.1 + 2.0)))
	var steel := Living._metal(Color("dbe4f0"))
	_put(k, Toon.cord(PackedVector3Array([Vector3(0.35, 0.3, 0), Vector3(-0.1, 1.05, 0), Vector3(-0.78, 2.12, 0), Vector3(-1.15, 2.75, 0), Vector3(-1.25, 3.0, 0)]), 0.07, steel, 10), MUG)
	var end := Toon.ball(0.15, steel)
	end.basis = Basis(Vector3.BACK, 0.45) * Basis.from_scale(Vector3(0.5, 2.0, 1.2))
	_put(k, end, MUG + Vector3(-1.27, 3.08, 0))
	_climb(k, "handle", MUG + Vector3(HANDLE - 0.12, 1.05, 0), Vector3(0.42, 1.9, 0.5))
	_climb(k, "spoon", MUG + Vector3(-0.5, 1.85, 0), Vector3(0.5, 1.3, 0.5))
	# Under the surface, for your feet.
	var bed := StaticBody3D.new()
	bed.collision_mask = 0
	var shape := CollisionShape3D.new()
	var round_ := CylinderShape3D.new()
	round_.radius = (WIDE - 0.13) * Kitchen.K
	round_.height = 0.3 * Kitchen.K
	shape.shape = round_
	bed.add_child(shape)
	bed.position = (MUG + Vector3(0, COFFEE - 0.15, 0)) * Kitchen.K - Vector3(0, minf(DEEP, 1.2 * Kitchen.K), 0)
	_table.add_child(bed)


## Turned on a wheel, but for the chip in its rim.
static func _turned(profile: PackedVector2Array, paint: Material) -> MeshInstance3D:
	var rings: Array[PackedVector3Array] = []
	for p in profile:
		var ring := Toon.circle(p.x, p.y, 36)
		if p.y > RIM - 0.15:
			for i in ring.size():
				var off := absf(angle_difference(atan2(ring[i].x, ring[i].z), CHIP))
				ring[i].y -= 0.15 * smoothstep(0.27, 0.1, off)
		rings.append(ring)
	return Toon.loft(rings, paint)


## An oval that lies flat on the round side of the mug.
static func _printed(angle: float, y: float, size: Vector2, tilt: float, paint: Material, off: float) -> MeshInstance3D:
	var rings: Array[PackedVector3Array] = []
	for share: float in [1.0, 0.6, 0.02]:
		var ring := PackedVector3Array()
		for i in 18:
			var a := TAU * i / 18.0
			var at := (Vector2(cos(a), sin(a)) * size * share).rotated(tilt)
			var turned := angle + at.x / WIDE
			ring.append(Vector3(sin(turned) * (WIDE + off), y + at.y, cos(turned) * (WIDE + off)))
		rings.append(ring)
	return Toon.loft(rings, paint)


func _climb(k: Kitchen, what: String, at: Vector3, size: Vector3) -> void:
	var body := k.block((at - Vector3(0, size.y / 2.0, 0)) * Kitchen.K, size * Kitchen.K, null, Layers.CLIMB)
	body.set_meta("mug", what)
	body.set_meta("hangs", true)
	body.set_meta("layer", Layers.CLIMB)
	body.reparent(_table, false)


# --- Building -------------------------------------------------------------

func _put(k: Kitchen, m: MeshInstance3D, at: Vector3, turn := Basis.IDENTITY) -> void:
	k.deco(m, at)
	m.basis = turn * m.basis
	m.reparent(_table, false)


## Everything on the table hangs below `table`, so that it goes when she clears it.
func build(k: Kitchen, table: Node3D) -> void:
	_table = table
	_bucket(k)
	_build_mug(k)
	# Popcorn that never reached her mouth.
	var spots := []
	for i in 12:
		spots.append(Vector3(66 + 13.0 * fposmod(i * 0.618, 1.0), 0.0, 70.5 + 7.0 * fposmod(i * 0.755, 1.0)))
	_scatter(spots, false, self)
	var mist := StandardMaterial3D.new()
	mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.cull_mode = BaseMaterial3D.CULL_DISABLED
	mist.albedo_color = Color(1, 1, 1, 0.22)
	for i in 3:
		var rings: Array[PackedVector3Array] = []
		for n in 9:
			var t := n / 8.0
			var x := 0.14 * sin(t * 5.0 + i)
			var w := 0.09 * sin(PI * clampf(t, 0.02, 0.98))
			rings.append(PackedVector3Array([Vector3(x - w, t * 0.9, 0), Vector3(x + w, t * 0.9, 0.02)]))
		var wisp := Toon.loft(rings, mist, true)
		_steam.append(wisp)
		add_child(wisp)
