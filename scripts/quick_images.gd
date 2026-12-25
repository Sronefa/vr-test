class_name QuickImages
extends GLTFDocumentExtension
## Reads the pictures inside a model file. Large ones are made smaller before they
## become textures, on several cores at once, and pictures the game's look never uses
## are skipped. On the headset this is most of the time it takes to load a character.

## Pictures that were already read, by content: the barefoot copy of a model repeats most of them.
static var _known := {}

# Exported because the engine works with a copy, which only takes these along.
@export var limit := 1024
@export var keep_detail := false  # skin ridges and the dirt map, at full size

var _jobs: Array[Dictionary] = []
var _next := 0


func _import_preflight(state: GLTFState, _extensions: PackedStringArray) -> Error:
	_jobs.clear()
	_next = 0
	var json := state.json
	var uses := _uses(json)
	var views: Array = json.get("bufferViews", [])
	var images: Array = json.get("images", [])
	for i in images.size():
		var job := {use = uses.get(i, ""), size = -1, bytes = PackedByteArray(), image = null, key = ""}
		_jobs.append(job)
		if not images[i].has("bufferView"):
			continue
		var view: Dictionary = views[int(images[i].bufferView)]
		job.size = int(view.byteLength)
		if job.use == "" or int(view.get("buffer", 0)) != 0:
			continue
		var from := int(view.get("byteOffset", 0))
		job.bytes = state.glb_data.slice(from, from + int(view.byteLength))
		job.key = "%s %d %s" % [job.use, limit, _digest(job.bytes)]
		job.image = _known.get(job.key)
	var todo := _jobs.filter(func(j: Dictionary) -> bool: return j.image == null and not j.bytes.is_empty())
	if not todo.is_empty():
		var task := WorkerThreadPool.add_group_task(func(n: int) -> void:
			todo[n].image = _read(todo[n].bytes, todo[n].use), todo.size())
		WorkerThreadPool.wait_for_group_task_completion(task)
	if _known.size() > 30:
		_known.clear()  # a few characters' worth is enough
	for job in _jobs:
		job.bytes = PackedByteArray()
		if job.image != null:
			_known[job.key] = job.image
	return OK


## Called for every picture, in the order of the file.
func _parse_image_data(_state: GLTFState, data: PackedByteArray, _mime: String, into: Image) -> Error:
	var job := {use = "detail", image = null}
	while _next < _jobs.size():
		_next += 1
		if _jobs[_next - 1].size == data.size():
			job = _jobs[_next - 1]
			break
	var image: Image = job.image
	if image == null:
		image = _read(data, job.use) if job.use != "" else Image.create(4, 4, false, Image.FORMAT_RGB8)
	if image == null:
		return ERR_SKIP  # some other format: the engine may know it
	into.copy_from(image)
	return OK


## What each picture is for: "color", "detail" for one that stays as it is, or missing if nothing needs it.
func _uses(json: Dictionary) -> Dictionary:
	var textures: Array = json.get("textures", [])
	var out := {}
	var mark := func(slot: Variant, use: String) -> void:
		if slot is Dictionary and int(slot.get("index", -1)) < textures.size() and slot.has("index"):
			var picture := int(textures[int(slot.index)].get("source", -1))
			if out.get(picture, "") != "detail":
				out[picture] = use
	for m: Dictionary in json.get("materials", []):
		mark.call(m.get("pbrMetallicRoughness", {}).get("baseColorTexture"), "color")
		mark.call(m.get("emissiveTexture"), "color")
		if keep_detail:
			mark.call(m.get("normalTexture"), "detail")
			mark.call(m.get("occlusionTexture"), "detail")
	return out


func _read(bytes: PackedByteArray, use: String) -> Image:
	var image := Image.new()
	var result := ERR_FILE_UNRECOGNIZED
	if bytes.size() > 12 and bytes[0] == 0x89 and bytes[1] == 0x50:
		result = image.load_png_from_buffer(bytes)
	elif bytes.size() > 12 and bytes[0] == 0xff and bytes[1] == 0xd8:
		result = image.load_jpg_from_buffer(bytes)
	if result != OK or image.is_empty():
		return null
	# Halving is many times faster than any other resize.
	while use == "color" and maxi(image.get_width(), image.get_height()) >= limit * 2:
		image.shrink_x2()
	var longest := maxi(image.get_width(), image.get_height())
	if use == "color" and longest > limit:
		var by := float(limit) / longest
		image.resize(maxi(1, int(image.get_width() * by)), maxi(1, int(image.get_height() * by)), Image.INTERPOLATE_LANCZOS)
	image.generate_mipmaps()
	return image


static func _digest(bytes: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(bytes)
	return h.finish().hex_encode()
