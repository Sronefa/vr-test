class_name DenPhoto
extends Node3D
## Pictures: the polaroid that you put together, the printer that puts what is in the album
## on paper, and a button on the television that keeps what is on the screen. The album
## itself is in photos.gd, and the camera of the phone in smartphone.gd.

## Which parts go into which body, by hand. The last entry is what they make.
const SETS := {"cam_body": ["cam_lens", "cam_flash", "nest_polaroid"], "pho_body": ["pho_roller", "pho_ink", "nest_photo_printer"]}
const PLACES := {"cam_lens": Vector3(-0.02, 0.01, -0.12), "cam_flash": Vector3(0.04, 0.17, 0.0), "pho_roller": Vector3(0, 0.07, -0.02), "pho_ink": Vector3(-0.26, 0.09, 0.15)}
const FITS := 0.26  # metres
const LOADS := {"nest_polaroid": 9, "nest_photo_printer": 21}  # full, and 1 is empty
const SIGHT := 58.0  # degrees
const DEVELOPS := 28.0  # seconds
const FEED := 5.0  # seconds for a photo, twice that for a poster
const SLOT := {"nest_polaroid": Vector3(0, -0.095, -0.13), "nest_photo_printer": Vector3(0, -0.09, -0.32)}
const FLASH := 16.0  # layout units from which a flash can't be missed

var decor: DenDecor
var den: Den
var game: Node3D
var job := {}  # what is on its way out: id, kind and seconds left
var snapper := Snapper.new()
var _p: Player
var _fits := 0.0
var _out := {}  # a print that still sticks in the slot: item, from and how far it is out
var _developing := {}
var _flash := MeshInstance3D.new()
var _shining := 0.0
var _ready_in := 0.0


func setup(d: Den) -> void:
	den = d
	game = d.game
	_p = game.player
	add_child(snapper)
	_flash.mesh = DenThings._soft(Vector2(1.6, 1.6))
	_flash.material_override = DenThings._shine()
	_flash.top_level = true
	_flash.visible = false
	add_child(_flash)


func reset() -> void:
	job = {}
	_out = {}
	_developing.clear()
	_fits = 0.0


func leave() -> void:
	_flash.visible = false


func draws() -> float:
	return DenDecor.DRAIN.photo if printing() else 0.0


func tick(dt: float, near: bool) -> void:
	_ready_in = maxf(0.0, _ready_in - dt)
	_shining -= dt
	_flash.visible = _shining > 0.0
	_assemble(dt)
	_develop(dt)
	_slide(dt)
	for h in _p.hands:
		if h.item == null:
			continue
		if h.item.kind == "nest_polaroid" and decor.pulls(h):
			_snap(h)
		elif h.item.kind == "nest_paper":
			_load(h)
	if near:
		_print(dt)


## The tape shows once a picture hangs.
func pin(i: Item, on: bool) -> void:
	if i.kind in DenThings.PICTURES:
		(i._visual.get_child(0).get_node("Tape") as Node3D).visible = on


# --- Putting them together ------------------------------------------------

func _assemble(dt: float) -> void:
	for h in _p.hands:
		if h.item == null or not PLACES.has(h.item.kind):
			continue
		var part := h.item
		for body: Item in decor._all():
			if not SETS.has(body.kind) or body.stowed:
				continue
			var which: int = SETS[body.kind].find(part.kind)
			if which < 0 or (body.uses - 1) & (1 << which):
				continue
			if body.to_global(PLACES[part.kind]).distance_to(part.global_position) > FITS:
				continue
			_fits += dt
			h.buzz(0.2, 0.03)
			if _fits > 0.35:
				_fits = 0.0
				_fit(h, body, which)
			return
	_fits = 0.0


func _fit(h: Hand, body: Item, which: int) -> void:
	h.drop(Vector3.ZERO).queue_free()
	body.uses += 1 << which
	show_parts(body)
	h.buzz(0.8, 0.12)
	game.sfx.play("plug", body.global_position, 0.0, 1.2)
	if body.uses < 4:
		game.hint("Click. One more part.", 2.5)
		return
	var made: String = SETS[body.kind][2]
	var hand := body.holder as Hand
	var at := body.global_transform
	if hand != null:
		hand.drop(Vector3.ZERO)
	body.queue_free()
	var out: Item = game._add_item(made, at.origin)
	out.global_basis = at.basis.orthonormalized()
	if hand != null:
		out.grab(hand)
		hand.item = out
	game.hint("A camera, all your own.\nAim, and pull the trigger. Mind the flash." if made == "nest_polaroid" else "A photo printer!\nIts pictures are on the computer, under Photos.\nThe yellow button on the television keeps what it shows.", 7.0)


