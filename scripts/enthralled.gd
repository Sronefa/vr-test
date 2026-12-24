class_name Enthralled
extends RefCounted
## After the last blackout. You are not dead, and you never leave. Nothing here can be
## won, escaped or waited out: it goes on until the player lets go of it.

const DARK := 9.0  # seconds of nothing before she has you
const ROUND := 55.0  # one of her visits, then darkness again
const HOLD := 1.5
const COMFORT := Color(0.42, 0.2, 0.26)
const HERS := ["There you are.", "No more running? Good.", "You don't even look\nat the door any more.",
	"I forgot you in here for a while.\nDid you notice?", "So quiet. I like you like this.", "Sleep. I'll be here.\nI'll always be here.",
	"What was your name again?\n...It doesn't matter."]
const YOURS := ["It smells like home.", "You can't remember why you ran.", "You try to stand. You don't want to.",
	"There was something you had to do.", "You wait for her steps.", "It was never cold outside. Was there an outside?"]

var in_sock := false
var held := 0.0  # how long the player has been letting go
var _game: Node3D
var _time := 0.0
var _line := 0
var _toes := 0.0
var _mouth := Vector3.ZERO
var _way := Vector3.RIGHT  # from the mouth of the sock to its toes


func _init(game: Node3D, place: String) -> void:
	_game = game
	in_sock = place == "sock"
	_line = randi() % HERS.size()


## True once the player has let go.
func run(dt: float, letting_go: bool) -> bool:
	var before := _time
	_time += dt
	var fx: VisionFx = _game.player.fx
	if _time < DARK:
		fx.blackout = 1.0
		_game.sfx.muffle(1.0)
		# Her steps come closer.
		for i in 6:
			var at := 2.5 + i * 1.0
			if before < at and _time >= at:
				_game.sfx.play("thud", _game.player.head() + Vector3(0, 0, 1), -16.0 + 4.0 * i, 0.9)
		return false
	if before < DARK:
		_open()
	held = held + dt if letting_go else 0.0
	var t := fmod(_time - DARK, ROUND)
	var last := t - dt
	fx.blackout = clampf(1.0 - t / 4.0, 0.0, 1.0) + clampf((t - ROUND + 4.0) / 3.0, 0.0, 1.0)
	fx.blackout = maxf(fx.blackout, held / HOLD)
	fx.set_layer("smell", 0.35 + 0.08 * sin(_time * 0.8), COMFORT)
	_game.sfx.muffle(0.85 if in_sock else 0.45)
	_game.sfx.set_loop(_game.sfx.breath, true, -14.0, 0.7)
	if in_sock:
		_foot_comes_in(dt, t)
	if last < 9.0 and t >= 9.0 or last < 32.0 and t >= 32.0:
		_game.friend.say(HERS[_line % HERS.size()], 5.0)
		_line += 1
	if last < 20.0 and t >= 20.0:
		_game.hint(YOURS[_line % YOURS.size()], 5.0)
	if last < 43.0 and t >= 43.0:
		_game.hint("Hold %s to let go" % ("R" if _game.player.flat else "A"), 5.0)
	return held >= HOLD


func _open() -> void:
	var player: Player = _game.player
	var friend: Friend = _game.friend
	if not in_sock:
		_game.wake_in_dollhouse()
	else:
		var line: PackedVector3Array
		for p: Dictionary in _game.kitchen.smells.places:
			if p.name == "sock":
				line = p.line
		_mouth = line[0] * Vector3(1, 0, 1)
		_way = ((line[line.size() - 1] - _mouth) * Vector3(1, 0, 1)).normalized()
		# Down where her toes go, facing the way she comes in.
		var spot: Vector3 = line[line.size() - 3] * Vector3(1, 0, 1) + Vector3(0, 0.05, 0)
		var hurt := player.health
		var mind := player.mind
		player.reset(spot, atan2(_way.x, _way.z))
		player.health = hurt
		player.mind = mind
		friend.stage(_mouth - _way * 6.0 * Kitchen.K, _mouth + Vector3(0, 4, 0), 0.0)
		friend.body.yaw = atan2(-_way.x, -_way.z)
		friend.bubble_at = spot - _way * 2.6 + Vector3(0, 0.9, 0)
		_toes = 0.0
	player.collapse()


## Her foot slides all the way in, until her toes are the only thing in front of you.
func _foot_comes_in(dt: float, t: float) -> void:
	var friend: Friend = _game.friend
	_toes = move_toward(_toes, 1.0 if t > 5.0 and t < ROUND - 6.0 else 0.0, dt / 5.0)
	var tips: Vector3 = _game.player.head() * Vector3(1, 0, 1) - _way * 0.55
	var across := _way.cross(Vector3.UP)
	var last := tips - _way * Footprint.HALF.y - across * 0.35 * Kitchen.K  # her toes point outward
	var first := _mouth - _way * (Footprint.HALF.y + 1.0)
	var body := friend.body
	body.feet[1] = first.lerp(last, smoothstep(0.0, 1.0, _toes)) + Vector3(0, 0.06, 0)
	body.foot_yaw[1] = body.yaw
	body.feet[0] = body.feet[1] * Vector3(1, 0, 1) - across * 3.6 * Kitchen.K
	body.ground = (body.feet[0] + body.feet[1]) / 2.0 * Vector3(1, 0, 1)
	body.toe_grip[1] = 0.5 + 0.5 * sin(_time * 1.3)
