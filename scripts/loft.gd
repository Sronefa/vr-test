class_name Loft
extends Node3D
## What makes the attic of the dollhouse hard: a pair of her worst socks, at the size they
## are for her, stuffed in up to the rafters. You haul the cloth aside by hand to get at what
## lies below. Then there is honey on the boards, and the hatch with a rope that you come and
## go by. A child of Dollhouse, in its metres. What lies below the heap is run by Console.
##
## Each sock is a sheet of folded cloth. `Sheet` keeps how far every bit of it has been
## dragged, shaders/cloth.gdshader draws it that way and lets it give way around your body.

const FLOOR := Dollhouse.ATTIC
const HATCH := Rect2(1.45, -0.35, 0.9, 0.9)  # x and z
const ROPE := Vector3(1.9, 0.0, 0.1)
const ROPE_ENDS := Vector2(0.45, FLOOR + 1.95)
const COMPUTER := Vector3(-1.45, FLOOR + 0.22, 0.62)  # deep in her socks
## Middle and half size of each puddle. Between them there is a way, if you look for it.
const HONEY := [[Vector2(0.7, 0.55), Vector2(0.5, 0.7)], [Vector2(0.2, -0.75), Vector2(0.5, 0.5)]]
const BARE := 0.3  # metres of cloth on something that still let you get at it
const DRAG := 0.95  # metres a second, at most
const EFFORT := 5.0  # stamina a second
const SINK := 3.2  # seconds in the honey until it holds you
const WIPED := 6.0  # seconds until the honey has worn off your feet
const FAINT := 2.0  # up here you pass out this much sooner, once your mind is gone
const LEG := Vector3(1.5, FLOOR + 0.3, -1.3)  # the open end of the sock leg by the hatch
const HAUL := 3.4  # metres of pulling until it hangs down to your bedroom
const LONG := 5.3  # metres of it then

var heap: Array[Sheet] = []  # the lower sock, and the one on top
var hang := 0.0  # how far the sock leg hangs down the hatch
var bolted := false
var shut_for := 0  # of her visits, because she found you up here
var stir := 0.0  # 1 when you have just moved the cloth
var _held_by: Array[Dictionary] = [{}, {}]  # what each hand has hold of: sheet, rest and at
var prizes := {}  # what you came for, in there, by name
var _leg: MeshInstance3D
var _tail: MeshInstance3D
var _knit := Cloth.paint(Cloth.Mode.SHEET)
var _pieces: Array[Dictionary] = []  # of these, as Cloth knows them
var _shown := -1.0
var _lid := Node3D.new()
var _line: MeshInstance3D
var _lid_body: StaticBody3D
var _rope_body: StaticBody3D
var _rising := true  # you came from below, so you want to get off at the top
var _sunk := 0.0
var _held := false  # by the honey
var _told := {}


