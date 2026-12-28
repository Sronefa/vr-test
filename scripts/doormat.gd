class_name Doormat
extends RefCounted
## You lie on your back and she wipes both of her feet on you. All of her sole goes over all of
## you, from her heel to the tips of her toes and back, and in between her toes let go of your
## face for a moment, just long enough to see it coming again.

const LIES := 3.0  # seconds you still have
const STANDS := 3.5  # layout units from your head to her hips
const APART := 1.9  # and from her middle to the foot she wipes
const COMES := 1.8  # seconds until that foot is on you
const EACH := 2.3  # seconds there and back
const STROKES := [4, 4]  # with her right foot, and with her left one
const HEEL := 0.07  # along her sole, from 0 to 1, where a stroke ends
const TOES := 1.16  # past the tips of them, so that they get to your knees
const THICK := 0.24  # metres that she stands on you

var done := false
var strokes := 0
var foot := 1
var covered := Vector2(INF, -INF)  # how much of her sole has been over your eyes
var press: SolePress
var _c: Captivity
var _p: Player
var _f: Friend
var _game: Node3D
var _t := 0.0
var _phase := "waits"
var _from := Transform3D()
var _n := 0
var _was := 0.0


func _init(c: Captivity, game: Node3D) -> void:
	_c = c
	_game = game
	_p = game.player
	_f = game.friend
	press = SolePress.new(_p, _f)


func run(dt: float) -> void:
	_t += dt
	_f._grace = 1.0
	_f.body.look_at_point = _p.head()
	press.fresh()
	match _phase:
		"waits":
			if _t >= LIES:
				_c._hold()
				if Captivity.hurry:
					_c._stand_over()
					_f.body.feet = [_f._foot_home(0), _f._foot_home(1)] as Array[Vector3]
				_p.lie_back(Footprint.heel_way(_f.body.yaw))
				_p.active = true
				_f.in_your_face = true
				_go("walks")
		"walks":
			if _walks(dt):
				_from = press.now(foot)
				_go("comes")
		"comes":
			var t := clampf(_t / COMES, 0.0, 1.0)
			_swing(_from, _at(TOES, 0.0), t, 1.6)
			_shade(smoothstep(0.4, 1.0, t))
			if t >= 1.0:
				_go("wipes")
				_n = 0
		"wipes":
			_wipes(dt)
		"leaves":
			var t := clampf(_t / 1.5, 0.0, 1.0)
			_swing(_from, Transform3D(Basis(Vector3.UP, _f.body.yaw), _f._foot_home(foot)), t, 1.5)
			_shade(1.0 - smoothstep(0.0, 0.5, t))
			if t >= 1.0:
				_f.body.foot_lay[foot] = null
				if foot == 1:
					foot = 0
					_f.say(Talk.pick("wipe other"), 3.5)
					_go("walks")
				else:
					done = true
	if _phase in ["comes", "wipes"] or _phase == "leaves" and _t < 0.6:
		press.spare_you(Vector3.UP, 0.9)
	press.send()


func stop() -> void:
	press.clear()
	_f._path.clear()
	_f.body.foot_lay = [null, null]
	_f.in_your_face = false
	_p.squashed = INF
	for layer: String in ["goo", "sole", "shadow"]:
		_p.fx.set_layer(layer, 0.0)
	_game.sfx.muffle(0.0)


func _go(to: String) -> void:
	_phase = to
	_t = 0.0


## Up to you with small steps, until that foot of hers is right behind yours.
func _walks(dt: float) -> bool:
	var back := Footprint.heel_way(_f.body.yaw)
	var right := back.cross(Vector3.DOWN)
	var goal := _p.head() * Vector3(1, 0, 1) + (back * STANDS + right * (-APART if foot == 1 else APART)) * Kitchen.K
	var gap := goal - _f.body.ground
	# Without turning: she keeps facing you.
	_f.body.ground += (gap * Vector3(1, 0, 1)).limit_length(minf(3.0 * Kitchen.K, 0.4 + gap.length() * 2.0) * dt)
	_f._walk(dt, 0.0)
	return gap.length() < 0.25 and _f._swing_foot < 0 and _f._foot_home(1 - foot).distance_to(_f.body.feet[1 - foot]) < 1.3 * Kitchen.K or _t > 6.0


