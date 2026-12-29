class_name Kitchen
extends Node3D
## The kitchen, built around a player who is 3 cm tall. Everything
## follows `size_cm`, for players of another size later; the game itself never changes it.
## North is -Z. Furniture is laid out in units of 5 cm of real kitchen, and K
## turns those into player metres. Things sized for the player use metres.

## The one number behind every size in the game: how tall the player is, in cm.
## The player's body, reach and speed stay human, and the world grows around them.
static var size_cm := 3.0
static var K: float:
	get: return 8.55 / size_cm
static var HALF_X: float:
	get: return 40.0 * K
static var HALF_Z: float:
	get: return 30.0 * K
static var COUNTER_TOP: float:
	get: return 18.0 * K
const COUNTER_FRONT := -18.0  # layout units
static var CELL: float:
	get: return 2.0 * K
static var HOME: Vector3:
	get: return Vector3(-HALF_X - 4.5, 0.0, 15.0 * K)
static var DOLLHOUSE: Vector3:
	get: return house_carried if house_carried != Vector3.INF else house_stands(house_at)
## Where the dollhouse can stand, always with its windows to the south, and the clear floor
## beside it where she shows you her feet. In layout units.
const HOUSE_SPOTS := {
	"kitchen": {at = Vector3(-30, 18, -23), lay = Vector3(-10, 0, -12)},
	"bedroom": {at = Vector3(-42.6, Bedroom.STAND, 38.6), lay = Vector3(-12, 0, 47.5)},
	"living": {at = Vector3(73.7, Living.TABLE, 65.4), lay = Vector3(80, 0, 74)},
}
static var house_at := "kitchen"
const ASIDE := Vector3(-13, 0, -8)  # metres: where she pushes it to have its place for something else
static var house_carried := Vector3.INF  # while she has it in her hands
## Clearance under skirting boards and litter: 4 cm in the real kitchen.
static var GAP: float:
	get: return 0.807 * K

const WOOD := Color("d9a066")
const CREAM := Color("fff3dc")
const TEAL := Color("5fb8a8")
const STEEL := Color("c9d3e0")
const PINK := Color("ff9eb5")
const LAMPSHADE := Color("ff8a5c")

## The rooms. The bathroom counts as part of the kitchen.
enum { KITCHEN, BEDROOM, HALL, LIVING }
const NEAR_DOOR := [18.0, 12.0, 12.0]  # you may see past a closed door from here, see _doors()

## Where she likes to stand, and what she faces there, in layout units.
const SPOTS := [
	{pos = Vector3(28, 0, -9), look = Vector3(30, 0, -30), text = "Hmm, what do I feel like..."},
	{pos = Vector3(2, 0, -13), look = Vector3(2, 0, -30), text = "Is this burning?"},
	{pos = Vector3(-20, 0, -13), look = Vector3(-20, 0, -30), text = "Ugh, dishes."},
	{pos = Vector3(-8, 0, 10), look = Vector3(12, 0, 10), text = "Where did I leave my phone?"},
	{pos = Vector3(-26, 0, 4), look = Vector3(-40, 0, 10), text = "Did something just move?"},
	{pos = Vector3(32, 0, 22), look = Vector3(0, 0, 10), text = "La la la~"},
	{pos = Vector3(51, 0, 2), look = Vector3(51, 0, -14), text = "Do I look tired?"},
	{pos = Vector3(63, 0, 15), look = Vector3(76, 0, -4), text = "That drain is full of hair again. Gross."},
	{pos = Vector3(-9, 0, 68), look = Vector3(-30, 0, 68), text = "I should really make this bed."},
	{pos = Vector3(-3, 0, 45), look = Vector3(8, 0, 45), text = "A little perfume~"},
	{pos = Vector3(-5, 0, 67), look = Vector3(8, 0, 67), text = "I have NOTHING to wear."},
	{pos = Vector3(26, 0, 70), look = Vector3(16, 0, 70), text = "Looking good, me."},
	{pos = Vector3(27, 0, 53), look = Vector3(16, 0, 53), text = "Phew. I need new shoes."},
	{pos = Vector3(54, 0, 75), look = Vector3(44, 0, 80), text = "Ooh, this song."},
	{pos = Vector3(92, 0, 67), look = Vector3(103, 0, 71), text = "Drink up, my hungry darlings~"},
	{pos = Vector3(92, 0, 54), look = Vector3(104, 0, 53), text = "Grandma's chair. Creepy old thing."},
]

const AT_SINK := 2  # in SPOTS

## Where you could be on or behind something, in layout units: she looks there too, see Wits.
const NOOKS := [
	Vector3(12, 18, -29), Vector3(-10, 18, -29.3), Vector3(-26, 14, -24), Vector3(21, 0.5, -26), Vector3(6, 15, 10),
	Vector3(20, 15, 10), Vector3(18, 9.2, 20), Vector3(-37, 0.5, 24), Vector3(-31, 13, 24),  # kitchen
	Vector3(51, 17, -11), Vector3(63.5, 0.5, -12.5), Vector3(76, 0.5, -4), Vector3(78, 9, 23), Vector3(51, 0.5, 12),  # bathroom
	Vector3(-44, 11, 62), Vector3(-44, 11, 84), Vector3(-24, 11, 86), Vector3(-11, 10, 83), Vector3(8, 15, 40),
	Vector3(8, 15, 52), Vector3(-42, 12, 38), Vector3(-55, 0.5, 58),  # bedroom
	Vector3(19, 15, 66), Vector3(19, 15, 74), Vector3(19, 14, 52), Vector3(35, 0.5, 86), Vector3(27.5, 1, 87),  # hallway
	Vector3(69, 7, 64), Vector3(80, 7, 64), Vector3(67, 9, 85), Vector3(84, 9, 85), Vector3(65, 7, 36), Vector3(82, 7, 36),
	Vector3(45, 13, 80), Vector3(103, 8, 53), Vector3(103, 3, 71), Vector3(75, 0.5, 91),  # living room
]

## Things to hide under: floor rectangle, clearance, and how she reaches in.
var covers: Array[Dictionary] = []
var dollhouse := Dollhouse.new()
var bars: Node3D:  # in its window
	get: return dollhouse.bars
var door: SwingDoor
var bedroom := Bedroom.new()  # behind the south wall
var hall := Hall.new()  # behind the door with the panels
var living := Living.new()
var her: Friend  # set by Friend, to leave her out while nobody can see her
var evening := false
var phone: Phone
var bath_scale: BathScale
var sink := Sink.new()
var paper := PaperSlide.new()
var laundry := Node3D.new()  # what lies in the basket
## Pins that a thrown hair catches on: where, how high you get, and which way you hop off.
var hooks: Array[Dictionary] = []
var gums: Array[Dictionary] = []
var hot := 0.0  # the hob and the oven: 1 while she cooks
var _hot_shown := -1.0
var home_lamp: OmniLight3D
var garage_plugs: Array[Node3D] = []  # what fills its two doorways until you have drilled
var home_bed: StaticBody3D  # the folded tissue in the mouse hole
var home_paint := []  # what its floor, walls and ceiling are made of
var filming := -1  # a room that a hidden camera looks at, see Den
var spare_jar: SpareJar
var put_aside := false  # the dollhouse, see push_aside()
var _slicks: Array[Dictionary] = []
var _ring := Toon.room(Toon.Kind.METAL, Color("7d4a4a"))
var _oven := Toon.room(Toon.Kind.METAL, Color("23253a"))
var cloth := Cloth.new()  # what is soft and gives way
var smells := Smells.new()  # her boots by the door, and her socks
var old_boot: Smells  # another one, under her bed
var light := HouseLight.new()
var _motes: CPUParticles3D
var _window: StandardMaterial3D
var _grid := AStarGrid2D.new()
var _blocked: Array[Rect2] = []
var _floor: ShaderMaterial
var _solids: Array[AABB] = []  # all furniture, in metres
var _ways_up := []  # all cloths and cords: box, material, height to hop onto, way in
## Merged furniture of each room, so that the others can be left out.
var _halves: Array[Node3D] = [Node3D.new(), Node3D.new(), Node3D.new(), Node3D.new()]
var _shown: Array[bool] = [true, true, true, true]
var _since_items := 0
var toilet_water: MeshInstance3D
var shoes: Array[Shoe] = []  # those she might pick up
var _shades := []  # what throws shade on the floor: rectangle and clearance, in layout units


