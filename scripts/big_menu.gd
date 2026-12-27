class_name BigMenu
extends RefCounted
## The big pages of the pause menu: categories on the left, a grid of cards with pictures in
## the middle, and on the right whatever you point at, larger and with a few words. When a
## category has more cards than fit, it gets more pages. What is on them comes from ActionList,
## ItemCatalog and CheatList, so nothing here has to change for new content.

const AWAY := 0.82  # metres from your eyes
const UP := -0.03
const TITLE := 0.36
const TOP := 0.255  # the upper edge of the cards
const TALL := 0.5  # what there is for them below that
const TABS := Vector2(-0.5, 0.235)  # middle of the categories, and how wide they are
const TAB := 0.056  # from one to the next, or less if there are many
const COLUMNS := 4
const ROWS := 3
const TILE := Vector2(0.162, 0.156)
const TILE_GAP := Vector2(0.17, 0.166)
const GRID := -0.281  # middle of the first column
const PICTURE := Vector2(0.15, 0.1125)
const SIDE := 0.49  # middle of what you point at
const LARGE := Vector2(0.3, 0.225)
const LINES := 10  # numbers on a page
const LINE := 0.05
const FOOT := -0.29  # the cards at the bottom
const FOOT_CARD := Vector2(0.15, 0.058)
const NEW := Color("ffd23f")
const DARK := Color("3a2a48")

var on := false
var _m: Pause
var _tab := {}  # the category last open on each page
var _sheet := 0
var _about: Array = []  # for each card what it says on the right, or {}
var _side := Node3D.new()
var _large: MeshInstance3D
var _words: Label3D
var _name: Label3D
var _values := []  # rows of numbers and their labels
var _again := []


func _init(menu: Pause) -> void:
	_m = menu


## Another page opens.
func clear() -> void:
	on = false
	_about.clear()
	_values.clear()
	if is_instance_valid(_side):
		_side.queue_free()


# --- The pages -------------------------------------------------------------

func actions(last: Array) -> void:
	_again = last
	var sections := []
	var newest := ActionList.newest()
	var fresh := []
	for s: Dictionary in ActionList.SECTIONS:
		for a: Dictionary in s.actions:
			if a.changed == newest:
				fresh.append([a, s.color])
	sections.append({name = "NEW", note = "New or changed in %s" % newest, color = NEW, all = fresh})
	for s: Dictionary in ActionList.SECTIONS:
		sections.append({name = s.name, note = s.note, color = s.color, all = s.actions.map(func(a: Dictionary) -> Array: return [a, s.color])})
	var tiles := func(s: Dictionary) -> Array:
		return s.all.map(func(e: Array) -> Dictionary:
			var a: Dictionary = e[0]
			var more: int = a.get("ways", []).size()
			return {name = a.name, note = a.note, color = e[1], picture = ActionList.picture(a.id), mark = a.changed == newest, does = _m.choose.bind(a),
				small = ("%d variants\n" % more if more > 0 else "") + "Last changed in %s" % a.changed})
	if not _tab.has(_m.page) and newest != _m._game.version():
		_tab[_m.page] = 1  # nothing new this time
	_open(sections, tiles)
	if not last.is_empty():
		_foot(1, "AGAIN", NEW, _m.act.bind(last[0], last[1]), {name = ActionList.title(last[0], last[1]), note = "What you chose last",
			picture = ActionList.picture(last[0], last[1])})


func ways(action: Dictionary) -> void:
	var all := [{name = "UP TO HER", note = "Like in a real run", color = NEW, picture = ActionList.picture(action.id), does = _m.act.bind(action.id)}]
	for w: Array in action.ways:
		all.append({name = w[1], note = action.note, color = Color("a77bff"), picture = ActionList.picture(action.id, w[0]), does = _m.act.bind(action.id, w[0])})
	for t: Dictionary in all:
		t.small = "Last changed in %s" % action.changed
	_open([{name = action.name, note = "Its variants", color = Color("a77bff")}], func(_s: Dictionary) -> Array: return all)


