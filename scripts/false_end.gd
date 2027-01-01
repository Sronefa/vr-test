class_name FalseEnd
extends Node3D
## You died, the card came, and this is the menu. Only that it isn't: behind the cards she gets
## down on her knees, and then they bend, because her hand comes through them. You were never
## dead. The run goes on from where you died, and from then on there is no more kindness in it.
##
## Nothing of the real menu is touched, and the pause is always the real one.

const SINCE := 5  # the first day that it can happen
const LIKELY := 0.1
const CARDS := 0.62  # metres in front of you
const PUSH := 1.5  # that her fingertips are behind them when they start to bend
const LEAST := 0.3  # of your health, so that you live to see it
const HIDDEN := "CONTINUE"  # the card that isn't there after a real death

static var fate := ""  # "yes" or "no" to have no luck in it

var _game: Node3D
var _run: ConfigFile
var _cards: Node3D
var _parts: Array[Node3D] = []
var _rest: Array[Transform3D] = []
var _broken := -1.0  # seconds since they gave way
var _speed: Array[Vector3] = []
var _clear := false
var _creaked := 0


static func happens(game: Node3D) -> bool:
	if game._enthralled != null or game.captivity != null and game.captivity.finish != null or fate == "no":
		return false
	if fate == "yes":
		return true
	return not game.testing and game.day >= SINCE and game.friend.mode != Friend.Mode.CLUELESS \
		and game.friend.past.times("hopeless") == 0 and randf() < LIKELY


func _init(game: Node3D) -> void:
	_game = game
	_run = game.run_now()
	var h: Dictionary = game.player.health.to_dict().duplicate(true)
	for part in h.hp.size():
		if not h.gone[part] and not h.ruined[part]:
			h.hp[part] = maxf(h.hp[part], BodyHealth.MAX_HP[part] * LEAST)
	h.blood = maxf(h.blood, 0.6)
	_run.set_value("run", "health", h)
	var needs: Dictionary = game.player.needs.level.duplicate()
	for what: String in needs:
		if what in ["food", "water"]:
			needs[what] = maxf(needs[what], 35.0)
	_run.set_value("run", "needs", needs)


## The card has been read, and you are at the menu.
func begin() -> void:
	_game.add_child(self)
	_cards = _game._menu.duplicate()
	add_child(_cards)
	_game.restore(_run)
	_game._hint_time = 0.0
	_game.player.active = false
	_game.player.reset(Kitchen.HOME, _game.START_YAW)
	_game.player.active = false
	_game.player.health.from_dict(_run.get_value("run", "health"))
	for c: Node3D in _cards.get_children():
		var l := c.find_children("*", "Label3D", true, false)
		if not l.is_empty() and (l[0] as Label3D).text == HIDDEN:
			c.visible = false
		_parts.append(c)
		_rest.append(c.transform)
		_speed.append(Vector3.ZERO)
	_cards.visible = true
	var her: Friend = _game.friend
	her.knows = true
	her.past.note("hopeless")
	her.stage(Vector3(-22, 0, 2) * Kitchen.K, Kitchen.HOME, 0.0)
	her.enabled = true
	her.state = Friend.State.ROUTINE
	_game.nest.found = true
	_game.nest.come("false")


## The pause puts up cards of its own.
func hide_cards(on: bool) -> void:
	_cards.visible = not on


func tick(dt: float) -> bool:
	var p: Player = _game.player
	var scene: AtNest = _game.nest.scene
	var fingers: Variant = _game.friend.body.probe
	if _broken < 0.0:
		p.active = false
		_touch()
		var near := INF
		if fingers != null:
			near = (fingers as Vector3).x - Kitchen.HOME.x - CARDS
		var bent := 1.0 - smoothstep(0.0, PUSH, near)
		for i in _parts.size():
			_bend(i, bent)
		if bent > 0.0 and int(bent * 5.0) > _creaked:
			_creaked = int(bent * 5.0)
			_game.sfx.play("creak", p.head() + Vector3(0.6, 0, 0), 2.0, Sfx.vary(0.7, 0.9))
			for h in p.hands:
				h.buzz(0.7, 0.3)
		if bent >= 0.97:
			_break()
		if not scene.on or scene.steps.is_empty():
			_break()  # whatever kept her away
		return false
	_broken += dt
	for i in _parts.size():
		_speed[i].y -= 6.0 * dt
		var c := _parts[i]
		c.position += _speed[i] * dt
		c.rotate_object_local(Vector3.RIGHT, _speed[i].z * 2.0 * dt)
		if c.position.y < Kitchen.HOME.y + 0.03:
			c.position.y = Kitchen.HOME.y + 0.03
			_speed[i] = Vector3.ZERO
	return _broken > 9.0


## They look as if they could be chosen, and they make the sound.
func _touch() -> void:
	var p: Player = _game.player
	var on := -1
	for i in _parts.size():
		if not _parts[i].visible or _parts[i] is Label3D:
			continue
		if Input.is_key_pressed(KEY_1 + i):
			on = i
		for h in p.hands:
			if not p.flat and h.global_position.distance_to(_parts[i].global_position) < 0.13:
				on = i
	if on >= 0 and _clear:
		_game.sfx.play("pop", _parts[on].global_position, -4.0, 0.7)
	_clear = on < 0


## Toward you, and those in the middle the most.
func _bend(i: int, much: float) -> void:
	var at := _rest[i]
	var side := at.origin.z - Kitchen.HOME.z
	var push := much * 0.16 * exp(-2.0 * side * side)
	_parts[i].transform = Transform3D(Basis(Vector3.UP, -0.9 * much * signf(side) * minf(1.0, absf(side) * 2.0)) * Basis(Vector3.BACK, -0.25 * much) * at.basis, at.origin - Vector3(push, 0, 0))


func _break() -> void:
	_broken = 0.0
	_game.sfx.play("crack", _game.player.head() + Vector3(0.5, 0, 0), 3.0, 0.8)
	_game.sfx.play("glass_break", _game.player.head() + Vector3(0.5, 0, 0), -4.0, 0.7)
	# They knock you off your feet, and that leaves her hand room over you.
	_game.player._set_prone(true, _game.player.facing())
	_game.player.active = true
	_game.player.mind.hurt(40.0)
	_game.hint("You aren't dead.", 4.0)
	for i in _parts.size():
		var side := _rest[i].origin.z - Kitchen.HOME.z
		# To the left and to the right of you, never into your face.
		_speed[i] = Vector3(0.1, randf_range(0.2, 0.9), (1.6 if side >= 0.0 else -1.6) + side)