func _ready() -> void:
	add_child(light)
	_floor = Toon.room(Toon.Kind.TILES, Color("f6e0c4"), Color("e2ab88"), 8.0)
	_floor.set_shader_parameter("grounded", 1.0)
	_build_room()
	_build_counter()
	_build_fridge()
	_build_table()
	_build_clutter()
	add_child(cloth)
	cloth.smells = smells
	smells.build(self)
	_build_home()
	_build_details()
	var tiles := Bathroom.build(self)
	bedroom.build(self)
	hall.build(self)
	living.build(self)
	Heists.build_room(self)
	old_boot = Heists.build_boot(self)
	_close_cracks()
	_build_hooks()
	_scatter_specks()
	for half in _halves:
		add_child(half)
	_merge_meshes()
	door = SwingDoor.new()
	add_child(door)
	Bathroom.fill_basket(laundry, cloth)
	_halves[KITCHEN].add_child(laundry)
	phone = Phone.new()
	_halves[KITCHEN].add_child(phone)
	phone.lay_scraps(self)
	bath_scale = BathScale.new()
	_halves[KITCHEN].add_child(bath_scale)  # the bathroom is drawn with it
	# Under the sink it is always wet, and there is a smear of oil beside the hob.
	_slicks.append({pos = Vector3(-24.2, 0, -20.4) * K, radius = 8.5 * K / 2.85, slip = 0.55, left = INF, node = null})
	spill(Vector3(-2.2, 18, -21.5) * K, 1.6 * K, 0.95, INF, Color("e8c23a"))
	add_child(bedroom)
	add_child(hall)
	add_child(living)
	# The doors inside the house can be seen from both sides, so they belong to neither room.
	for d: Array in _doors():
		(d[2] as SwingDoor).reparent(self)
	# What her wet umbrellas leave behind.
	spill(Vector3(22.2, 0, 81.4) * K, 1.5 * K, 0.8, INF, Color("bfdfee"))
	_paint_floor(_floor, Rect2(-40, -30, 80, 60), Vector2(-24, -3))
	_paint_floor(hall.floor_paint, Hall.AREA)
	_paint_floor(living.floor_paint, Living.AREA, Vector2(84, 46))
	_paint_floor(tiles, Rect2(41, -14, 43, 44))
	_paint_floor(bedroom.floor_paint, Bedroom.AREA, Vector2(-34, 35))
	add_child(dollhouse)
	add_child(dollhouse.far)
	dollhouse.loft.soften(cloth)
	spare_jar = SpareJar.new()
	add_child(spare_jar)
	house_to("kitchen")
	_build_grid()


## Fixed supplies in metres. Food and water are laid out anew each day.
func supply_spawns() -> Array:
	var h := HOME
	return [
		["tissue", h + Vector3(-1.2, 0.4, -1.8)],
		["thread", h + Vector3(-1.2, 0.4, 1.8)],
		["match", Vector3(-12, 0, -20) * K + Vector3(0, 0.4, 0)],
		["match", Vector3(-39.5, 0, 24) * K + Vector3(0, 0.4, 0)],
		["thread", Vector3(-21, 0, -7.5) * K + Vector3(0, 0.4, 0)],
		["tissue", Vector3(6, 0, 6) * K + Vector3(0, 0.4, 0)],
		["hair", Vector3(-6, 0, -19) * K + Vector3(0, 0.4, 0)],
	] + Bathroom.supplies() + Bedroom.supplies() + Hall.supplies() + Living.supplies()


## Places where old crumbs turn up. The last two are fresh food, high up.
func food_spots() -> Array:
	var out := []
	for p: Vector3 in [Vector3(-39.4, 0, 6), Vector3(-34, 0, 16), Vector3(-28, 0, 14), Vector3(-21, 0, -7.5),
			Vector3(-30, 0, -20), Vector3(-15, 0, 12), Vector3(-10, 0, -20), Vector3(-14, 0, 3), Vector3(4, 0, 8),
			Vector3(12, 0, 12), Vector3(31, 0, -22), Vector3(2, 0, -8)]:
		out.append(p * K + Vector3(0, 0.4, 0))
	for p: Vector3 in [Vector3(14, 15, 8), Vector3(-4, 18, -21)]:
		out.append(p * K + Vector3(0, 0.4, 0))
	return out


## Beads of water: the leak below the sink, and the drip by the fridge.
func water_spots() -> Array:
	var out := []
	for p: Vector3 in [Vector3(-24, 0, -20), Vector3(-25, 0, -20.5), Vector3(-23.4, 0, -21), Vector3(27, 0, -19),
			Vector3(-39.4, 0, -4), Vector3(49, 0, -10)]:
		out.append(p * K + Vector3(0, 0.4, 0))
	return out + Sink.water_spots()


## Standing in the puddle under the sink, in the sink, or in her coffee.
func in_water(p: Vector3) -> bool:
	return sink.wet(p) or living.snacks.in_coffee(p) or absf(p.y) < 0.6 and Vector2(p.x + 24.2 * K, p.z + 20.4 * K).length() < 3.09 * K


## 0 dry, 1 like ice, at a spot on the floor or on the worktop.
func slick_at(p: Vector3) -> float:
	for s: Dictionary in _slicks:
		if absf(p.y - s.pos.y) < 1.0 and Vector2(p.x - s.pos.x, p.z - s.pos.z).length() < s.radius:
			return s.slip
	return sink.slick_at(p)


## Something wet on the floor that dries after `seconds`, or never if that is INF.
func spill(pos: Vector3, radius: float, slip: float, seconds: float, color: Color) -> void:
	var pool := Node3D.new()
	_halves[room_of(pos)].add_child(pool)
	pool.position = pos + Vector3(0, 0.02, 0)
	# A few overlapping rounds with a darker rim, and window light on the surface.
	var rim := Toon.mat(color.darkened(0.25))
	var fill := Toon.mat(color)
	var shine := Toon.mat(color.lerp(Color.WHITE, 0.75))
	for i in 7:
		var a := i * TAU / 6.0
		var middle := i == 6
		var size := radius * (0.72 if middle else 0.34 + 0.09 * sin(i * 2.4 + pos.x))
		var at := Vector3.ZERO if middle else Vector3(cos(a), 0, sin(a)) * radius * 0.6
		for layer in 2:
			var disc := Toon.cylinder(size + radius * 0.05 * (1 - layer), 0.03, fill if layer == 1 else rim)
			disc.position = at + Vector3(0, 0.012 * layer, 0)
			pool.add_child(disc)
	for i in 3:
		var glint := Toon.cylinder(radius * (0.2 - 0.05 * i), 0.03, shine)
		glint.scale.z = 0.35
		glint.position = Vector3(-0.3 + 0.32 * i, 0, -0.3 + 0.25 * i) * radius + Vector3(0, 0.024, 0)
		glint.rotation.y = 0.5
		pool.add_child(glint)
	_slicks.append({pos = pos, radius = radius, slip = slip, left = seconds, node = pool})


## Cold hob and dry floor, for a new run.
func settle() -> void:
	hot = 0.0
	door.goal = 0.0
	paper.let_go()
	sink.settle()
	bedroom.settle()
	hall.settle()
	living.settle()
	for h: Dictionary in hooks:
		if h.rope != null:
			h.rope.queue_free()
			h.rope = null
	_lay_gum()
	for s: Dictionary in _slicks:
		s.left = minf(s.left, 0.0) if s.left != INF else INF
	dry(0.0)


func dry(dt: float) -> void:
	for s: Dictionary in _slicks.duplicate():
		s.left -= dt
		if s.left < 20.0:
			s.node.scale = Vector3.ONE * maxf(0.05, s.left / 20.0)
		if s.left <= 0.0:
			s.node.queue_free()
			_slicks.erase(s)
	hot = move_toward(hot, 0.0, dt / 90.0)
	if hot == _hot_shown:
		return
	_hot_shown = hot
	_ring.set_shader_parameter("color", Color("7d4a4a").lerp(Color("ff5a2a"), hot))
	_oven.set_shader_parameter("color", Color("23253a").lerp(Color("e8722a"), hot))


## 0 to 1: rings on the hob, and the oven door behind the towel.
func heat_at(p: Vector3) -> float:
	if Bedroom.holds(p):
		return bedroom.traps.heat_at(p)
	if Living.holds(p):
		return maxf(living.lounge.heat_at(p), living.snacks.heat_at(p))
	if hot <= 0.1:
		return 0.0
	for x: float in [2.0, 6.0]:
		if p.y > COUNTER_TOP - 0.5 and p.y < COUNTER_TOP + 3.0 and Vector2(p.x - x * K, p.z + 24.0 * K).length() < 1.9 * K:
			return hot
	if absf(p.x - 4.0 * K) < 3.4 * K and absf(p.z - COUNTER_FRONT * K) < 1.6 and p.y > 3.0 * K and p.y < 14.5 * K:
		return hot * 0.45
	return 0.0