func items(does: Callable) -> void:
	_open(ItemCatalog.SECTIONS, func(s: Dictionary) -> Array:
		return s.items.map(func(i: Dictionary) -> Dictionary:
			return {name = i.name, note = String(Item.KINDS[i.kind].label).left(1).to_upper() + String(Item.KINDS[i.kind].label).substr(1), color = s.color, picture = ItemCatalog.picture(i.kind), does = does.bind(i.kind),
				small = "In the game since %s" % i.since}))


func numbers(sections: Array) -> void:
	_open(sections, Callable())


# --- Building them ---------------------------------------------------------

func _open(sections: Array, tiles: Callable) -> void:
	on = true
	_side = Node3D.new()
	_m._board.add_child(_side)
	_m._board.move_child(_side, 0)
	_large = _m._picture(null, LARGE, Color.WHITE, 106)
	_large.position = Vector3(SIDE, TOP - LARGE.y / 2.0, 0)
	_side.add_child(_large)
	_name = _text("", 0.00075, Vector3(SIDE, TOP - LARGE.y - 0.03, 0))
	_words = _text("", 0.00055, Vector3(SIDE, TOP - LARGE.y - 0.06, 0))
	_words.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_words.width = LARGE.x / _words.pixel_size
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD
	_side.add_child(_name)
	_side.add_child(_words)
	var at: int = clampi(_tab.get(_m.page, 0), 0, sections.size() - 1)
	var pitch := minf(TAB, TALL / sections.size())
	for i in sections.size():
		var s: Dictionary = sections[i]
		_card(s.name, Vector2(TABS.y, pitch * 0.9), Vector2(TABS.x, TOP - pitch * (i + 0.5)), s.color if i == at else DARK.lerp(s.color, 0.25),
			_turn_to.bind(i), {name = s.name, note = s.note})
	var section: Dictionary = sections[at]
	var most := LINES
	var all: Array = section.rows if section.has("rows") else tiles.call(section)
	if not section.has("rows"):
		most = COLUMNS * ROWS
	var sheets := maxi(1, ceili(float(all.size()) / most))
	_sheet = clampi(_sheet, 0, sheets - 1)
	all = all.slice(_sheet * most, (_sheet + 1) * most)
	if section.has("rows"):
		for i in all.size():
			_line(all[i], i)
		var n := 0
		for b: Array in section.get("buttons", []):
			_foot(1 + n, b[0], section.color, _do.bind(b[2]), {name = b[0], note = b[1]})
			n += 1
	else:
		for i in all.size():
			_tile(all[i], i)
	if sheets > 1:
		_foot(2, "<  BACK A PAGE", DARK.lightened(0.2), _leaf.bind(_sheet - 1) if _sheet > 0 else _leaf.bind(sheets - 1), {})
		_foot(3, "MORE  %d/%d  >" % [_sheet + 1, sheets], Color("6fa8ff"), _leaf.bind((_sheet + 1) % sheets), {})
	_foot(0, "BACK", Color("ff5470"), _m.back, {})
	tell(-1)
	_say(section)


func _turn_to(i: int) -> void:
	_tab[_m.page] = i
	_sheet = 0
	_m._show(_m.page)


func _leaf(to: int) -> void:
	_sheet = to
	_m._show(_m.page)


func _tile(t: Dictionary, i: int) -> void:
	var at := Vector2(GRID + (i % COLUMNS) * TILE_GAP.x, TOP - TILE.y / 2.0 - (i / COLUMNS) * TILE_GAP.y)
	var c := _card(t.name, TILE, at, t.color, t.does, t, -TILE.y / 2.0 + 0.018)
	if ResourceLoader.exists(t.picture):
		var texture: Texture2D = load(t.picture)
		var p := _m._picture(texture, _fit(texture, PICTURE), Color.WHITE, 106)
		p.position = Vector3(0, 0.0165, 0.007)
		c.add_child(p)
	if t.get("mark", false):
		var m := _text("NEW", 0.0005, Vector3(TILE.x / 2.0 - 0.022, TILE.y / 2.0 - 0.014, 0.012))
		m.modulate = NEW
		c.add_child(m)


