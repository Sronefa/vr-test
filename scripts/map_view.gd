class_name MapView
extends Node3D
## What goes on in her head, painted on the floor, for testing: the redder a spot, the more she
## thinks that you are there. Blue is where you could be as well, and bare floor is what she has
## ruled out. The pole stands where she is going to look. An option on the CHEATS page; it only
## reads, so the run still counts.

const EVERY := 300  # spots for each frame
const COLD := Color(0.2, 0.45, 1.0, 0.3)
const HOT := Color(1.0, 0.1, 0.2, 0.75)
const HIGH := 26.0  # metres

var _her: Friend
var _spots := MultiMeshInstance3D.new()
var _pole: MeshInstance3D
var _laid := 0  # spots that have their place
var _next := 0
var _most := 0.0
var _seen_most := 0.0


func _init(her: Friend) -> void:
	_her = her
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS  # also when you switch it on in the pause menu
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var square := PlaneMesh.new()
	square.size = Vector2.ONE * Hunch.PITCH * 0.86 * Kitchen.K
	square.material = paint
	_spots.multimesh = MultiMesh.new()
	_spots.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_spots.multimesh.use_colors = true
	_spots.multimesh.mesh = square
	_spots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_spots)
	var yellow := StandardMaterial3D.new()
	yellow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	yellow.albedo_color = Color("ffd23f")
	yellow.no_depth_test = true
	_pole = Toon.mesh(BoxMesh.new(), yellow)
	(_pole.mesh as BoxMesh).size = Vector3(0.3, HIGH, 0.3)
	_pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pole)


func _process(_dt: float) -> void:
	if not visible:
		return
	var map := _her.hunch
	var there := map.ready() and _her.enabled
	_spots.visible = there and map.on
	var level := _her.suspicion.level
	_pole.visible = _her.enabled and not _her.away and level >= Suspicion.Level.CURIOUS
	_pole.global_position = _her.suspicion.last_known + Vector3(0, HIGH / 2.0, 0)
	if not there:
		return
	var all := _spots.multimesh
	if _laid != map.spots.size():
		_laid = map.spots.size()
		all.instance_count = _laid
		for i in _laid:
			all.set_instance_transform(i, Transform3D(Basis.IDENTITY, map.spots[i] + Vector3(0, 0.08 - (Hunch.LOW if map.spots[i].y < 1.0 else 0.0), 0)))
			all.set_instance_color(i, Color.TRANSPARENT)
	for n in mini(EVERY, _laid):
		var c := map.chance(_next)
		_seen_most = maxf(_seen_most, c)
		all.set_instance_color(_next, Color.TRANSPARENT if c <= 0.0005 else COLD.lerp(HOT, sqrt(clampf(c / maxf(_most, 0.001), 0.0, 1.0))))
		_next += 1
		if _next >= _laid:
			_next = 0
			_most = _seen_most
			_seen_most = 0.0