## Which room a place belongs to, also inside the walls around it.
static func room_of(p: Vector3) -> int:
	if p.z < 31.5 * K:
		return KITCHEN
	return BEDROOM if p.x < 15.0 * K else (HALL if p.x < 40.5 * K else LIVING)


## Fans, breath, draughts and basslines: air that drags at someone standing at `p`.
func wind(p: Vector3) -> Vector3:
	match room_of(p):
		BEDROOM: return bedroom.wind(p)
		HALL: return hall.wind(p)
		LIVING: return living.wind(p)
	return sink.wind(p)


## The worst smell of the things that lie about, see Smells.at().
func smell_at(p: Vector3) -> Dictionary:
	var out := smells.at(p)
	var shoe := shoe_at(p)
	if shoe != null:
		return shoe.smell(p)
	if room_of(p) == BEDROOM:
		var old := old_boot.at(p)
		if old.strength > out.strength:
			out = old
	if Hall.holds(p):
		var rack := hall.smell(p)
		if rack.strength > out.strength:
			out = {strength = rack.strength, from = rack.from, inside = ""}
	return out


## The shoe that `p` is inside of, or null.
func shoe_at(p: Vector3) -> Shoe:
	for shoe in shoes:
		if shoe.inside(p) >= 0.0:
			return shoe
	return null


## She has reached one of her places. `add` puts an item into the world.
func visited(spot: int, add: Callable) -> void:
	if spot == AT_SINK:
		sink.wash()
	bedroom.visited(spot)
	living.visited(spot, self, add)


## True when furniture protects this spot from her feet.
func is_covered(p: Vector3) -> bool:
	return cover_at(p) >= 0 or in_hole(p) or shoe_at(p + Vector3(0, 0.3, 0)) != null


## Past the west wall of the kitchen, where only you fit.
static func in_hole(p: Vector3, margin := 0.2) -> bool:
	return p.x < -HALF_X + margin and p.z < 31.0 * K


func cover_at(p: Vector3) -> int:
	for i in covers.size():
		var c := covers[i]
		if p.y < c.height and (c.rect as Rect2).has_point(Vector2(p.x, p.z)):
			return i
	return -1


## Where she kneels to look at `p`: far enough back to see under the edge, on this side
## of the wall. `closer` moves her in by that many units, when her arm was too short.
func lookout(p: Vector3, closer := 0.0) -> Vector3:
	var i := cover_at(p)
	if i < 0:
		return p
	var front: Vector3 = covers[i].front
	var r: Rect2 = covers[i].rect
	for back: float in [13.0, 11.0, 9.0, 7.0]:
		var out := p
		if front.x != 0.0:
			out.x = (r.end.x if front.x > 0.0 else r.position.x) + front.x * maxf(back - closer, 5.0) * K
		else:
			out.z = (r.end.y if front.z > 0.0 else r.position.y) + front.z * maxf(back - closer, 5.0) * K
		if _between_walls(out) != _between_walls(p):
			continue
		var gap := (_nearest_free(out) - _cell(out)).abs()
		if maxi(gap.x, gap.y) <= 2:
			return out
	return p


## Out from under whatever covers `p`, on the open side: just past its edge.
func way_out(p: Vector3) -> Vector3:
	var i := cover_at(p)
	if i < 0:
		return p
	var front: Vector3 = covers[i].front
	var r: Rect2 = covers[i].rect
	var out := p
	if front.x != 0.0:
		out.x = (r.end.x if front.x > 0.0 else r.position.x) + front.x * 2.6 * K
	else:
		out.z = (r.end.y if front.z > 0.0 else r.position.y) + front.z * 2.6 * K
	return out if _between_walls(out) == _between_walls(p) else p


func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := _nearest_free(from)
	var b := _nearest_free(to)
	var out := PackedVector3Array()
	for p in _grid.get_point_path(a, b, true):
		out.append(Vector3(p.x, 0, p.y))
	if out.size() > 1:
		out.remove_at(0)
	return out


func can_stand(p: Vector3) -> bool:
	var c := _cell(p)
	return _grid.is_in_boundsv(c) and not _grid.is_point_solid(c)


## Like room_of(), but the bathroom is a room of its own: what one set of walls encloses.
static func _between_walls(p: Vector3) -> int:
	return -1 if p.z < 31.0 * K and p.x > 41.0 * K else room_of(p)


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x / CELL), roundi(p.z / CELL))


## The nearest place where she fits, in the same room if there is one: a spot just behind
## a wall is no use to her.
func _nearest_free(p: Vector3) -> Vector2i:
	var c := _cell(p)
	var r := _grid.region
	c = c.clamp(r.position, r.end - Vector2i.ONE)
	if not _grid.is_point_solid(c):
		return c
	var room := _between_walls(p)
	var elsewhere := c
	for radius in range(1, 24):
		var best := c
		var best_d := INF
		for x in range(-radius, radius + 1):
			for y in range(-radius, radius + 1):
				if maxi(absi(x), absi(y)) != radius:
					continue
				var n := c + Vector2i(x, y)
				if not _grid.is_in_boundsv(n) or _grid.is_point_solid(n):
					continue
				if _between_walls(Vector3(n.x, 0, n.y) * CELL) != room:
					elsewhere = n if elsewhere == c else elsewhere
					continue
				var d := Vector2(x, y).length()
				if d < best_d:
					best_d = d
					best = n
		if best_d < INF:
			return best
	return elsewhere


func _build_grid() -> void:
	_grid.region = Rect2i(-28, -13, 82, 59)
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	# The wall around the bathroom door, and what lies outside the house.
	_keep_off(39.5, -30, 3, 45)
	_keep_off(39.5, 28, 3, 2)
	_keep_off(39.5, -30, 45, 15)
	# The same around the bedroom.
	_keep_off(-60, -30, 19.5, 61)
	_keep_off(-42, 29.5, 15, 3)
	# Around the door to the hallway; the rooms behind it keep their own walls.
	_keep_off(-14, 29.5, 32, 3)
	_keep_off(31, 29.5, 80, 3)
	for r in _blocked:
		var wide := r.grow(2.6 * K)
		var from := Vector2i((wide.position / CELL).ceil())
		var to := Vector2i((wide.end / CELL).ceil())
		var cells := Rect2i(from, to - from).intersection(_grid.region)
		if cells.has_area():
			_grid.fill_solid_region(cells)
	_close_pockets()


## Free floor that no way leads to, such as behind her bed. If she ever stood there she
## could only leave through the furniture.
func _close_pockets() -> void:
	var start := _cell(SPOTS[0].pos * K)
	var known := {start: true}
	var todo: Array[Vector2i] = [start]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + way
			if _grid.is_in_boundsv(n) and not _grid.is_point_solid(n) and not known.has(n):
				known[n] = true
				todo.append(n)
	for x in range(_grid.region.position.x, _grid.region.end.x):
		for y in range(_grid.region.position.y, _grid.region.end.y):
			if not known.has(Vector2i(x, y)):
				_grid.set_point_solid(Vector2i(x, y))


## A solid box standing on `base` (centre of its underside), in metres. Without a
## material you can't see it: something else gives it its looks.
func block(base: Vector3, size: Vector3, mat: Material, layer := Layers.WORLD) -> StaticBody3D:
	if layer == Layers.WORLD:
		_solids.append(AABB(base - Vector3(size.x, 0, size.z) / 2.0, size))
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = base + Vector3(0, size.y / 2.0, 0)
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	body.add_child(shape)
	if mat != null:
		body.add_child(Toon.bevel(size, mat, 0.1 * K))
	add_child(body)
	return body


## The same in layout units, for furniture.
func big(base: Vector3, size: Vector3, mat: Material) -> StaticBody3D:
	if base.y >= 0.0 and base.y < 20.0 and size.x < 80.0 and size.z < 60.0:
		_shades.append([Rect2(base.x - size.x / 2.0, base.z - size.z / 2.0, size.x, size.z), base.y])
	return block(base * K, size * K, mat)


## Solid exactly where a deco() is, for what is hollow.
func shell(look: MeshInstance3D, layer := Layers.WORLD) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var faces := look.mesh.get_faces()
	for i in faces.size():
		faces[i] = look.basis * faces[i]
	var shape := CollisionShape3D.new()
	var skin := ConcavePolygonShape3D.new()
	skin.backface_collision = true
	skin.set_faces(faces)
	shape.shape = skin
	body.add_child(shape)
	body.position = look.position
	add_child(body)
	return body


