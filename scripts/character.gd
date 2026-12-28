class_name Character
extends RefCounted
## One look for the friend: a folder inside models/friends that holds model.vrm or
## model.glb, and if wanted the same model without shoes and a character.cfg.
## Everything that differs between models lives in that folder, so a new one needs no
## code. The code only knows bones, face shapes and materials by their usual names;
## character.cfg fills in what those don't cover.

const ENDINGS := ["vrm", "glb"]
const SHAPES := "shapes"  # the simple body built in code, always there

## Folder name of the one to use. Empty means the first one found.
static var chosen := ""
## File name of your own outfit, without its ending. Empty means the first one.
static var outfit := ""

var id := ""
var title := ""
var model := ""
var barefoot := ""
var bones := {}  # humanoid role: bone name in the file
var faces := {}  # role in Rig.FACE: names of face shapes
var loose: Array[String] = []  # more words for bones that swing
var hidden: Array[String] = []  # meshes to leave out
var materials := {}  # AnimeLook.Kind: words in material names
var arms_out: Array[float] = [1.0, 1.0]  # how far to the side her hands hang, left and right, clear of what she wears there
var colours := {}  # "skin", "hair", "top", "arms" and "legs", for when you only see her blurred
var ridges := 0.0  # skin ridges across the second UV map of the feet
var prints: Array[Texture2D] = []  # the ridges and the folds under her feet, see soles.py
var print_area := Rect2()  # the part of the floor under her right foot that they show, in layout units
var dirt_area := Vector4.ZERO  # part of that map covered by the dirt map; zero for none
var smell := 1.0  # how strong her feet smell, next to the usual


## Every look on this device, always ending with the simple shapes.
static func all() -> Array[Character]:
	var out: Array[Character] = []
	var seen := {}
	for folder in Rig.folders():
		var friends: String = folder.path_join("friends")
		if DirAccess.dir_exists_absolute(friends):
			var names := DirAccess.get_directories_at(friends)
			names.sort()
			for n in names:
				var c := read(friends.path_join(n))
				if c != null and not seen.has(c.id):
					seen[c.id] = true
					out.append(c)
		# A single friend.glb straight in the models folder works too.
		var plain := _single(folder, "friend")
		if plain != null and not seen.has(plain.id):
			seen[plain.id] = true
			out.append(plain)
	var shapes := Character.new()
	shapes.id = SHAPES
	shapes.title = "Simple shapes"
	out.append(shapes)
	return out


static func current() -> Character:
	var list := all()
	for c in list:
		if c.id == chosen:
			return c
	return list[0]


## Your own outfits: one file each in models/player, or a single player.glb.
static func outfits() -> Array[Character]:
	var out: Array[Character] = []
	var seen := {}
	for folder in Rig.folders():
		var mine: String = folder.path_join("player")
		if DirAccess.dir_exists_absolute(mine):
			var names := DirAccess.get_files_at(mine)
			names.sort()
			for n in names:
				var id_ := n.get_basename()
				if n.get_extension().to_lower() in ENDINGS and not seen.has(id_):
					var c := Character.new()
					c.id = id_
					c.title = id_.capitalize()
					c.model = mine.path_join(n)
					seen[id_] = true
					out.append(c)
		var plain := _single(folder, "player")
		if plain != null and not seen.has(plain.id):
			seen[plain.id] = true
			out.append(plain)
	return out


## What you wear. Null if there is no model for you.
static func wearing() -> Character:
	var list := outfits()
	for c in list:
		if c.id == outfit:
			return c
	return null if list.is_empty() else list[0]


static func outfit_after(id_now: String) -> String:
	var ids := outfits().map(func(c: Character) -> String: return c.id)
	return "" if ids.is_empty() else ids[(ids.find(id_now) + 1) % ids.size()]


static func after(id_now: String) -> Character:
	var list := all()
	for i in list.size():
		if list[i].id == id_now:
			return list[(i + 1) % list.size()]
	return list[0]


## Null when the folder has no model in it.
static func read(folder: String) -> Character:
	var c := Character.new()
	c.id = folder.get_file()
	c.title = c.id.capitalize()
	c.model = _file(folder, "model")
	c.barefoot = _file(folder, "barefoot")
	if c.model == "":
		return null
	var f := ConfigFile.new()
	if f.load(folder.path_join("character.cfg")) == OK:
		c._apply(f, folder)
	return c


static func _single(folder: String, who: String) -> Character:
	var c := Character.new()
	c.id = who
	c.title = who.capitalize()
	c.model = _file(folder, who)
	c.barefoot = _file(folder, who + "_barefoot")
	return c if c.model != "" else null


static func _file(folder: String, base: String) -> String:
	for ending: String in ENDINGS:
		var path := folder.path_join("%s.%s" % [base, ending])
		if FileAccess.file_exists(path):
			return path
	return ""


func _apply(f: ConfigFile, folder: String) -> void:
	title = str(f.get_value("character", "name", title))
	hidden = _words(f.get_value("character", "hide", []))
	loose = _words(f.get_value("character", "loose", []))
	if f.has_section("bones"):
		for role in f.get_section_keys("bones"):
			bones[role] = str(f.get_value("bones", role))
	if f.has_section("faces"):
		for role in f.get_section_keys("faces"):
			faces[role] = _words(f.get_value("faces", role))
	if f.has_section("materials"):
		for key in f.get_section_keys("materials"):
			var kind: int = AnimeLook.Kind.get(key.to_upper(), -1)
			if kind >= 0:
				materials[kind] = _words(f.get_value("materials", key))
	var out = f.get_value("body", "arms_out", [])
	if out is Array and out.size() == 2:
		arms_out = [_number(out[0], arms_out[0]), _number(out[1], arms_out[1])]
	if f.has_section("colours"):
		for part in f.get_section_keys("colours"):
			colours[part] = Color.from_string(str(f.get_value("colours", part)), Color.GRAY)
	ridges = _number(f.get_value("feet", "ridges", 0.0), 0.0)
	smell = clampf(_number(f.get_value("feet", "smell", 1.0), 1.0), 0.0, 2.0)
	var under = f.get_value("feet", "print_area", [])
	if under is Array and under.size() == 4:
		print_area = Rect2(_number(under[0], 0.0), _number(under[1], 0.0), _number(under[2], 1.0), _number(under[3], 1.0))
		for map: String in ["sole_ridges.png", "sole_creases.png"]:
			var at: String = folder.path_join(map)
			if ResourceLoader.exists(at):
				prints.append(load(at))
	var area = f.get_value("feet", "dirt_area", [])
	if area is Array and area.size() == 4:
		dirt_area = Vector4(_number(area[0], 0.0), _number(area[1], 0.0), _number(area[2], 0.0), _number(area[3], 0.0))


static func _number(value, otherwise: float) -> float:
	return float(value) if value is float or value is int else otherwise


## One name or a list of them, in lower case.
static func _words(value) -> Array[String]:
	var out: Array[String] = []
	for w in (value if value is Array else [value]):
		out.append(str(w).to_lower())
	return out