## One sock, squashed flat and folded over itself until it fits.
class Sheet:
	const AREA := Rect2(-3.15, -2.2, 4.6, 4.4)  # x and z, of the field
	const CELLS := Vector2i(20, 16)
	const REACH := 1.5  # metres around your fist that come along
	const FAR := 2.0  # metres that any of it can be dragged
	const FRONT := 1.35  # x it can't be dragged past, or it would hang in the hatch
	var top := false
	var node: MeshInstance3D
	var paint := Cloth.paint(Cloth.Mode.SHEET)
	var drift := PackedVector2Array()  # by how much each cell has moved
	var thin := PackedFloat32Array()  # unfolded and stretched, or bunched up
	var below: Sheet
	var _image := Image.create_empty(CELLS.x, CELLS.y, false, Image.FORMAT_RGBAH)
	var _field: ImageTexture
	var _bunch := PackedFloat32Array()

	func _init(on_top: bool, under: Sheet) -> void:
		top = on_top
		below = under
		drift.resize(CELLS.x * CELLS.y)
		thin.resize(CELLS.x * CELLS.y)
		_bunch.resize(CELLS.x * CELLS.y)
		_field = ImageTexture.create_from_image(_image)
		paint.set_shader_parameter("moved", _field)
		paint.set_shader_parameter("area", Vector4(AREA.position.x, AREA.position.y, AREA.size.x, AREA.size.y))
		paint.set_shader_parameter("cells", Vector2(CELLS))
		paint.set_shader_parameter("moves", true)
		paint.set_shader_parameter("steep", true)
		_weave()
		settle()

	func settle() -> void:
		drift.fill(Vector2.ZERO)
		thin.fill(1.0)
		show()

	static func rest_of(i: int, j: int) -> Vector2:
		return AREA.position + AREA.size * Vector2(i, j) / Vector2(CELLS - Vector2i.ONE)

	## Where it ends towards the hatch: round toes on one, the straight opening on the other.
	func front(z: float) -> float:
		var v := absf(z) / 2.2
		return 0.0 - 0.9 * pow(v, 3.0) if top else -0.3 + 0.1 * sin(z * 2.3)

	## How thick it lies at `at` as she left it, folds and all.
	func rest_height(at: Vector2) -> float:
		var gap := front(at.y) - at.x
		if gap <= 0.0 or absf(at.y) >= 2.2 or at.x < AREA.position.x - 0.01:
			return 0.0
		var rise := smoothstep(0.0, 2.2, gap)
		var turn := at.x * (3.1 if top else 3.7) + 0.55 * sin(at.y * 1.4 + (0.0 if top else 2.0))
		var fold := pow(0.5 + 0.5 * sin(turn), 1.7)
		var small := 0.5 + 0.5 * sin(at.y * 4.2 + 1.8 * sin(at.x * 2.0) + (0.0 if top else 1.0))
		var high := (0.3 + 0.38 * rise if top else 0.24 + 0.3 * rise) + (0.13 + 0.17 * rise) * fold + 0.07 * small
		# Rounded where the cloth turns over at the edge, and lower under the eaves.
		high *= sqrt(clampf(gap / 0.35, 0.0, 1.0)) * (1.0 - 0.6 * smoothstep(1.0, 2.1, absf(at.y)))
		return high

	func _sample(at: Vector2) -> Vector3:
		var p := ((at - AREA.position) / AREA.size * Vector2(CELLS - Vector2i.ONE)).clamp(Vector2.ZERO, Vector2(CELLS - Vector2i.ONE) - Vector2.ONE * 0.001)
		var i := int(p.x)
		var j := int(p.y)
		var f := p - Vector2(i, j)
		var n := j * CELLS.x + i
		var d := drift[n].lerp(drift[n + 1], f.x).lerp(drift[n + CELLS.x].lerp(drift[n + CELLS.x + 1], f.x), f.y)
		return Vector3(d.x, d.y, lerpf(lerpf(thin[n], thin[n + 1], f.x), lerpf(thin[n + CELLS.x], thin[n + CELLS.x + 1], f.x), f.y))

	## Which bit of the sock lies at `at` now.
	func bit_at(at: Vector2) -> Vector2:
		var out := at
		for i in 4:
			var s := _sample(out)
			out = out.lerp(at - Vector2(s.x, s.y), 0.8)
		return out

	func height_at(at: Vector2) -> float:
		var bit := bit_at(at)
		return rest_height(bit) * _sample(bit).z

	## The cloth around `bit` follows your fist. What sticks in the honey stays.
	func drag(bit: Vector2, by: Vector2, sticks: Callable) -> void:
		for j in CELLS.y:
			for i in CELLS.x:
				var rest := rest_of(i, j)
				var away := rest.distance_to(bit)
				if away >= REACH:
					continue
				var n := j * CELLS.x + i
				var now := rest + drift[n]
				var with := 1.0 - smoothstep(0.35, REACH, away)
				if sticks.call(now):
					with *= 0.55
				var next := now + by * with
				next = Vector2(clampf(next.x, AREA.position.x, maxf(now.x, FRONT)), clampf(next.y, -2.2, 2.2))
				drift[n] = (next - rest).limit_length(FAR)

	func show() -> void:
		_gather()
		_lay()

	## Where it is pulled apart the folds come out and it lies thin. Where it is pushed
	## together it bunches up.
	func _gather() -> void:
		var w := CELLS.x
		var step := AREA.size / Vector2(CELLS - Vector2i.ONE)
		for j in CELLS.y:
			var c := maxi(j - 1, 0) * w
			var d := mini(j + 1, CELLS.y - 1) * w
			var deep := step.y * (d - c) / w
			for i in w:
				var a := maxi(i - 1, 0)
				var b := mini(i + 1, w - 1)
				var dx := (drift[j * w + b] - drift[j * w + a]) / (step.x * (b - a))
				var dz := (drift[d + i] - drift[c + i]) / deep
				var spread := maxf(0.4, (1.0 + dx.x) * (1.0 + dz.y) - dx.y * dz.x)
				_bunch[j * w + i] = minf(1.25, 1.0 / (spread * spread) if spread > 1.0 else 1.0 / spread)

	## Tells the shader. Yarn is stiff, so it never stands up in a point.
	func _lay() -> void:
		var w := CELLS.x
		var step := AREA.size / Vector2(CELLS - Vector2i.ONE)
		for j in CELLS.y:
			var c := maxi(j - 1, 0) * w
			var d := mini(j + 1, CELLS.y - 1) * w
			for i in w:
				var n := j * w + i
				var beside := (_bunch[j * w + maxi(i - 1, 0)] + _bunch[j * w + mini(i + 1, w - 1)] + _bunch[c + i] + _bunch[d + i]) / 4.0
				thin[n] = lerpf(minf(_bunch[n], beside), beside, 0.3)
				var lies := 0.0
				if below != null:
					# A guess at which bit lies there is good enough to rest on.
					var at := AREA.position + step * Vector2(i, j) + drift[n]
					var under := below._sample(at)
					under = below._sample(at - Vector2(under.x, under.y))
					lies = minf(0.6, below.rest_height(at - Vector2(under.x, under.y)) * under.z)
				_image.set_pixel(i, j, Color(drift[n].x, drift[n].y, thin[n], lies))
		_field.update(_image)

	func _weave() -> void:
		var st := Cloth.begin()
		var points := []
		for i in 61:
			var row := []
			for j in 57:
				var z := -2.13 + 4.26 * j / 56.0
				var u := i / 60.0
				var x := lerpf(AREA.position.x, front(z), 1.0 - (1.0 - u) * (1.0 - u) * 0.35 - (1.0 - u) * 0.65)
				var at := Vector2(x, z)
				var gap := front(z) - x
				row.append(Cloth.knot(Vector3(x, FLOOR + 0.02 + rest_height(at), z), Vector2(gap * 1.5, z), Vector2(0.05 if top else 0.02, 0), Color(_dye(at, gap), 0.0)))
			points.append(row)
		Cloth.weave(st, points, true)
		node = Cloth.finish(st, paint)
		if not top:
			paint.set_shader_parameter("bands", Vector4(0.7, 1.5, 2.1, 2.9))
			paint.set_shader_parameter("band_color", Smells.KNIT_STRIPE)

	## The toes of one, pink below the dirt, and the leg of the other.
	func _dye(at: Vector2, gap: float) -> Color:
		var c := Smells.KNIT.lerp(Smells.KNIT_STRIPE, smoothstep(2.4, 2.2, gap) if top else 0.0)
		c = c.lerp(Smells.GRIME, 0.3 + 0.12 * sin(at.x * 3.0 + at.y * 2.0))
		if top:
			# Where her toes and the ball of her foot were.
			for i in 5:
				var toe := Vector2(-0.75 - 0.09 * (i - 1.0) * (i - 1.0), -1.5 + 0.74 * i)
				c = c.lerp(Color("57493f"), 0.75 * smoothstep(1.15, 0.75, ((at - toe) / Vector2(0.4, 0.42 - 0.035 * i)).length()))
			c = c.lerp(Color("65564a"), 0.6 * smoothstep(1.2, 0.7, ((at - Vector2(-2.3, -0.2)) / Vector2(0.75, 1.8)).length()))
		return c