## A shape without collision, in layout units.
func deco(node: MeshInstance3D, pos: Vector3) -> void:
	node.position = pos * K
	node.scale *= K
	add_child(node)


## Something to climb, in metres. `mantle` is the height to hop onto at the top.
func climb(base: Vector3, size: Vector3, mat: Material, mantle := -1.0, inward := Vector3.ZERO) -> void:
	var body := block(base, size, mat, Layers.CLIMB)
	if mantle >= 0.0:
		body.set_meta("mantle", mantle)
		body.set_meta("inward", inward)
		_ways_up.append([AABB(base - Vector3(size.x, 0, size.z) / 2.0, size), mat, mantle, inward.normalized()])


## A flap from the top of everything you climb to the furniture behind it, wherever cloth and
## furniture don't touch. You would drop through the crack.
func _close_cracks() -> void:
	for way: Array in _ways_up:
		var cloth_: AABB = way[0]
		var top: float = way[2]
		var into: Vector3 = way[3]
		var axis := into.abs().max_axis_index()
		var side := 2 - axis
		var out := cloth_.get_center()[axis] - into[axis] * cloth_.size[axis] / 2.0  # its outer face
		var crack := INF
		var level := top
		for solid in _solids:
			if solid.end.y > top + 0.05 or solid.end.y < top - 0.6 * K:
				continue
			if solid.position[side] > cloth_.get_center()[side] or solid.end[side] < cloth_.get_center()[side]:
				continue
			var edge := solid.position[axis] if into[axis] > 0.0 else solid.end[axis]
			var far := solid.end[axis] if into[axis] > 0.0 else solid.position[axis]
			if (far - out) * into[axis] > 0.4 and (edge - out) * into[axis] < crack:
				crack = (edge - out) * into[axis]
				level = solid.end.y
		if crack <= cloth_.size[axis] + 0.02 or crack > K:
			continue
		var size := Vector3.ONE * 0.1
		size[axis] = crack
		size[side] = cloth_.size[side]
		var at := cloth_.get_center()
		at[axis] = out + into[axis] * crack / 2.0
		at.y = level - size.y
		block(at, size, way[1], Layers.LEDGE)


## Checked cloth in front of something to climb, in metres. `check` is in layout units.
func _hang(top: Vector3, size: Vector2, color: Color, second: Color, check: float) -> void:
	var weave := Cloth.paint(Cloth.Mode.HANGING)
	weave.set_shader_parameter("check", check * K)
	weave.set_shader_parameter("band_color", second)
	weave.set_shader_parameter("stitch", 0.07)
	var node := Cloth.towel(top, size, weave, color, 0.08)
	add_child(node)
	cloth.add(weave, node.mesh.get_aabb())


## Floor area in layout units that she walks around.
func _keep_off(x: float, z: float, w: float, d: float) -> void:
	_blocked.append(Rect2(x * K, z * K, w * K, d * K))


func _cover(rect: Rect2, height: float, front: Vector3) -> void:
	covers.append({rect = rect, height = height, front = front})


func _build_room() -> void:
	const WALL := 50.0
	big(Vector3(0, -2, 0), Vector3(82, 2, 62), _floor)
	var wall := Toon.room(Toon.Kind.PAINT, Color("f3d9bd"))
	big(Vector3(0, 0, -31), Vector3(82, WALL, 2), wall)
	# With the doorways to her bedroom and to the hallway.
	big(Vector3(-34, 0, 31), Vector3(14, WALL, 2), wall)
	big(Vector3(2, 0, 31), Vector3(32, WALL, 2), wall)
	big(Vector3(36.5, 0, 31), Vector3(11, WALL, 2), wall)
	big(Vector3(24.5, 40, 31), Vector3(13, WALL - 40.0, 2), wall)
	big(Vector3(-20.5, 40, 31), Vector3(13, WALL - 40.0, 2), wall)
	# The doorway to the bathroom.
	big(Vector3(41, 0, -7.5), Vector3(2, WALL, 45), wall)
	big(Vector3(41, 0, 29), Vector3(2, WALL, 2), wall)
	big(Vector3(41, 40, 21.5), Vector3(2, WALL - 40.0, 13), wall)
	# The west wall is thin, with the mouse hole in it.
	var x := -HALF_X - 0.5
	var hole := DenRoom.HOLE
	var north := HOME.z - hole.x + HALF_Z
	var south := HALF_Z - HOME.z - hole.x
	GarageRoom.west_wall(self, -HALF_Z, -HALF_Z + north, WALL * K, wall)
	block(Vector3(x, 0, HALF_Z - south / 2.0), Vector3(1, WALL * K, south), wall)
	block(Vector3(x, hole.y, HOME.z), Vector3(1, WALL * K - hole.y, hole.x * 2.0), wall)
	big(Vector3(0, WALL, 0), Vector3(82, 1, 62), Toon.room(Toon.Kind.PAINT, Color("fff6e6")))
	var frame := Toon.room(Toon.Kind.WOOD, WOOD, Color("a9683a"))
	for side: float in [17.4, 31.6]:
		deco(Toon.bevel(Vector3(1.4, 41, 0.5), frame), Vector3(side, 20.5, 29.8))
	deco(Toon.bevel(Vector3(15.6, 1.6, 0.5), frame), Vector3(24.5, 41.2, 29.8))
	_sky()
	deco(Toon.box(Vector3(24, 15, 0.3), pane(KITCHEN)), Vector3(-20, 33, -29.9))
	for bar: float in [-32.0, -20.0, -8.0]:
		deco(Toon.bevel(Vector3(0.8, 16, 0.6), Toon.room(Toon.Kind.PAINT, Color.WHITE)), Vector3(bar, 33, -29.7))
	_build_skirting()


## Loose skirting boards leave a gap along the walls: feet can't follow you in,
## but her fingers can.
func _build_skirting() -> void:
	var depth := 1.4 * K
	var tall := 4.6 * K
	var board := Toon.room(Toon.Kind.PAINT, Color("fff8ee"))
	# A length of it has come off around the mouse hole.
	var bare := Vector2(HOME.z, HOME.z) + DenRoom.BARE * K
	for run: Vector2 in [Vector2(-18.0 * K, bare.x), Vector2(bare.y, HALF_Z)]:
		var long := run.y - run.x
		block(Vector3(-HALF_X + depth / 2.0, GAP, (run.x + run.y) / 2.0), Vector3(depth, tall, long), board)
		_cover(Rect2(-HALF_X, run.x, depth, long), GAP, Vector3(1, 0, 0))
	_bare_wall(bare, tall + GAP)
	for run: Vector2 in [Vector2(-34, -28), Vector2(-13, 14)]:
		var long := (run.y - run.x) * K
		block(Vector3((run.x + run.y) / 2.0 * K, GAP, HALF_Z - depth / 2.0), Vector3(long, tall, depth), board)
		_cover(Rect2(run.x * K, HALF_Z - depth, long, depth), GAP, Vector3(0, 0, -1))
	block(Vector3(HALF_X - depth / 2.0, GAP, -1.5 * K), Vector3(depth, tall, 31.0 * K), board)
	_cover(Rect2(HALF_X - depth, -17.0 * K, depth, 31.0 * K), GAP, Vector3(-1, 0, 0))


## Raw plaster where the board used to be, with the line of old paint above it, dried glue,
## and splinters where it broke off.
func _bare_wall(bare: Vector2, high: float) -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = 11
	var plaster := Toon.mat(Color("cdb393"), 0.0)
	var glue := Toon.mat(Color("e9dcb8"), 0.0)
	var wood := Toon.mat(Color("d8b684"), 0.0)
	var over := HOME.z - DenRoom.HOLE.x
	var under := HOME.z + DenRoom.HOLE.x
	var gate := Vector2(HOME.z, HOME.z) + GarageRoom.GATE
	for part: Array in [[bare.x, gate.x, 0.0], [gate.x, gate.y, GarageRoom.HIGH], [gate.y, over, 0.0], [under, bare.y, 0.0], [over, under, DenRoom.HOLE.y]]:
		var tall: float = high - part[2]
		_stick(Toon.box(Vector3(0.02, tall, part[1] - part[0]), plaster), Vector3(-HALF_X + 0.012, part[2] + tall / 2.0, (part[0] + part[1]) / 2.0))
	_stick(Toon.box(Vector3(0.05, 0.12, bare.y - bare.x), Toon.mat(Color("fff8ee"), 0.0)), Vector3(-HALF_X + 0.02, high, (bare.x + bare.y) / 2.0))
	for i in 9:
		var z := luck.randf_range(bare.x + 0.6, bare.y - 0.6)
		var y := luck.randf_range(4.0, high - 1.2)
		var blob := Toon.ball(luck.randf_range(0.35, 0.8), glue)
		blob.scale = Vector3(0.08, luck.randf_range(0.8, 1.8), 1.0)
		_stick(blob, Vector3(-HALF_X + 0.02, y, z))
	for edge: float in [bare.x, bare.y]:
		var way := 1.0 if edge == bare.x else -1.0
		for i in 7:
			var long := luck.randf_range(0.3, 1.3)
			var spike := Toon.cylinder(luck.randf_range(0.1, 0.22), long, wood, 0.01)
			spike.rotation.x = PI / 2.0 * way
			_stick(spike, Vector3(-HALF_X + luck.randf_range(0.3, 1.3 * K), GAP + luck.randf_range(0.4, high - GAP - 0.4), edge + way * long / 2.0))


