class_name Glimpse
extends Node3D
## What you see while you are passed out, for a second or two each: leather, a needle, a round
## light far above you. The last time before you don't come back it is the whole boot, from the
## inside, and somebody small in there says thank you.
##
## You are taken to a dark place for it, and put back where you lay afterwards.

const FAR := Vector3(0, 400, 0)  # from the house
const FIRST := 3.7  # seconds into the blackout
const EACH := 1.5
const WHOLE := 4.6

var whole := false
var _game: Node3D
var _p: Player
var _s: Insole
var _home := Vector3.ZERO
var _t := 0.0
var _shown := -1
var _head := Vector3.ZERO


func _init(game: Node3D, whole_: bool) -> void:
	_game = game
	_p = game.player
	whole = whole_


## How long you are gone for, all in all.
static func lasts(whole_: bool) -> float:
	return FIRST + (WHOLE if whole_ else 3.0 * EACH) + 0.9


func begin() -> void:
	_game.add_child(self)
	_home = _p.global_position
	_p.global_position = FAR
	_head = _p.head()
	var black := Insole._shine(Color.BLACK)
	black.cull_mode = BaseMaterial3D.CULL_FRONT
	black.disable_fog = true
	var night := Toon.ball(40.0, black)
	night.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	night.position = _head
	add_child(night)
	_s = Insole.new()
	add_child(_s)
	_s.put_away()
	_s.boot.visible = false
	_s.pad.visible = false


## `t` is how long ago you passed out. Returns how black it is now.
func run(t: float, dt: float) -> float:
	_t = t
	_p.global_position = FAR
	var since := t - FIRST
	var long := WHOLE if whole else EACH
	var n := int(floorf(since / long))
	if since < 0.0 or n >= (1 if whole else 3):
		return 1.0
	var u := since / long - n
	var ahead := _p.facing()
	var turn := Basis.looking_at(ahead)
	if n != _shown:
		_shown = n
		_s.put_away()
		_s.boot.visible = whole or n == 0
		_s.pad.visible = whole
		_game.sfx.play(["leather", "needle_pop", "creak"][n] if not whole else "foam", _head, -8.0, 0.8)
	if whole:
		# You lie where her toes go, and look up at the hole her foot comes in by.
		_s.global_transform = Transform3D(turn.rotated(Vector3.UP, PI), _head - Vector3(0, 0.5, 0) + ahead * -1.55 * Kitchen.K)
		if since >= 2.0 and since - dt < 2.0:
			_game.sfx.play("thanks_wet", _head + ahead * 0.5, -7.0, 1.25)
			_game.hint("\"thank you\"\n\nThat was your voice.", 2.4)
	elif n == 0:
		_s.global_transform = Transform3D(turn.rotated(Vector3.UP, PI), _head - Vector3(0, 0.5 - 0.06 * u, 0) + ahead * -1.55 * Kitchen.K)
	elif n == 1:
		_s.needle.visible = true
		_s.needle_wet(true)
		_s.needle.global_transform = Transform3D(Basis(Vector3.BACK, 0.25), _head + ahead * 0.55 + Vector3(0, lerpf(0.25, -0.2, u), 0))
	else:
		_s.lamp.visible = true
		_s.lamp.global_position = _head + ahead * 7.0 + Vector3(0, 9.0 - 0.5 * u, 0)
	_p.fx.set_layer("dream", 0.45, Color(0.02, 0.0, 0.02))
	return 1.0 - 0.94 * smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.7, 1.0, u))


func end() -> void:
	_p.fx.set_layer("dream", 0.0)
	_p.global_position = _home
	queue_free()