func _ready() -> void:
	heap.append(Sheet.new(false, null))
	heap.append(Sheet.new(true, heap[0]))
	for s in heap:
		add_child(s.node)
	_build_leg()
	_build_honey()
	_build_hatch()
	settle()


## Cloth has to know what of it is up here.
func soften(cloth: Cloth) -> void:
	for part: Array in [[heap[0].paint, heap[0].node], [heap[1].paint, heap[1].node], [_knit, _leg]]:
		cloth.add(part[0], part[1].mesh.get_aabb())
		_pieces.append(cloth.pieces.back())
		_pieces.back().here = _pieces.back().box
		_pieces.back().asleep = true


## The house can move, and from below nobody pushes at the cloth.
func _process(_dt: float) -> void:
	for p in _pieces:
		p.box = AABB(p.here.position + global_position, p.here.size)
		p.material.set_shader_parameter("level", global_position.y + FLOOR)


## As she left it.
func settle() -> void:
	for s in heap:
		s.settle()
	_held_by = [{}, {}]
	hang = 0.0
	_show_leg()
	stir = 0.0


## A new run.
func reset() -> void:
	settle()
	shut_for = 0
	_told.clear()
	bolt(false)


func bolt(on: bool) -> void:
	bolted = on
	if on and hang > 0.0:
		hang = 0.0
		_show_leg()
	_lid.rotation.z = 0.0 if on else -1.9
	_line.visible = not on
	if is_instance_valid(_lid_body):
		_lid_body.collision_layer = Layers.WORLD | Layers.HOUSE if on else 0
	if is_instance_valid(_rope_body):
		_rope_body.collision_layer = 0 if on else Layers.CLIMB