func _stick(m: MeshInstance3D, at: Vector3) -> void:
	m.position = at
	add_child(m)


func _build_counter() -> void:
	# Cabinets stand on legs, so there is a dark space beneath, too deep to reach.
	var front := Toon.room(Toon.Kind.PAINT, TEAL)
	sink.build(self, Toon.room(Toon.Kind.PAINT, CREAM), front)
	paper.build(self)
	big(Vector3(14, 2.2, -24), Vector3(12, 14.8, 12), front)
	big(Vector3(4, 2.2, -24), Vector3(8, 14.8, 12), Toon.room(Toon.Kind.METAL, Color("4b4f63")))
	for x: float in [-39.0, -26.0, -13.0, 0.5, 7.5, 19.0]:
		big(Vector3(x, 0, -28), Vector3(1, 2.2, 1), Toon.room(Toon.Kind.WOOD, Color("7b5b45"), Color("543a2c")))
		big(Vector3(x, 0, -19.5), Vector3(1, 2.2, 1), Toon.room(Toon.Kind.WOOD, Color("7b5b45"), Color("543a2c")))
	_cover(Rect2(-40.0 * K, -30.0 * K, 60.0 * K, 12.0 * K), 2.2 * K, Vector3(0, 0, 1))
	_keep_off(-40, -30, 60, 12)
	for x: float in [-33.0, -20.0, -7.0, 14.0]:
		deco(Toon.bevel(Vector3(11, 14, 0.15), Toon.room(Toon.Kind.PAINT, Color("6fcab9"))), Vector3(x, 9.6, COUNTER_FRONT + 0.05))
		deco(Toon.bevel(Vector3(4, 0.35, 0.35), Toon.room(Toon.Kind.METAL, STEEL)), Vector3(x, 13.6, COUNTER_FRONT + 0.4))
	# A towel over the oven door handle: the way up.
	var face := COUNTER_FRONT * K
	deco(Toon.bevel(Vector3(7, 0.4, 0.4), Toon.room(Toon.Kind.METAL, STEEL)), Vector3(4, 14.8, COUNTER_FRONT + 0.3))
	climb(Vector3(4.0 * K, 0.8, face + 0.5), Vector3(3.4 * K, 17.1 * K - 0.8, 0.25), null)
	_hang(Vector3(4.0 * K, 17.1 * K, face + 0.55), Vector2(3.4 * K, 17.1 * K - 0.8), PINK, Color("fff0f3"), 0.85)
	# The edge of the worktop, all the way along.
	climb(Vector3(-10.0 * K, 17.1 * K, face + 0.25), Vector3(60.0 * K, 0.9 * K, 0.5), Toon.room(Toon.Kind.WOOD, Color("e8d3ae"), Color("c79f6c")),
		COUNTER_TOP, Vector3(0, 0, -1.2))
	# On the worktop.
	big(Vector3(12, 18, -26), Vector3(8, 6, 5), Toon.room(Toon.Kind.METAL, Color("ff7f6e")))
	big(Vector3(-10, 18, -27), Vector3(3, 6, 3), Toon.room(Toon.Kind.PAINT, Color("ffd166")))
	for x: float in [2.0, 6.0]:
		deco(Toon.cylinder(1.6, 0.15, Toon.room(Toon.Kind.METAL, Color("2f3140"))), Vector3(x, 18.05, -24))
	# The puddle under the sink.
	var water := Toon.cylinder(9.0, 0.03, Toon.mat(Color("9fdcff")))
	water.position = Vector3(-24.2, 0, -20.4) * K + Vector3(0, 0.015, 0)
	add_child(water)


func _build_fridge() -> void:
	big(Vector3(31, 1.0, -23.5), Vector3(14, 36, 13), Toon.room(Toon.Kind.METAL, Color("e6edf8")))
	deco(Toon.bevel(Vector3(14.1, 0.3, 0.2), Toon.room(Toon.Kind.PAINT, Color("9fb0c8"))), Vector3(31, 24, -17))
	for y: float in [16.0, 30.0]:
		deco(Toon.bevel(Vector3(0.5, 8, 0.5), Toon.room(Toon.Kind.METAL, STEEL)), Vector3(25.5, y, -16.6))
	for x: float in [25.0, 37.0]:
		for z: float in [-29.0, -18.0]:
			big(Vector3(x, 0, z), Vector3(1, 1, 1), Toon.room(Toon.Kind.METAL, Color("5a6272")))
	_cover(Rect2(24.0 * K, -30.0 * K, 14.0 * K, 13.0 * K), K, Vector3(0, 0, 1))
	_keep_off(20, -30, 20, 13)


func _build_table() -> void:
	var wood := Toon.room(Toon.Kind.WOOD, WOOD, Color("a9683a"))
	big(Vector3(12, 14, 10), Vector3(28, 1, 16), wood)
	for x: float in [0.0, 24.0]:
		for z: float in [4.0, 16.0]:
			big(Vector3(x, 0, z), Vector3(1.4, 14, 1.4), wood)
	_cover(Rect2(-2.0 * K, 2.0 * K, 28.0 * K, 16.0 * K), 14.0 * K, Vector3(0, 0, 1))
	_keep_off(-2, 2, 28, 16)
	# Tablecloth corner you can climb, then hop onto the table.
	var side := 18.0 * K
	climb(Vector3(4.0 * K, 0.9, side + 0.2), Vector3(5.0 * K, 14.2 * K - 0.9, 0.25), null)
	climb(Vector3(4.0 * K, 14.2 * K, side + 0.25), Vector3(5.0 * K, 0.8 * K, 0.5),
		Toon.room(Toon.Kind.CLOTH, Color("ff6f91"), Color("fff5f7"), 1.6), 15.0 * K, Vector3(0, 0, -1.4))
	_hang(Vector3(4.0 * K, 14.3 * K, side + 0.28), Vector2(5.0 * K, 14.3 * K - 0.9), Color("ff6f91"), Color("fff5f7"), 1.6)
	deco(Toon.cylinder(3.0, 0.3, Toon.room(Toon.Kind.PAINT, Color.WHITE), 3.6), Vector3(18, 15.15, 10))
	# A chair pushed in on the south side.
	var chair := Toon.room(Toon.Kind.WOOD, Color("b5713c"), Color("7d4722"))
	big(Vector3(18, 8.4, 20), Vector3(9, 0.8, 9), chair)
	big(Vector3(18, 9.2, 24.1), Vector3(9, 11, 0.8), chair)
	for x: float in [14.2, 21.8]:
		for z: float in [16.4, 23.8]:
			big(Vector3(x, 0, z), Vector3(0.9, 8.4, 0.9), chair)
	_cover(Rect2(13.5 * K, 15.5 * K, 9.0 * K, 9.0 * K), 8.4 * K, Vector3(-1, 0, 0))
	_keep_off(13.5, 15.5, 9, 9)


func _build_clutter() -> void:
	big(Vector3(-31, 0, 24), Vector3(7, 13, 7), Toon.room(Toon.Kind.METAL, Color("8d9bb5")))
	_keep_off(-34.5, 20.5, 7, 7)
	# Litter to run to. Each piece is a low tunnel: safe from feet, not from fingers.
	_tunnel(Vector3(-21, 0, -7.5), Vector2(22, 12), Color("ffb347"), true, "cereal")
	_tunnel(Vector3(-19.5, 0, 9), Vector2(8, 12), Color("8fd3ff"), false, "card")
	_tunnel(Vector3(-14, 0, 3), Vector2(10, 7), Color("ff8f8f"), true, "crisps")
	_tunnel(Vector3(-15, 0, 15), Vector2(8, 11), Color("b7e08a"), false, "tea")
	_tunnel(Vector3(2, 0, -6), Vector2(12, 7), Color("d9b8ff"), true, "chocolate")
	_tunnel(Vector3(20, 0, -6), Vector2(9, 9), Color("ffd98a"), true, "receipt")
	_tunnel(Vector3(36, 0, 8), Vector2(8, 10), Color("9fe0cf"), false, "label")