static func show_parts(body: Item) -> void:
	for n in 2:
		(body._visual.get_child(0).get_node("Part%d" % (n + 1)) as Node3D).visible = (body.uses - 1) & (1 << n) != 0


func _load(h: Hand) -> void:
	var at := h.item.global_position
	var near := decor._all().filter(func(i: Item) -> bool:
		return LOADS.has(i.kind) and not i.stowed and i.uses < LOADS[i.kind] and i.gap_to(at) < 0.22)
	near.sort_custom(func(a: Item, b: Item) -> bool: return a.global_position.distance_to(at) < b.global_position.distance_to(at))
	for i: Item in near:
		var takes := mini(LOADS[i.kind] - i.uses, h.item.uses)
		i.uses += takes
		h.item.uses -= takes
		h.buzz(0.6, 0.08)
		game.sfx.play("feed", i.global_position, -4.0, 1.4)
		game.hint("%d sheets are in it." % (i.uses - 1), 2.5)
		if h.item.uses <= 0:
			h.drop(Vector3.ZERO).queue_free()
		return


# --- The polaroid ---------------------------------------------------------

func _snap(h: Hand) -> void:
	var cam := h.item
	if _ready_in > 0.0:
		return
	if cam.uses <= 1:
		game.sfx.play("joint", cam.global_position, -4.0, 1.5)
		game.hint("Click. It is out of paper.", 2.5)
		return
	_ready_in = 1.6
	cam.uses -= 1
	h.buzz(1.0, 0.1)
	var from := cam.global_transform * Transform3D(Basis.IDENTITY, Vector3(-0.02, 0.01, -0.2))
	game.sfx.play("shutter", from.origin, 0.0)
	cam.visible = false
	snapper.belongs_to(_p.own)
	var image: Image = await snapper.shoot(from, SIGHT, Vector2i(480, 480))
	snapper.belongs_to(null)
	if not is_instance_valid(cam):
		return
	cam.visible = true
	_flash.global_position = cam.to_global(Vector3(0.04, 0.17, -0.12))
	_flash.global_basis = Basis.looking_at(_flash.global_position - _p.head() if _flash.global_position.distance_to(_p.head()) > 0.05 else Vector3.FORWARD)
	(_flash.material_override as StandardMaterial3D).albedo_color = Color.WHITE
	_shining = 0.09
	_seen_from_afar(from.origin)
	if image == null:
		return
	image.convert(Image.FORMAT_RGB8)
	image.adjust_bcs(1.12, 1.08, 0.88)  # the flash, and what the years did to the paper
	var id := Photos.add(image, kept())
	var out: Item = game._add_item("nest_instant", cam.to_global(SLOT.nest_polaroid), id)
	out.freeze = true
	_developing[out] = 0.0
	_show_developed(out, 0.0)
	_out = {"item": out, "from": cam, "t": 0.0, "whole": 0.9}
	if not den._told.has("polaroid"):
		den._told["polaroid"] = true
		game.hint("Pull it out, and give it a moment.\nYou see it better and better.", 5.0)


## Light that no lamp of hers makes. Out in the house she comes to see what that was.
func _seen_from_afar(at: Vector3) -> void:
	var her: Friend = game.friend
	if Kitchen.in_hole(at, 0.0) or not her.enabled or her.away or her.mode == Friend.Mode.CLUELESS and randf() < 0.5:
		return
	if Kitchen.room_of(at) != Kitchen.room_of(her.body.ground) or game.kitchen.bedroom.bed.asleep():
		return
	var off := (at - her.body.eye()) / Kitchen.K
	var ahead := her.body.gaze()
	var before := Vector2(ahead.x, ahead.z).normalized().dot(Vector2(off.x, off.z).normalized())
	if off.length() > FLASH and before < 0.1:
		return
	her.say(["What was that?", "Did something just flash?", "Huh. Lightning? In here?"].pick_random(), 3.0)
	if her.mode != Friend.Mode.CLUELESS:
		her.suspicion.hear(0.75, at)