## A number, with minus and plus if it can be changed.
func _line(r: Dictionary, i: int) -> void:
	var y := TOP - LINE * (i + 0.5)
	var left := GRID - TILE.x / 2.0
	var name_ := _text(r.name, 0.0006, Vector3(left, y, 0.002))
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_side.add_child(name_)
	var value := _text(CheatList.said(r), 0.0007, Vector3(left + 0.41, y, 0.002))
	value.modulate = NEW
	_side.add_child(value)
	_values.append([r, value])
	if not (r.set_to as Callable).is_valid():
		return
	for k in 2:
		_card("+" if k else "-", Vector2(0.075, LINE * 0.86), Vector2(left + 0.52 + 0.085 * k, y), Color("55c9a0") if k else Color("6fa8ff"),
			_change.bind(r, k * 2 - 1), {name = r.name, note = r.note})


func _change(r: Dictionary, way: int) -> void:
	_do(func() -> void: CheatList.change(r, way))


func _do(what: Callable) -> void:
	if not _m.may_cheat():
		return
	what.call()
	_m._title.text = "NUMBERS\nThis run is a test now"
	for v: Array in _values:
		(v[1] as Label3D).text = CheatList.said(v[0])


func _foot(place: int, heading: String, color: Color, does: Callable, about: Dictionary) -> void:
	var x: float = TABS.x if place == 0 else GRID + 0.015 + (place - 1) * 0.19
	_card(heading, FOOT_CARD if place > 0 else Vector2(TABS.y, FOOT_CARD.y), Vector2(x, FOOT), color, does, about)


func _card(heading: String, size: Vector2, at: Vector2, color: Color, does: Callable, about: Dictionary, down := 0.0) -> Node3D:
	var c := Node3D.new()
	c.set_meta("size", size)
	c.position = Vector3(at.x, at.y, 0)
	c.add_child(Toon.box(Vector3(size.x, size.y, 0.01), _m._paint(color.darkened(0.25), 104)))
	var l := _text(heading, 0.00068, Vector3(0, down, 0.012))
	var font := ThemeDB.fallback_font
	l.pixel_size = minf(l.pixel_size, size.x * 0.92 / maxf(1.0, font.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x))
	c.add_child(l)
	_m._board.add_child(c)
	_m.cards.append(c)
	_m._does.append(does)
	_about.append(about)
	return c


func _text(text: String, size: float, at: Vector3) -> Label3D:
	var l := _m._label(text, size, 112)
	l.position = at
	return l


static func _fit(t: Texture2D, room: Vector2) -> Vector2:
	var s := t.get_size()
	return s * minf(room.x / s.x, room.y / s.y)


# --- What you point at --------------------------------------------------------

func tell(card: int) -> void:
	if on and card >= 0 and card < _about.size() and not _about[card].is_empty():
		_say(_about[card])


func _say(a: Dictionary) -> void:
	var file: String = a.get("picture", "")
	var there := file != "" and ResourceLoader.exists(file)
	_large.visible = there
	if there:
		var texture: Texture2D = load(file)
		(_large.material_override as StandardMaterial3D).albedo_texture = texture
		(_large.mesh as QuadMesh).size = _fit(texture, LARGE)
	_name.text = a.name
	var wide := ThemeDB.fallback_font.get_string_size(a.name, HORIZONTAL_ALIGNMENT_LEFT, -1, _name.font_size).x
	_name.pixel_size = minf(0.00075, LARGE.x / maxf(1.0, wide))
	_words.text = String(a.note).replace("\n", " ") + ("\n\n" + a.small if a.get("small", "") != "" else "")