## Something low and open at both ends. `at` is in layout units, `size` in metres for a
## 3 cm player. `kind` is one of Litter.KINDS, or empty for a plain box.
func _tunnel(at: Vector3, size: Vector2, color: Color, along_x: bool, kind := "") -> void:
	var c := at * K
	size *= K / 2.85
	Litter.drop(self, c, size, color, along_x, kind)
	var rect := Rect2(Vector2(c.x, c.z) - size / 2.0, size)
	_shades.append([Rect2(rect.position / K, rect.size / K), GAP / K])
	_cover(rect, GAP, Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1))
	_blocked.append(rect)


func _build_home() -> void:
	home_lamp = DenRoom.build(self)
	GarageRoom.build(self)


## Puts the dollhouse somewhere else. While she still carries it, only what stands in the
## way is cleared.
func house_to(where: String, carried := false) -> void:
	house_at = where
	if not carried:
		house_carried = Vector3.INF
		dollhouse.position = DOLLHOUSE
		put_aside = false
		spare_jar.away(false)
	living.clear_table(where == "living")


static func house_stands(where: String) -> Vector3:
	var at: Vector3 = HOUSE_SPOTS[where].at
	if where == "kitchen":
		# The bigger you are, the bigger it is: then it moves away from the sink and what lies there.
		at.x = minf(at.x, Sink.AT.x - Sink.HOLE.x - 6.3 / K)
		# In front of it there is always room for you to stand.
		at.z = minf(maxf(at.z, -25.3 + 5.0 / K), COUNTER_FRONT - 3.35 / K)
	return at * K


## The front edge of what the house stands on, along z in metres.
static func house_edge() -> float:
	return {"kitchen": COUNTER_FRONT, "bedroom": 42.0, "living": 69.0}[house_at] * K


## Something else takes the place of the house, or gives it back. The house stands behind
## it meanwhile, if there is room for both.
func push_aside(on: bool) -> void:
	if on == put_aside:
		return
	put_aside = on
	if not room_aside():
		return
	var to := DOLLHOUSE + (ASIDE if on else Vector3.ZERO)
	for item: Item in get_tree().get_nodes_in_group("items"):
		if item.holder == null and dollhouse.room_at(item.global_position) != "":
			item.global_position += to - dollhouse.position
	dollhouse.position = to


static func room_aside() -> bool:
	return K > 2.8


# --- Hair and gum ---------------------------------------------------------

## Pins along the edges of the furniture, in layout units.
func _build_hooks() -> void:
	var brass := Toon.room(Toon.Kind.METAL, Color("e8b45a"))
	for h: Array in [
		[Vector3(-12, 18, -17.6), Vector3(0, 0, -1)], [Vector3(-34, 18, -17.6), Vector3(0, 0, -1)],
		[Vector3(-2.3, 15, 6), Vector3(1, 0, 0)], [Vector3(26.3, 15, 13), Vector3(-1, 0, 0)],
		[Vector3(13.2, 9.2, 21), Vector3(1, 0, 0)], [Vector3(58.7, 17, -8), Vector3(-1, 0, 0)],
		[Vector3(46, 2.1, -3.8), Vector3(0, 0, -1)], [Vector3(76, 0.35, 6.2), Vector3(0, 0, -1)]]:
		var at: Vector3 = h[0]
		deco(Toon.ball(0.16, brass), at)
		hooks.append({pos = at * K, inward = h[1] * 1.4, rope = null})


## The free hook a hair would catch on at `p`, or -1.
func hook_at(p: Vector3) -> int:
	for i in hooks.size():
		if hooks[i].rope == null and hooks[i].pos.distance_to(p) < 1.7:
			return i
	return -1


## Ties a hair to a hook, so that it hangs to the floor.
func hang_hair(i: int) -> void:
	var h := hooks[i]
	var top: Vector3 = h.pos
	var body := StaticBody3D.new()
	body.collision_layer = Layers.CLIMB
	body.collision_mask = 0
	var low := 0.1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.16, top.y - low + 0.3, 0.16)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(top.x, (top.y + low + 0.3) / 2.0, top.z) - h.inward * 0.1
	var strand := Toon.mat(Color("d8b86a"), 0.006)
	for n in 3:
		var hair := Toon.cylinder(0.022, box.size.y, strand)
		hair.position = Vector3(cos(n * 2.1), 0, sin(n * 2.1)) * 0.035
		body.add_child(hair)
	body.set_meta("mantle", top.y)
	body.set_meta("inward", h.inward)
	_halves[KITCHEN].add_child(body)
	h.rope = body


func hung() -> Array:
	return range(hooks.size()).filter(func(i: int) -> bool: return hooks[i].rope != null)


## Fresh gum in three of its places.
func _lay_gum() -> void:
	for g: Dictionary in gums.duplicate():
		take_gum(g)
	var places := [Vector3(-3, 0, 12), Vector3(8, 0, -2), Vector3(-18, 0, 7), Vector3(33, 0, 14), Vector3(-25, 0, -12),
		Vector3(56, 0, 17)]
	places.shuffle()
	for i in 3:
		var node := Node3D.new()
		node.position = places[i] * K
		_halves[KITCHEN].add_child(node)
		var pink := Toon.mat(Color("ff8fc0"), 0.008)
		for blob: Vector4 in [Vector4(0, 0, 0.5, 0.1), Vector4(0.42, 0.18, 0.26, 0.07), Vector4(-0.4, 0.22, 0.24, 0.06), Vector4(0.05, -0.45, 0.22, 0.07)]:
			var m := Toon.ball(1.0, pink)
			m.scale = Vector3(blob.z, blob.w, blob.z)
			m.position = Vector3(blob.x, 0.02, blob.y)
			node.add_child(m)
		gums.append({pos = node.position, node = node})


func gum_at(p: Vector3) -> Dictionary:
	for g: Dictionary in gums:
		if p.distance_to(g.pos) < 0.6:
			return g
	return {}


func take_gum(g: Dictionary) -> void:
	g.node.queue_free()
	gums.erase(g)


# --- Looks ----------------------------------------------------------------

## 1 in the morning, 0 once the sun is gone.
func set_sun(amount: float) -> void:
	Toon.tell(_floor, "sun", amount)
	bedroom.set_sun(amount)
	cloth.set_sun(amount)
	hall.set_sun(amount)
	living.set_sun(amount)
	evening = amount < 0.75
	_motes.visible = amount > 0.2
	light.set_evening(1.0 - amount)
	_window.albedo_color = Color("232a5c").lerp(Color.WHITE, amount)


## What you see through the window of a room.
func pane(room: int) -> Material:
	return light.window_paint(room) if HouseLight.on else _window


func shows_room(room: int) -> bool:
	return _shown[room]


func _sky() -> Material:
	var gradient := GradientTexture2D.new()
	gradient.width = 8
	gradient.height = 64
	gradient.fill_to = Vector2(0, 1)
	gradient.gradient = Gradient.new()
	gradient.gradient.offsets = PackedFloat32Array([0.0, 0.62, 0.64, 1.0])
	gradient.gradient.colors = PackedColorArray([Color("6fb7f2"), Color("d8f2ff"), Color("8fcf9a"), Color("5fa878")])
	_window = StandardMaterial3D.new()
	_window.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_window.albedo_texture = gradient
	# Each side of a box uses a third of the width and half of the height.
	_window.uv1_scale = Vector3(3, 2, 1)
	return _window


