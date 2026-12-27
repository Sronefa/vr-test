extends SceneTree
## Takes the picture of every item for the ITEMS page, into props/items/:
##   xvfb-run -a godot --path . --fixed-fps 72 -s tools/item_pictures.gd [-- KINDS]
## Afterwards run godot --headless --import. Without kinds it takes only those that are missing.
## The item floats in the kitchen by day, and the camera sees nothing but the item.

const PIXELS := 224
const ONLY := 1 << 19  # render layer
const FROM := Vector3(0.75, 0.62, 1.0)  # where the camera looks from
const AT := Vector3(-4, 14, 8)  # layout units
const TURNED := {"sword": 0.9, "wand": 1.2, "match": 0.9, "nail": 0.6, "nest_broom": 0.9, "smartphone": 0.6, "den_computer": 0.3, "computer": 0.3,
	"nest_photo": PI + 0.5, "nest_poster": PI + 0.5, "nest_instant": PI + 0.5, "nest_sign": PI + 0.4, "nest_fairy": PI + 0.6, "den_tv": PI + 0.4,
	"nest_figure": PI + 0.4, "nest_polaroid": PI + 0.4, "cam_body": PI + 0.4, "cam_lens": PI, "cam_flash": PI, "nest_speaker": PI, "nest_earbud": PI}


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false  # drawing every frame would take ages
	_run()


func _run() -> void:
	var folder := ItemCatalog.PICTURES
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 30:
		await process_frame
	game.start(Friend.Mode.CLUELESS)
	game.friend.enabled = false
	game.player.put(Vector3(-10, 0.05, 20), 0.0)
	for i in 30:
		await process_frame
	paused = true
	var view := SubViewport.new()
	view.size = Vector2i(PIXELS, PIXELS) * 2
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.cull_mask = ONLY
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	cam.environment = env
	view.add_child(cam)
	var kinds: Array = OS.get_cmdline_user_args()
	if kinds.is_empty():
		kinds = Item.KINDS.keys().filter(func(k: String) -> bool: return not FileAccess.file_exists(folder + k + ".png"))
	var at := AT * Kitchen.K
	# Something to see on the photos.
	Photos.FOLDER = "user://item_pictures/"
	var photo := (load("res://props/house_pictures.png") as Texture2D).get_image()
	if photo.is_compressed():
		photo.decompress()
	Photos.add(photo.get_region(Rect2i(145, 830, 390, 250)))
	for kind: String in kinds:
		var item := Item.create(kind, Photos.all()[-1] if kind in DenThings.PICTURES else 5)
		item.freeze = true
		game.add_child(item)
		item.global_position = at
		item.rotation.y = TURNED.get(kind, 0.0)
		await process_frame
		if item._below != null:
			item._below.visible = false
		_light_up(game, item)
		cam.look_at_from_position(at + FROM, at)
		var into := Transform3D(cam.global_basis.inverse(), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -at)
		var box := AABB()
		var first := true
		for m: MeshInstance3D in item.find_children("*", "MeshInstance3D", true, false):
			if m.mesh == null or not m.is_visible_in_tree():
				continue
			m.layers |= ONLY
			for v in _corners(m):  # in the camera's own axes, so that long things fit as well
				var p := into * (m.global_transform * v)
				box = AABB(p, Vector3.ZERO) if first else box.expand(p)
				first = false
		cam.size = maxf(box.size.x, box.size.y) * 1.1
		cam.global_position = at + cam.global_basis * box.get_center() + FROM.normalized() * (box.size.length() + 1.0)
		cam.near = 0.01
		cam.far = box.size.length() * 2.0 + 3.0
		RenderingServer.render_loop_enabled = true
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		RenderingServer.render_loop_enabled = false
		image.resize(PIXELS, PIXELS, Image.INTERPOLATE_LANCZOS)
		image.save_png(ProjectSettings.globalize_path(folder + kind + ".png"))
		item.free()
	print("%d pictures" % kinds.size())
	quit()


## Switched on, as it hangs in the nest.
static func _light_up(game: Node3D, item: Item) -> void:
	var model := item._visual.get_child(0)
	match item.kind:
		"nest_sign":
			var face := model.get_node("LampWords") as MeshInstance3D
			(face.material_override as StandardMaterial3D).albedo_color = DenThings.color(1).lerp(Color.WHITE, 0.3)
			model.get_node("LampHalo").visible = false
			game.den.decor._write(face)
		"nest_fairy":
			for n in 2:
				((model.get_node("LampFairy%d" % n) as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color("ffdf9a")


## Every few points of its surface: the box around it would be much too large for a stick.
static func _corners(m: MeshInstance3D) -> PackedVector3Array:
	var faces := m.mesh.get_faces()
	if faces.is_empty():
		var out := PackedVector3Array()
		for i in 8:
			out.append(m.get_aabb().get_endpoint(i))
		return out
	return faces