## `whole`, x and z, in four pieces that leave the hatch open.
static func around_hatch(whole: Rect2) -> Array[Rect2]:
	var a := HATCH.position
	var b := HATCH.end
	return [Rect2(whole.position, Vector2(a.x - whole.position.x, whole.size.y)), Rect2(b.x, whole.position.y, whole.end.x - b.x, whole.size.y),
		Rect2(a.x, whole.position.y, HATCH.size.x, a.y - whole.position.y), Rect2(a.x, b.y, HATCH.size.x, whole.end.y - b.y)]


func wall_in(c: Captivity) -> void:
	var at := global_position
	for part in around_hatch(Rect2(-3.4, -2.4, 6.8, 4.8)):
		c._wall(at + Vector3(part.get_center().x, FLOOR - 0.15, part.get_center().y), Vector3(part.size.x, 0.3, part.size.y))
	var mid := HATCH.get_center()
	_lid_body = c._wall(at + Vector3(mid.x, FLOOR - 0.15, mid.y), Vector3(HATCH.size.x, 0.3, HATCH.size.y))
	_rope_body = c._wall(at + Vector3(ROPE.x, (ROPE_ENDS.x + ROPE_ENDS.y) / 2.0, ROPE.z), Vector3(0.1, ROPE_ENDS.y - ROPE_ENDS.x, 0.1))
	_rope_body.set_meta("hangs", true)
	bolt(bolted)


# --- While you are alone --------------------------------------------------

func tick(c: Captivity, game: Node3D, dt: float) -> void:
	var p: Player = game.player
	stir = maxf(0.0, stir - dt / 3.0)
	var at := p.global_position - global_position
	var up := at.y > FLOOR - 0.5
	for piece in _pieces:
		piece.asleep = not up or c.place not in ["dollhouse", "attic"]
	p.burrow = 0.0
	if c.act != "" or c.place not in ["dollhouse", "attic"]:
		_held_by = [{}, {}]
		_clean_feet(p)
		return
	_guide_rope(p, at)
	_wade(p, game, at, up, dt)
	if up:
		p.burrow = clampf(depth(Vector2(at.x, at.z)) / 0.8, 0.0, 1.0)
		_drag(p, game, dt)
		if p.mind.broken and p.mind.smell > Mind.SAFE:
			p.mind.broken_for += FAINT * dt
	elif not bolted and not _told.has("rope"):
		_told.rope = true
		game.hint("A rope hangs from a hatch in the ceiling.\nIt stinks up there.", 5.0)