## Everything here is only for show, so nothing sticks out where you can stand.
func _build_details() -> void:
	var steel := Toon.room(Toon.Kind.METAL, STEEL)
	var dark := Toon.room(Toon.Kind.METAL, Color("3a3d4e"))
	var white := Toon.room(Toon.Kind.PAINT, Color("fffaf2"))
	var teal := Toon.room(Toon.Kind.PAINT, Color("6fcab9"))
	var brass := Toon.room(Toon.Kind.METAL, Color("e8b45a"))
	# Tiles behind the worktop, and cupboards and a hood above it.
	deco(Toon.bevel(Vector3(60, 7, 0.2), Toon.room(Toon.Kind.TILES, Color("fdf6ec"), Color("d6eee8"), 2.5)), Vector3(-10, 21.5, -29.9))
	deco(Toon.bevel(Vector3(12, 14, 7), Toon.room(Toon.Kind.PAINT, TEAL)), Vector3(15, 38, -26.5))
	for x: float in [12.0, 18.0]:
		deco(Toon.bevel(Vector3(5.6, 13.4, 0.3), teal), Vector3(x, 38, -22.9))
		deco(Toon.bevel(Vector3(0.3, 3, 0.3), brass), Vector3(x + (2.0 if x < 15.0 else -2.0), 33.5, -22.6))
	deco(Toon.bevel(Vector3(12, 1.6, 9), steel), Vector3(2.5, 33, -25.5))
	deco(Toon.bevel(Vector3(5, 16, 4), steel), Vector3(2.5, 41.8, -28))
	# Frames set into the cupboard doors.
	for x: float in [-33.0, -20.0, -7.0, 14.0]:
		for side: float in [-1.0, 1.0]:
			deco(Toon.bevel(Vector3(0.7, 11, 0.15), Toon.room(Toon.Kind.PAINT, TEAL)), Vector3(x + side * 4.3, 8.6, COUNTER_FRONT + 0.15))
			deco(Toon.bevel(Vector3(9.3, 0.7, 0.15), Toon.room(Toon.Kind.PAINT, TEAL)), Vector3(x, 8.6 + side * 5.2, COUNTER_FRONT + 0.15))
	# Oven window and knobs.
	deco(Toon.bevel(Vector3(6, 6, 0.15), _oven), Vector3(4, 8, COUNTER_FRONT + 0.05))
	for i in 4:
		var knob := Toon.cylinder(0.35, 0.4, steel)
		knob.rotation.x = PI / 2.0
		deco(knob, Vector3(1.6 + 1.6 * i, 16.0, COUNTER_FRONT + 0.2))
	# Rings on the hob, and a kettle.
	for x: float in [2.0, 6.0]:
		deco(Toon.cylinder(1.0, 0.1, _ring), Vector3(x, 18.13, -24))
	# Toaster slots and lever, and the lid of the jar.
	for z: float in [-27.0, -25.2]:
		deco(Toon.bevel(Vector3(6, 0.1, 0.7), dark), Vector3(12, 24.02, z))
	deco(Toon.bevel(Vector3(0.4, 0.5, 1), dark), Vector3(7.9, 22, -26))
	deco(Toon.bevel(Vector3(3.4, 0.6, 3.4), Toon.room(Toon.Kind.WOOD, WOOD, Color("a9683a"))), Vector3(-10, 24.2, -27))
	# Window frame and curtains.
	for y: float in [25.2, 41.0]:
		deco(Toon.bevel(Vector3(26, 0.9, 1.2), white), Vector3(-20, y, -29.5))
	deco(Toon.bevel(Vector3(24, 0.5, 0.5), white), Vector3(-20, 34, -29.6))
	var cloth := Toon.room(Toon.Kind.CLOTH, Color("ffd9a0"), Color("fff2d8"), 1.2)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			deco(Toon.cylinder(0.75, 18, cloth), Vector3(-20 + side * (10.2 + 1.2 * i), 33.5, -28.9 + 0.25 * (i % 2)))
	deco(Toon.bevel(Vector3(32, 0.5, 0.5), brass), Vector3(-20, 42.8, -28.8))
	# Notes and magnets on the fridge.
	var notes := [Color("fff07a"), Color("ff9eb5"), Color("9fe0ff")]
	for i in 3:
		var note := Toon.bevel(Vector3(2.2, 2.4, 0.06), Toon.room(Toon.Kind.PAPER, notes[i]))
		note.rotation.z = [-0.08, 0.1, -0.03][i]
		deco(note, Vector3(30.0 + 2.9 * i, 29.0 - 1.6 * (i % 2), -16.95))
		var magnet := Toon.cylinder(0.3, 0.3, Toon.room(Toon.Kind.PAINT, Color("e0405a")))
		magnet.rotation.x = PI / 2.0
		deco(magnet, Vector3(30.0 + 2.9 * i, 30.0 - 1.6 * (i % 2), -16.85))
	# A lamp over the table.
	deco(Toon.cylinder(0.08, 14, dark), Vector3(12, 43, 10))
	deco(Toon.cylinder(4.5, 4, Toon.room(Toon.Kind.PAINT, LAMPSHADE), 1.0), Vector3(12, 34, 10))
	deco(Toon.ball(1.3, light.bulb), HouseLight.ROOMS[KITCHEN].lamp)
	if HouseLight.on:
		# A display in the door of the fridge.
		deco(Toon.bevel(Vector3(3.4, 2.2, 0.1), dark), Vector3(35, 27, -16.95))
		deco(Toon.box(Vector3(2.6, 1.4, 0.1), light.screen), Vector3(35, 27, -16.88))
	# Rails under the table, a clock, and the lid of the bin.
	var rail := Toon.room(Toon.Kind.WOOD, Color("c98d52"), Color("8f5a30"))
	for z: float in [3.6, 16.4]:
		deco(Toon.bevel(Vector3(23, 1.6, 0.6), rail), Vector3(12, 13.2, z))
	var clock := Dial.new(Color("3f8f8a"))
	clock.rotation.y = -PI / 2.0
	clock.scale = Vector3.ONE * 3.5 * K
	clock.position = Vector3(38.85, 36, 9.3) * K
	_halves[KITCHEN].add_child(clock)
	deco(Toon.bevel(Vector3(7.6, 1.0, 7.6), dark), Vector3(-31, 13.4, 24))
	_motes = _dust()
	add_child(_motes)


## Dust drifting in the sunlight.
func _dust() -> CPUParticles3D:
	var dust := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.05
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color("fff0c0")
	quad.material = mat
	dust.mesh = quad
	dust.amount = 70
	dust.lifetime = 14.0
	dust.preprocess = 14.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(12, 3, 9) * K
	dust.position = (Vector3(-13, 5, 9) if HouseLight.on else Vector3(-10, 3.2, 7)) * K
	dust.gravity = Vector3.ZERO
	dust.direction = Vector3(1, 0.3, 0.4)
	dust.spread = 180.0
	dust.initial_velocity_min = 0.05
	dust.initial_velocity_max = 0.25
	dust.scale_amount_min = 0.4
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return dust


## Grit and fluff, which are pebbles and tumbleweeds at this size.
func _scatter_specks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var pebble := SphereMesh.new()
	pebble.radius = 0.05
	pebble.height = 0.08
	pebble.radial_segments = 5
	pebble.rings = 2
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = pebble
	many.instance_count = 420
	var shades := [Color("b98a63"), Color("8a6a55"), Color("e8d3ae"), Color("7f7a86")]
	for i in many.instance_count:
		# Grit gathers along walls and under furniture.
		var x := rng.randf_range(-1.0, 1.0)
		var z := rng.randf_range(-1.0, 1.0)
		if i % 2 == 0:
			x = signf(x) * pow(absf(x), 0.25)
		var at := Vector3(x * (HALF_X - 0.3), 0.02, z * (HALF_Z - 0.3))
		var turn := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, 0))
		many.set_instance_transform(i, Transform3D(turn.scaled(Vector3.ONE * rng.randf_range(0.4, 1.9) * K / 2.85), at))
		many.set_instance_color(i, shades[rng.randi() % shades.size()].srgb_to_linear())
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	var mat := ShaderMaterial.new()
	mat.shader = Toon.SHADER
	mat.set_shader_parameter("painted", true)
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## One mesh for each material keeps the headset's work per frame small. Each is also told
## which room lights it, so that it needn't be found out again for every pixel.
func _merge_meshes() -> void:
	var tools := {}
	for node: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if node.has_meta("apart"):
			if node.get_parent() == self:
				node.reparent(_halves[KITCHEN])  # the bathroom is drawn with it
			continue
		var at := node.transform
		if node.get_parent() != self:
			at = (node.get_parent() as Node3D).transform * at
		# The mouse hole has its own lamp, and a room is only drawn when you can see it.
		# A shape along a line across the house has its middle somewhere else than its origin.
		var middle := at.origin if at.origin != Vector3.ZERO else at * node.mesh.get_aabb().get_center()
		var where := -1 if in_hole(middle, -1.0) else room_of(middle)
		var parts := _by_room(node.mesh, at) if Toon.is_room(node.material_override) else {-2: node.mesh}
		for room: int in parts:
			var key := [node.material_override, where, room]
			if not tools.has(key):
				tools[key] = SurfaceTool.new()
			tools[key].append_from(parts[room], 0, at)
		node.get_parent().remove_child(node)
		node.queue_free()
	for key: Array in tools:
		var merged := Toon.mesh(tools[key].commit(), key[0] if key[2] == -2 else Toon.still(key[0], key[2]))
		if key[1] == -1:
			merged.layers = Layers.BY_LAMP
		_halves[maxi(key[1], KITCHEN)].add_child(merged)
	living._on_table.reparent(_halves[LIVING])
	# What is drawn by itself goes with its room.
	for loose: Node in get_children().filter(func(n: Node) -> bool: return n is CPUParticles3D or n is MultiMeshInstance3D):
		loose.reparent(_halves[KITCHEN])