## Her foot with that place of her sole over your eyes.
func _at(along: float, twist: float) -> Transform3D:
	var lay := Basis(Vector3.UP, _f.body.yaw + twist)
	var a := SolePress.spot(foot, 0.0).y
	var b := SolePress.spot(foot, 1.0).y
	var on := Vector2(_middle(clampf(along, 0.0, 1.0)), lerpf(a, b, along))
	var there := SolePress.over(foot, lay, on, _p.head() * Vector3(1, 0, 1), 0.0)
	there.y = THICK
	return Transform3D(lay, there)


var _across := {}

## The middle of her sole changes along it, but not from one step to the next.
func _middle(along: float) -> float:
	if not _across.has(foot):
		_across[foot] = [SolePress.spot(foot, 0.1).x, SolePress.spot(foot, 0.4).x, SolePress.spot(foot, 0.7).x, SoleRoll.under_toes(_f.body).x * (1.0 if foot == 1 else -1.0)]
	var row: Array = _across[foot]
	var at := clampf((along - 0.1) / 0.3, 0.0, 2.999)
	return lerpf(row[int(at)], row[int(at) + 1], smoothstep(0.0, 1.0, at - int(at)))


func _swing(from: Transform3D, to: Transform3D, t: float, high: float) -> void:
	press.swing(foot, from, to, t, high * Kitchen.K)


func _shade(much: float) -> void:
	_p.fx.set_layer("shadow", 0.15 * much)
	_game.sfx.muffle(0.4 * much)


func _wipes(dt: float) -> void:
	var n := int(_t / EACH)
	if n >= STROKES[1 - foot]:
		_from = press.now(foot)
		_p.squashed = INF
		_p.fx.set_layer("goo", 0.0)
		_p.fx.set_layer("sole", 0.0)
		_go("leaves")
		return
	var part := _t / EACH - n
	# Forward she pushes, back she drags. Every stroke a little to the other side.
	var along := lerpf(TOES, HEEL, 0.5 - 0.5 * cos(part * TAU))
	var twist := 0.1 * sin(_t * 1.7) * smoothstep(0.0, 1.0, _t)
	press.put(foot, _at(along, twist))
	covered = Vector2(minf(covered.x, along), maxf(covered.y, minf(along, 1.0)))
	var on := 1.0 - smoothstep(0.98, 1.08, along)
	var fast := absf(sin(part * TAU))
	_p.squashed = lerpf(0.3, 0.24, on)
	_p.fx.set_layer("goo", 0.18 * on * (0.7 + 0.3 * fast), Color(0.12, 0.09, 0.07))
	_p.fx.set_layer("sole", 0.15 * on * fast, Color(0.3, 0.0, 0.03))
	_shade(on)
	# Her weight goes with it.
	if int(_t / 0.24) != int((_t - dt) / 0.24) and on > 0.5:
		_game.sfx.play(["wipe", "crawl", "slap"][randi() % 3], _p.head(), lerpf(-10.0, -1.0, fast), randf_range(0.6, 0.8))
		for h in _p.hands:
			h.buzz(0.3 + 0.6 * fast, 0.2)
	if int(part * 2.0) != int(_was * 2.0) or _n != n:
		_game.sfx.play("foot_rag", _p.head(), 0.0, Sfx.vary(0.8, 0.95))
		strokes += 1
		_p.marks.smear("dirt", minf(0.35 + 0.65 * _f.dirt, _p.marks.dirt + 0.09))
		_p.health.damage(BodyHealth.Part.L_ARM + randi() % 4, 1.6, "her feet, wiped on you")
		_p.health.damage(BodyHealth.Part.THORAX, minf(1.5, _p.health.hp[BodyHealth.Part.THORAX] - 8.0), "her feet, wiped on you")
		_p.mind.hurt(1.5)
	_was = part
	_n = n