## On the way up the rope has an upper end where you step off. On the way down it has none,
## or you would be back on the boards at once.
func _guide_rope(p: Player, at: Vector3) -> void:
	if not is_instance_valid(_rope_body):
		return
	if p.is_on_floor() or at.y < FLOOR - 2.4:
		_rising = at.y < FLOOR - 0.5
	if _rising:
		_rope_body.set_meta("mantle", global_position.y + FLOOR)
		_rope_body.set_meta("inward", Vector3(-0.6, 0, -0.35))
	elif _rope_body.has_meta("mantle"):
		_rope_body.remove_meta("mantle")


## Metres of sock on the boards at `at`.
func depth(at: Vector2) -> float:
	return heap[0].height_at(at) + heap[1].height_at(at)


func _prize_near(at: Vector3) -> Item:
	var best: Item = null
	for i: Variant in prizes.values():
		if is_instance_valid(i) and not i.is_queued_for_deletion() and i.freeze and i.holder == null and i.global_position.distance_to(at) < 0.6 \
				and (best == null or i.global_position.distance_to(at) < best.global_position.distance_to(at)):
			best = i
	return best


## Take a fistful of cloth and walk: it comes along, slowly. The stench is at its worst then.
func _drag(p: Player, game: Node3D, dt: float) -> void:
	for h in p.hands:
		var mine := _held_by[h.index]
		if not h.gripping or h.item != null or h.climbing != null or p.prone or p.health.stamina <= 0.0:
			if not mine.is_empty() and mine.has("sheet"):
				_let_lie(mine.sheet)
			_held_by[h.index] = {}
			continue
		var there := h.global_position - global_position
		var at := Vector2(there.x, there.z)
		if mine.is_empty():
			# You feel around for it in the dark, so your hand prefers it to the cloth.
			var prize := _prize_near(h.global_position)
			if prize != null:
				prize.grab(h)
				h.item = prize
				h.buzz(0.8, 0.15)
				game.sfx.play("joint", h.global_position, -2.0, 0.8)
				continue
			if hang < 1.0 and not bolted and there.distance_to(_leg_end()) < 0.6:
				_held_by[h.index] = {leg = true}
				_grabbed(h, game)
			else:
				var on := heap[0].height_at(at)
				var over := heap[1].height_at(at)
				if on + over > 0.12 and there.y < FLOOR + on + over + 0.3:
					var sheet := heap[1] if over > 0.1 else heap[0]
					_held_by[h.index] = {sheet = sheet, bit = sheet.bit_at(at), at = at, moved = Vector2.ZERO, wait = 0.0, step = 0}
					_grabbed(h, game)
			continue
		if mine.has("leg"):
			_haul(p, h, game, dt)
			continue
		var next: Vector2 = (mine.at as Vector2).move_toward(at, DRAG * dt)
		var by: Vector2 = next - mine.at
		mine.at = next
		mine.moved += by
		mine.wait -= dt
		if by.length() > 0.1 * dt:
			_work(p, h, game, dt)
		# A few times a second is enough, and spread over three frames: this is the costly part.
		if mine.step == 1:
			mine.sheet._gather()
			mine.step = 2
		elif mine.step == 2:
			mine.sheet._lay()
			mine.step = 0
		elif mine.moved.length() > 0.03 and mine.wait <= 0.0:
			mine.wait = 0.06
			mine.sheet.drag(mine.bit, mine.moved, func(v: Vector2) -> bool: return _puddle(v) >= 0)
			mine.moved = Vector2.ZERO
			mine.step = 1


## The sock on top sinks onto the one below it.
func _let_lie(sheet: Sheet) -> void:
	sheet.show()
	if not sheet.top:
		heap[1].show()


func _grabbed(h: Hand, game: Node3D) -> void:
	h.buzz(0.4, 0.06)
	game.sfx.play("cloth", h.global_position, 0.0, 0.8)
	if not _told.has("sock"):
		_told.sock = true
		game.hint("One of her socks. It fills the whole attic.\nHaul it aside, or just walk in below it.", 4.0)