## The parts of a mesh by the room that lights them, see HouseLight.room_at. A wall between
## two rooms has a side in each, and what reaches across a border is cut there.
func _by_room(mesh: Mesh, at: Transform3D) -> Dictionary:
	if not HouseLight.on:
		return {-1: mesh}
	var box := (Transform3D(Basis.from_scale(Vector3.ONE / K)) * at * mesh.get_aabb()).grow(0.8)
	var room := HouseLight.room_at(box.position)
	if [box.end, Vector3(box.end.x, 0, box.position.z), Vector3(box.position.x, 0, box.end.z)].all(
			func(p: Vector3) -> bool: return HouseLight.room_at(p) == room):
		return {room: mesh}
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ways: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var spots := PackedVector2Array() if arrays[Mesh.ARRAY_TEX_UV] == null else arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array
	var corners := PackedVector2Array() if arrays[Mesh.ARRAY_TEX_UV2] == null else arrays[Mesh.ARRAY_TEX_UV2] as PackedVector2Array
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var found := {}
	for i in range(0, order.size(), 3):
		# As in the shader, a surface belongs to the room it faces.
		var ahead := (at.basis * ways[order[i]]).normalized() * 0.8
		var pieces: Array[PackedVector3Array] = [PackedVector3Array([points[order[i]], points[order[i + 1]], points[order[i + 2]]])]
		for border: Plane in HouseLight.BORDERS:
			var there := Plane(border.normal, border.d - border.normal.dot(ahead))
			# In the space of the mesh, where the pieces are.
			var cut := Transform3D(Basis.from_scale(Vector3.ONE / K)).affine_inverse() * there
			cut = at.affine_inverse() * cut
			var next: Array[PackedVector3Array] = []
			for piece in pieces:
				for half: PackedVector3Array in [Geometry3D.clip_polygon(piece, cut), Geometry3D.clip_polygon(piece, -cut)]:
					if half.size() >= 3:
						next.append(half)
			pieces = next
		for piece in pieces:
			var middle := Vector3.ZERO
			for p in piece:
				middle += p / piece.size()
			var which := HouseLight.room_at(at * middle / K + ahead)
			if not found.has(which):
				found[which] = SurfaceTool.new()
				found[which].begin(Mesh.PRIMITIVE_TRIANGLES)
			for j in range(1, piece.size() - 1):
				for c: int in [0, j, j + 1]:
					# What gets cut is flat and has no picture on it.
					var from := order[i + c] if pieces.size() == 1 else order[i]
					found[which].set_normal(ways[from])
					found[which].set_uv(spots[from] if not spots.is_empty() else Vector2.ZERO)
					found[which].set_uv2(corners[from] if not corners.is_empty() else Vector2.ZERO)
					found[which].add_vertex(points[from] if pieces.size() == 1 else piece[c])
	for which: int in found:
		found[which].index()
		found[which] = found[which].commit()
	return found


## Each door inside the house: the rooms on both sides, the leaf, and the middle of the frame.
func _doors() -> Array:
	return [[KITCHEN, BEDROOM, bedroom.door, Vector3(-20.5, 0, 31)], [KITCHEN, HALL, hall.door, Vector3(24.5, 0, 31)],
		[HALL, LIVING, living.door, Vector3(40, 0, 62.5)]]


## Leaves out every room that no open door leads to. Close to a closed one you may see past
## it, so there both sides are drawn. She and loose things go with the room they are in.
func show_around(p: Vector3) -> void:
	var here := room_of(p)
	var show: Array[bool] = [false, false, false, false]
	show[here] = true
	if filming >= 0:
		show[filming] = true
	var doors := _doors()
	for turn in doors.size():
		for i in doors.size():
			var d: Array = doors[i]
			if show[d[0]] == show[d[1]]:
				continue
			var near: bool = here in [d[0], d[1]] and p.distance_to(d[3] * K) < NEAR_DOOR[i] * K
			if near or (d[2] as SwingDoor).angle > 0.0:
				show[d[0]] = true
				show[d[1]] = true
	var changed := show != _shown
	_shown = show
	for i in _halves.size():
		_halves[i].visible = show[i]
	bedroom.visible = show[BEDROOM]
	hall.visible = show[HALL]
	living.visible = show[LIVING]
	door.visible = show[KITCHEN]
	smells.visible = show[KITCHEN]
	old_boot.visible = show[BEDROOM]
	for sock in smells.socks:
		sock.visible = show[sock.room] or sock.carried
	# These belong to two rooms at once.
	for d: Array in doors:
		(d[2] as SwingDoor).visible = show[d[0]] or show[d[1]]
	var camera := get_viewport().get_camera_3d()
	dollhouse.seen_from(camera.global_position if camera != null else p, shows(dollhouse.position) and (room_aside() or not put_aside))
	spare_jar.visible = show[KITCHEN] and not spare_jar.is_away
	if her != null:
		her.body.visible = shows(her.body.ground)
	_since_items -= 1
	if changed or _since_items <= 0:
		_since_items = 20
		var at_home := in_hole(p, -1.0)  # through the door you don't see how far away crumbs are
		for item: Item in get_tree().get_nodes_in_group("items"):
			if not item.stowed:  # what is in your bag stays out of sight
				item.visible = item.holder != null or shows(item.global_position) and (not at_home or item.global_position.distance_squared_to(p) < 1600.0)


## Whether the room around `p` is drawn at the moment.
func shows(p: Vector3) -> bool:
	return _shown[room_of(p)]


## Shadows (red) and sunlight (green) for the floor, drawn once from the furniture's outlines.
func _paint_floor(floor_: ShaderMaterial, room: Rect2, window := Vector2.INF) -> void:
	const PX := 4.0  # per layout unit
	var area := Vector2i(room.size * PX)
	var soft := Image.create(area.x, area.y, false, Image.FORMAT_L8)
	soft.fill(Color.WHITE)
	var close := soft.duplicate() as Image
	var light := Image.create(area.x, area.y, false, Image.FORMAT_L8)
	for shade: Array in _shades:
		var rect: Rect2 = shade[0]
		var gap: float = shade[1]
		var on_map := Rect2((rect.position - room.position) * PX, rect.size * PX)
		# The higher something is, the paler and wider its shadow.
		var tone := clampf(0.25 + gap * 0.035, 0.25, 0.8)
		var cast := Rect2i(on_map.grow(PX * (0.6 + gap * 0.05)))
		cast.position += Vector2i(Vector2(0.5, 1.6) * PX * clampf(gap * 0.15 + 0.6, 0.0, 2.0))
		_darken(soft, cast, tone)
		if gap < 3.0:
			_darken(close, Rect2i(on_map.grow(PX * 0.15)), 0.4)
	# Sunlight falls through the panes of the window.
	for column in 2 if window != Vector2.INF else 0:
		for row in 2:
			for y in int(7 * PX):
				var z := row * 8.0 + y / PX
				light.fill_rect(Rect2i(int((window.x - room.position.x - 1.05 + column * 12.5 + z * 0.35) * PX), int((window.y + z - room.position.y) * PX), int(11.5 * PX), 1), Color.WHITE)
	_blur(soft, 12)
	_blur(close, 3)
	_blur(light, 2)
	var out := PackedByteArray()
	out.resize(area.x * area.y * 3)
	var a := soft.get_data()
	var b := close.get_data()
	var c := light.get_data()
	for i in a.size():
		@warning_ignore("integer_division")
		out[i * 3] = a[i] * b[i] / 255
		@warning_ignore("integer_division")
		out[i * 3 + 1] = c[i] * a[i] / 255
	Toon.tell(floor_, "ground", ImageTexture.create_from_image(
		Image.create_from_data(area.x, area.y, false, Image.FORMAT_RGB8, out)))


static func _darken(image: Image, rect: Rect2i, tone: float) -> void:
	rect = rect.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if rect.has_area() and image.get_pixelv(rect.get_center()).r > tone:
		image.fill_rect(rect, Color(tone, tone, tone))


static func _blur(image: Image, by: int) -> void:
	var full := image.get_size()
	@warning_ignore("integer_division")
	image.resize(full.x / by, full.y / by, Image.INTERPOLATE_BILINEAR)
	image.resize(full.x, full.y, Image.INTERPOLATE_CUBIC)