func _develop(dt: float) -> void:
	for i: Variant in _developing.keys():
		if not is_instance_valid(i) or i.is_queued_for_deletion():
			_developing.erase(i)
			continue
		_developing[i] += dt / DEVELOPS
		_show_developed(i, minf(1.0, _developing[i]))
		if _developing[i] >= 1.0:
			_developing.erase(i)


static func _show_developed(i: Item, share: float) -> void:
	((i._visual.get_child(0).get_node("Print") as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("developed", share)


## A print comes out bit by bit and waits there until you take it.
func _slide(dt: float) -> void:
	if _out.is_empty():
		return
	var i: Variant = _out.item
	var from: Variant = _out.from
	if not is_instance_valid(i) or i.is_queued_for_deletion() or i.holder != null:
		_out = {}
		return
	if not is_instance_valid(from) or from.stowed:
		i.freeze = false
		_out = {}
		return
	_out.t = minf(1.0, _out.t + dt / _out.whole)
	var tall: float = i._size.y
	# Lying flat, face up, its foot in the slot.
	var lies: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), SLOT[from.kind] + Vector3(0, 0, -tall * (_out.t - 0.5) + (0.06 if _out.t >= 1.0 else 0.0)))
	i.global_transform = from.global_transform.orthonormalized() * lies


# --- Prints of the album --------------------------------------------------

func device() -> Item:
	var there := decor.standing("nest_photo_printer")
	return there[0] if not there.is_empty() else null


func printing() -> bool:
	return not job.is_empty() and den.powered() and device() != null


func sheets() -> int:
	return 0 if device() == null else device().uses - 1


## Why it can't print, or "".
func refuses(kind: String) -> String:
	if device() == null:
		return "No photo printer found."
	if not job.is_empty():
		return "One at a time, please."
	if not _out.is_empty() and _out.from == device():
		return "Take the last one out first."
	if sheets() < need(kind):
		return "It needs more paper."
	return ""


static func need(kind: String) -> int:
	return 3 if kind == "nest_poster" else 1


func order(id: int, kind: String) -> void:
	device().uses -= need(kind)
	job = {"id": id, "kind": kind, "left": FEED * (2.0 if kind == "nest_poster" else 1.0)}


func _print(dt: float) -> void:
	var it := device()
	if it != null:
		var lamp := it._visual.get_child(0).get_node("Lamp") as MeshInstance3D
		(lamp.material_override as StandardMaterial3D).albedo_color = Color("4a4458") if not den.powered() else (Color("ff4a3c") if it.uses <= 1 else Color("5cff8a"))
	if not printing():
		return
	var was: float = job.left
	job.left -= dt
	if ceilf(was) != ceilf(job.left):
		game.sfx.play("feed", it.global_position, -6.0, randf_range(0.92, 1.05))
	if job.left > 0.0:
		return
	var out: Item = game._add_item(job.kind, it.to_global(SLOT.nest_photo_printer), job.id)
	out.freeze = true
	_out = {"item": out, "from": it, "t": 0.0, "whole": 1.6}
	job = {}


## Pictures that hang or lie about somewhere, and must not be thrown away.
func kept() -> Array:
	var out := []
	for i: Item in decor._all():
		if i.kind in DenThings.PICTURES:
			out.append(i.look)
	return out


# --- What is on the screen ------------------------------------------------

func capture() -> void:
	if not den.runs("den_computer"):
		den._say_once("It needs the computer to keep pictures.")
		return
	var from: Texture2D = den._film.get_texture() if den.now()[0] == "camera" else den._view.get_texture()
	var image: Image
	if DisplayServer.get_name() == "headless":
		image = Image.create(64, 36, false, Image.FORMAT_RGB8)
	else:
		image = from.get_image()
	if image == null:
		return
	Photos.add(image, kept())
	den._open = 0.55  # the picture blinks
	game.sfx.play("shutter", den._here.den_tv.global_position, -4.0, 1.3)
	game.hint("Kept. It is on the computer, under Photos.", 2.5)