func _work(p: Player, h: Hand, game: Node3D, dt: float) -> void:
	p.health.use_stamina(EFFORT * dt)
	stir = minf(1.0, stir + dt * 1.5)
	h.buzz(0.15, 0.03)
	if randf() < dt * 2.5:
		game.sfx.play("rustle", h.global_position, -4.0, 0.7)


## The leg of the lower sock lies by the hatch. Pull, and it slides down through it.
func _haul(p: Player, h: Hand, game: Node3D, dt: float) -> void:
	var pull := minf(h.velocity.length(), 2.0)
	if p.flat:
		pull = 1.2
	if pull < 0.15 or hang >= 1.0:
		return
	_work(p, h, game, dt)
	hang = minf(1.0, hang + pull * dt / HAUL)
	if absf(hang - _shown) > 0.03 or hang >= 1.0:
		_show_leg()
	if hang >= 1.0:
		_held_by[h.index] = {}
		game.sfx.play("cloth", global_position + ROPE, 4.0, 0.6)
		game.hint("The sock hangs down into your bedroom.\nWhat falls on it lands softly.", 5.0)


func _leg_end() -> Vector3:
	return _tail_at(hang * LONG) if hang > 0.0 and hang * LONG < 1.5 else LEG if hang <= 0.0 else Vector3(1.9, FLOOR + 0.2, -0.3)


## Along the sock leg as it slides out: over the boards, over the edge and down.
static func _tail_at(along: float) -> Vector3:
	const ROUND := 0.22
	var lip := Vector3(1.9, FLOOR + 0.24, -0.2)
	var first := LEG.distance_to(lip)
	var foot := first + lip.y - 0.14
	var flat := (lip - LEG) / first
	# Round where it turns down over the edge, and again where it meets the floor.
	if along < first - ROUND:
		return LEG + flat * along
	if along < first + ROUND:
		return _bend(lip - flat * ROUND, lip, lip + Vector3.DOWN * ROUND, (along - first + ROUND) / ROUND / 2.0)
	if along < foot - ROUND:
		return lip + Vector3.DOWN * (along - first)
	var low := Vector3(lip.x, 0.14, lip.z)
	if along < foot + ROUND:
		return _bend(low + Vector3.UP * ROUND, low, low + Vector3.BACK * ROUND, (along - foot + ROUND) / ROUND / 2.0)
	return low + Vector3.BACK * (along - foot)


static func _bend(a: Vector3, b: Vector3, c: Vector3, t: float) -> Vector3:
	return a.lerp(b, t).lerp(b.lerp(c, t), t)


## A sock lies there to catch what falls.
func soft_at(at: Vector3) -> bool:
	return hang >= 1.0 and Vector2(at.x - ROPE.x, at.z - ROPE.z).length() < 1.2


## Next to nothing lies on it any more.
func uncovered(at: Vector3) -> bool:
	return depth(Vector2(at.x, at.z)) < BARE


# --- Honey ----------------------------------------------------------------

func _puddle(at: Vector2) -> int:
	for i in HONEY.size():
		if ((at - HONEY[i][0]) / (HONEY[i][1] as Vector2)).length() < 1.0:
			return i
	return -1


## Honey under your feet, and none of the sock that you may have dragged over it.
func honey_at(at: Vector3) -> bool:
	if absf(at.y - FLOOR) > 0.35 or _puddle(Vector2(at.x, at.z)) < 0:
		return false
	return depth(Vector2(at.x, at.z)) < 0.05


## Every step gets harder, and whoever stays in it is held until they tear loose.
func _wade(p: Player, game: Node3D, at: Vector3, up: bool, dt: float) -> void:
	if up and p.is_on_floor() and honey_at(at):
		if p.mire < 1.0:
			game.sfx.play("squelch", p.global_position, -2.0, 0.6)
			if not _told.has("honey"):
				_told.honey = true
				game.hint("Honey! Get out of it before it holds you.", 4.0)
		p.mire = 1.0
		if p.stuck > 0.0:
			return
		if _held:
			_held = false
			_sunk = -0.8  # loose, for a few steps
		_sunk += dt / SINK
		if _sunk >= 1.0:
			_held = true
			p.stuck = 1.0
			game.sfx.play("squelch", p.global_position, 2.0, 0.5)
			game.hint("Stuck in the honey! Yank your arms to tear loose.", 4.0)
		return
	if _held:
		_clean_feet(p)
	_sunk = maxf(0.0, _sunk - dt)
	p.mire = maxf(0.0, p.mire - dt / WIPED)


