class_name Speech
extends Label3D
## What she says, in the direction of her head but close to your eyes, so that nothing is
## ever in front of it: not her hair, not the table you hide under. It stands above her
## head, or below her chin when she is too close for that. When she is outside your view
## it waits at the edge on her side.

const APART := 2.6  # metres from your eyes, unless a wall is closer
const NEAREST := 0.8
const LINE := 0.039  # height of the letters, in radians
const LETTER := 70.0  # the same height in the pixels of the font
const SIDE := 0.28  # radians from the middle of your view at most
const TOP := 0.35
const BOTTOM := -0.38
const GAP := 0.03  # between her head and the text
const HEAD := 2.7  # layout units from the middle of her head to the ends of her hair
const ABOVE_HINT := 0.17  # while a hint is in the middle of your view

var hint := false
var _way := Vector3.ZERO  # smoothed, in the world
var _below := false
var _half := 0.0  # of the height of the text, in radians


func _init() -> void:
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	layers = FaceGoo.HIDDEN
	render_priority = 61  # under the vision effects, so it still goes dark with the rest
	outline_render_priority = 60
	font_size = 96
	outline_size = 28
	width = 1300.0
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modulate = Color("fff7fb")
	outline_modulate = Color("5a1840")
	visible = false


## Every drawn frame, or it would shake when you turn your head.
func place(eyes: Transform3D, her: Vector3, dt: float) -> void:
	var view := eyes.basis.orthonormalized()
	var to := her - eyes.origin
	var want := view * aim(view.inverse() * to, HEAD * Kitchen.K)
	# When it appears it is there at once. After that it glides.
	_way = want if _way == Vector3.ZERO else _way.slerp(want, minf(1.0, dt * 7.0)).normalized()
	var apart := APART
	var ray := PhysicsRayQueryParameters3D.create(eyes.origin, eyes.origin + _way * APART, Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		apart = eyes.origin.distance_to(hit.position) * 0.9
	apart = clampf(minf(apart, (to.length() - HEAD * Kitchen.K) * 0.9), NEAREST, APART)
	pixel_size = apart * LINE / LETTER
	global_position = eyes.origin + _way * apart


func write(what: String, fresh: bool) -> void:
	if fresh:
		_way = Vector3.ZERO
		_below = false
	if what != text:
		text = what
		var letters := font if font != null else ThemeDB.fallback_font
		_half = letters.get_multiline_string_size(what, horizontal_alignment, width, font_size).y * 0.5 * LINE / LETTER


## Which way the text goes, seen from your eyes (-Z is ahead), for a head at `to`.
func aim(to: Vector3, radius: float) -> Vector3:
	var side := atan2(to.x, -to.z)
	var high := atan2(to.y, Vector2(to.x, to.z).length())
	var wide := asin(clampf(radius / maxf(to.length(), 0.01), 0.0, 1.0))
	var gap := GAP + _half
	var over := high + wide + gap
	_below = over > (TOP - 0.08 if _below else TOP)
	var up := high - wide - gap if _below else over
	up = clampf(up, ABOVE_HINT if hint else BOTTOM, TOP)
	side = clampf(side, -SIDE, SIDE)
	return Vector3(sin(side) * cos(up), sin(up), -cos(side) * cos(up))
