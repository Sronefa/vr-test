class_name ConsoleTrick
extends Trick
## Her console has started by itself. She goes and switches it off, with her back to the room.
## The third time she has a look at the controller instead.

const WAITS := 1.2  # seconds until she notices
const WONDERS := 3  # times
const STAND := Vector3(63.0, 0, 46.0)  # layout units
const LINES := [["Huh? Did the console just turn on?", "I'm sure I switched that off."], ["Again? Is that thing broken?", "Why does it keep doing that..."]]
const OFF := ["There. Off.", "Stupid thing.", "And stay off."]
const CAUGHT := ["That's not the console. That's the CONTROLLER~", "Somebody is jumping on my buttons, hm?"]

var _pad: BigPad
var _game: Node3D
var _hands: InHand
var _time := -1.0  # since she stands there
var _said := false


func _init(game: Node3D) -> void:
	id = "console"
	_game = game
	_pad = game.kitchen.living.pad


func watch(her: Friend, _dt: float) -> void:
	if _pad.on > 0.0 and _pad.since > WAITS and her.state == Friend.State.ROUTINE and not her.talking():
		her.perform(self)


func begin(her: Friend) -> void:
	_hands = InHand.new(null, _game)
	_time = -1.0
	_said = false
	her._crouch_goal = 0.0
	if her.hostile and her.knows and _pad.presses >= WONDERS:
		her.say(CAUGHT[her.rng.randi() % CAUGHT.size()], 3.5)
		_said = true
	else:
		var lines: Array = LINES[mini(_pad.presses - 1, 1)]
		her.say(lines[her.rng.randi() % lines.size()], 3.5)
	her._path = _hands._route(her.body.ground, _hands._beside(BigPad.AT * Kitchen.K) if _said else STAND * Kitchen.K)


func tick(her: Friend, dt: float) -> bool:
	var to := (BigPad.AT if _said and _time < 0.0 else BigPad.CONSOLE) * Kitchen.K
	her.body.look_at_point = to
	her._walk(dt, 8.0 * Kitchen.K)
	if not her._path.is_empty():
		return false
	her._face(to, dt)
	if _time < 0.0:
		if not her._facing(to) or her._swing_foot >= 0:
			return false
		_time = 0.0
		if _said:
			# From here on it is her own idea where you are.
			her.suspicion.hear(1.0, _pad.button())
			_pad.off(_game.kitchen.living.lounge, _game.sfx)
			return true
	_time += dt
	if _time < 2.4:
		var how := her._posture(to)
		her.lean(Vector2(how.x, how.y))
	else:
		her.lean(Vector2.ZERO)
	her.body.reach_point = to if _time > 0.5 and _time < 2.4 else null
	if _time - dt < 2.2 and _time >= 2.2 and _pad.on > 0.0:
		_pad.off(_game.kitchen.living.lounge, _game.sfx)
		her.say(OFF[her.rng.randi() % OFF.size()], 2.5)
	return _time > 4.0


func stop(her: Friend) -> void:
	her.body.reach_point = null
	her.lean(Vector2.ZERO)