func _clean_feet(p: Player) -> void:
	p.mire = 0.0
	_sunk = 0.0
	if _held:
		_held = false
		p.stuck = 0.0


# --- Smell ----------------------------------------------------------------

## The worst place in the house. The computer stands right in the middle of it.
func smell(pos: Vector3) -> Dictionary:
	var at := pos - global_position
	if at.y < FLOOR:
		var tail := Vector3(1.9, clampf(at.y, 0.1, FLOOR), -0.2)
		var there := 0.5 * clampf(1.0 - (at.distance_to(tail) - 0.5) / 1.5, 0.0, 1.0) if hang > 0.6 else 0.0
		return {strength = there, from = global_position + tail if there > 0.0 else Vector3.INF}
	var from := Vector3(minf(at.x, -0.4), FLOOR + 0.4, clampf(at.z, -1.2, 1.2))
	var strong := clampf(1.0 - (Vector2(at.x - from.x, at.z - from.z).length() - 0.3) / 1.8, 0.0, 1.0)
	return {strength = minf(1.0, strong + 0.3 * stir) if strong > 0.0 else 0.0, from = global_position + from + Vector3(-0.9, 0, 0)}


# --- Building -------------------------------------------------------------

func _add(m: MeshInstance3D, at: Vector3, into: Node3D = null) -> MeshInstance3D:
	m.position = at
	(into if into != null else self).add_child(m)
	return m


## The leg of the lower sock, bunched up below the eaves with its opening by the hatch.
func _build_leg() -> void:
	var st := Cloth.begin()
	var points := []
	for i in 41:
		var t := i / 40.0
		var row := []
		for j in 25:
			var a := PI * j / 24.0
			var x := lerpf(-0.9, LEG.x, t)
			var pleat := 0.5 + 0.5 * sin(x * 7.0 + 0.7 * sin(a * 3.0))
			var r := 0.52 + 0.14 * pleat + 0.05 * sin(a * 9.0 + x * 2.0)
			row.append(Cloth.knot(Vector3(x, FLOOR + 0.02 + sin(a) * r * 1.2, -1.75 + cos(a) * r), Vector2((LEG.x - x) * 2.6, a * 1.6), Vector2(0.02, 0),
				Color(Smells.KNIT.lerp(Smells.GRIME, 0.3 + 0.2 * (1.0 - pleat)), 0.0)))
		points.append(row)
	Cloth.weave(st, points)
	_leg = Cloth.finish(st, _knit)
	_knit.set_shader_parameter("bands", Vector4(0.7, 1.5, 2.1, 2.9))
	_knit.set_shader_parameter("band_color", Smells.KNIT_STRIPE)
	add_child(_leg)
	_tail = MeshInstance3D.new()
	_tail.material_override = _knit.duplicate()
	add_child(_tail)


func _show_leg() -> void:
	_shown = hang
	_tail.visible = hang > 0.0
	if hang <= 0.0:
		return
	var st := Cloth.begin()
	var points := []
	var long := hang * LONG
	for i in 37:
		var along := long * i / 36.0
		var at := _tail_at(along)
		var way := _tail_at(along + 0.05) - _tail_at(along - 0.05)
		var out := way.cross(Vector3.RIGHT).normalized() * -1.0
		var row := []
		for j in 17:
			var x := j / 8.0 - 1.0
			var pleat := 0.07 * sin(x * 11.0 + along * 0.8) + 0.03 * sin(along * 5.0 + x * 3.0)
			row.append(Cloth.knot(at + Vector3(x * (0.36 + 0.03 * sin(along * 3.0)), 0, 0) + out * (pleat + 0.05), Vector2(long - along, x * 1.6), Vector2.ZERO,
				Color(Smells.KNIT.lerp(Smells.GRIME, 0.3 - pleat * 2.0), 0.0)))
		points.append(row)
	Cloth.weave(st, points)
	st.index()
	_tail.mesh = st.commit()


