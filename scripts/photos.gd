class_name Photos
extends RefCounted
## The album: every picture you have taken, with the phone, the polaroid or off the screen.
## They are files on the headset and stay there from one run to the next. What hangs on
## the walls belongs to a run and only knows the number of its picture.

const MOST := 60  # the oldest one that hangs nowhere goes first
const LONG := 640  # dots of the longer side
const QUALITY := 0.88
const BORDER := 0.045  # of a print, as a share of its shorter side
const PAPER := Color("fbf7ee")

static var FOLDER := "user://photos/"  # tests have their own
static var _count := -1  # of all(), or -1 after a change
static var _aspects := {}
static var _raw := {}  # textures of whole pictures, only the last few
static var _sheets := {}  # and of prints


## The numbers of all pictures, the oldest first.
static func all() -> Array[int]:
	var out: Array[int] = []
	if DirAccess.dir_exists_absolute(FOLDER):
		for file in DirAccess.get_files_at(FOLDER):
			if file.ends_with(".jpg"):
				out.append(int(file.get_basename()))
	out.sort()
	return out


static func count() -> int:
	if _count < 0:
		_count = all().size()
	return _count


static func add(image: Image, kept: Array = []) -> int:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var have := all()
	var id: int = 1 if have.is_empty() else have[-1] + 1
	image = image.duplicate()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGB8)
	var by := float(LONG) / maxi(image.get_width(), image.get_height())
	if by < 1.0:
		image.resize(maxi(1, roundi(image.get_width() * by)), maxi(1, roundi(image.get_height() * by)), Image.INTERPOLATE_BILINEAR)
	image.save_jpg(_file(id), QUALITY)
	_count = -1
	for old in have:
		if have.size() < MOST:
			break
		if old not in kept:
			remove(old)
			have = all()
	return id


static func remove(id: int) -> void:
	DirAccess.remove_absolute(_file(id))
	_aspects.erase(id)
	_raw.erase(id)
	_count = -1


static func has(id: int) -> bool:
	return FileAccess.file_exists(_file(id))


static func _file(id: int) -> String:
	return FOLDER + "%05d.jpg" % id


static func image(id: int) -> Image:
	var out: Image = Image.load_from_file(_file(id)) if has(id) else null
	if out == null or out.is_empty():
		out = Image.create(64, 48, false, Image.FORMAT_RGB8)
		out.fill(Color("8a84a0"))
	return out


## Width by height.
static func aspect(id: int) -> float:
	if not _aspects.has(id):
		var it := image(id)
		_aspects[id] = float(it.get_width()) / it.get_height()
	return _aspects[id]


## The whole picture, for a screen.
static func texture(id: int) -> Texture2D:
	if not _raw.has(id):
		while _raw.size() >= 8:
			_raw.erase(_raw.keys()[0])
		_raw[id] = ImageTexture.create_from_image(image(id))
	return _raw[id]


## As a sheet of paper, border and all. An instant one is square, with room to write below.
static func printed(id: int, instant := false) -> Texture2D:
	var key := [id, instant]
	var known: Variant = _sheets[key].get_ref() if _sheets.has(key) else null
	if known != null:
		return known
	var it := image(id)
	var sheet: Image
	if instant:
		var side := mini(it.get_width(), it.get_height())
		var off := (it.get_size() - Vector2i(side, side)) / 2
		it = it.get_region(Rect2i(off, Vector2i(side, side)))
		it.resize(282, 282, Image.INTERPOLATE_BILINEAR)
		sheet = Image.create(320, 384, false, Image.FORMAT_RGB8)
		sheet.fill(PAPER)
		sheet.blit_rect(it, Rect2i(0, 0, 282, 282), Vector2i(19, 19))
	else:
		var edge := roundi(mini(it.get_width(), it.get_height()) * BORDER)
		sheet = Image.create(it.get_width() + 2 * edge, it.get_height() + 2 * edge, false, Image.FORMAT_RGB8)
		sheet.fill(PAPER)
		sheet.blit_rect(it, Rect2i(Vector2i.ZERO, it.get_size()), Vector2i(edge, edge))
	sheet.generate_mipmaps()
	var out := ImageTexture.create_from_image(sheet)
	_sheets[key] = weakref(out)
	return out