func _build_honey() -> void:
	var amber := Toon.mat(Color("ffb02e"))
	var bright := StandardMaterial3D.new()
	bright.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bright.albedo_color = Color("dc9a3c")
	var root := Node3D.new()
	add_child(root)
	for i in HONEY.size():
		var mid: Vector2 = HONEY[i][0]
		var half: Vector2 = HONEY[i][1]
		var pool := Toon.cylinder(1.0, 0.014, amber)
		pool.scale = Vector3(half.x, 1.0, half.y)
		_add(pool, Vector3(mid.x, FLOOR + 0.008, mid.y), root)
		# A wavy rim, and light on it.
		for n in 9:
			var a := TAU * n / 9.0 + i
			_add(Toon.cylinder(0.13 + 0.04 * (n % 3), 0.014, amber), Vector3(mid.x + cos(a) * half.x * 0.8, FLOOR + 0.008, mid.y + sin(a) * half.y * 0.8), root)
		for n in 3:
			var shine := Toon.cylinder(0.05 + 0.025 * n, 0.004, bright)
			shine.scale = Vector3(1.8, 1.0, 0.5)
			_add(shine, Vector3(mid.x - 0.2 + 0.2 * n, FLOOR + 0.018, mid.y - 0.25 + 0.14 * n), root)
	# The pot it ran out of, on its side by the wall.
	var pot := Node3D.new()
	pot.position = Vector3(-0.35, FLOOR + 0.2, -1.12)
	pot.rotation = Vector3(0.0, 0.3, PI / 2.0 - 0.1)
	root.add_child(pot)
	_add(Toon.cylinder(0.19, 0.34, Toon.mat(Color("e9b04a"), 0.01)), Vector3.ZERO, pot)
	_add(Toon.cylinder(0.21, 0.05, Toon.mat(Color("fff0d0"), 0.01)), Vector3(0, 0.19, 0), pot)
	_add(Toon.cylinder(0.16, 0.02, amber), Vector3(0, 0.215, 0), pot)
	Toon.fuse(root)


func _build_hatch() -> void:
	var wood := Toon.mat(Color("8a5f45"))
	var a := HATCH.position
	var b := HATCH.end
	var frame := Node3D.new()
	add_child(frame)
	for x: float in [a.x, b.x]:
		_add(Toon.box(Vector3(0.06, 0.2, HATCH.size.y + 0.12), wood), Vector3(x, FLOOR - 0.07, HATCH.get_center().y), frame)
	for z: float in [a.y, b.y]:
		_add(Toon.box(Vector3(HATCH.size.x + 0.12, 0.2, 0.06), wood), Vector3(HATCH.get_center().x, FLOOR - 0.07, z), frame)
	Toon.fuse(frame)
	# The lid hangs on the side by the gable, and leans back when it is open.
	_lid.position = Vector3(b.x, FLOOR, HATCH.get_center().y)
	add_child(_lid)
	_add(Toon.box(Vector3(HATCH.size.x, 0.05, HATCH.size.y), Toon.mat(Color("6e4a38"))), Vector3(-HATCH.size.x / 2.0, -0.02, 0), _lid)
	for z: float in [-0.25, 0.25]:
		_add(Toon.box(Vector3(HATCH.size.x * 0.9, 0.08, 0.08), wood), Vector3(-HATCH.size.x / 2.0, -0.05, z), _lid)
	Toon.fuse(_lid)
	# Red and white baker's twine with knots to hold on to.
	var rope := Toon.cylinder(0.028, ROPE_ENDS.y - ROPE_ENDS.x, Toon.mat(Color("f3e6d8"), 0.004))
	_line = _add(rope, Vector3(ROPE.x, (ROPE_ENDS.x + ROPE_ENDS.y) / 2.0, ROPE.z))
	for i in 11:
		_add(Toon.ball(0.055, Toon.mat(Color("d8485e"), 0.004)), Vector3(0, -rope.mesh.height / 2.0 + 0.03 + 0.42 * i, 0), rope)
